import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../../services/face_service.dart';
import '../../services/foto_temporal.dart';
import '../rostro_dialog.dart' show RostrosEnrolados;
import '../widgets.dart';

class GestionRostrosScreen extends StatefulWidget {
  const GestionRostrosScreen({super.key});

  @override
  State<GestionRostrosScreen> createState() => _GestionRostrosScreenState();
}

class _GestionRostrosScreenState extends State<GestionRostrosScreen>
    with WidgetsBindingObserver {
  final FaceService _servicio = FaceService.instancia;
  static const int _objetivo = 12;

  CameraController? _camara;
  EstadoMotorFacial? _estado;
  String? _dniSeleccionado;
  String? _errorCamara;
  String? _mensaje;
  bool _cargandoEstado = true;
  bool _activando = false;
  bool _capturando = false;
  int _progreso = 0;
  bool _inicializado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inicializado) return;
    _inicializado = true;
    final ctrl = Controladores.of(context);
    final alumnos = ctrl.personas.usuarios
        .where((u) => u.rol != Rol.admin)
        .toList();
    if (alumnos.isNotEmpty) _dniSeleccionado = alumnos.first.dni;
    unawaited(_cargarEstado());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camara?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_detenerCamara());
    }
  }

  Future<void> _cargarEstado() async {
    final disponible = await _servicio.iniciar(forzar: true);
    final estado = disponible ? await _servicio.estado() : null;
    if (!mounted) return;
    setState(() {
      _cargandoEstado = false;
      _estado = estado;
      if (!disponible) {
        _mensaje =
            _servicio.ultimoError ??
            'No se pudo iniciar el motor de reconocimiento facial.';
      }
    });
  }

  Future<void> _activarCamara() async {
    if (_activando || _camara != null) return;
    setState(() {
      _activando = true;
      _errorCamara = null;
    });
    try {
      final camaras = await availableCameras();
      if (camaras.isEmpty) {
        throw CameraException(
          'sin_camara',
          'No se encontró una cámara conectada.',
        );
      }
      final descripcion = camaras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => camaras.first,
      );
      Object? ultimoError;
      CameraController? controlador;
      for (final resolucion in const [
        ResolutionPreset.high,
        ResolutionPreset.medium,
        ResolutionPreset.low,
      ]) {
        final intento = CameraController(
          descripcion,
          resolucion,
          enableAudio: false,
        );
        try {
          await intento.initialize();
          controlador = intento;
          break;
        } catch (error) {
          ultimoError = error;
          try {
            await intento.dispose();
          } catch (_) {}
        }
      }
      if (controlador == null) {
        throw ultimoError ??
            CameraException('sin_camara', 'No se pudo iniciar la cámara.');
      }
      if (!mounted) {
        await controlador.dispose();
        return;
      }
      setState(() => _camara = controlador);
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorCamara =
            error.description ??
            'No se pudo iniciar la cámara (${error.code}).';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorCamara = 'No se pudo iniciar la cámara: $error');
    } finally {
      if (mounted) setState(() => _activando = false);
    }
  }

  Future<void> _detenerCamara() async {
    final camara = _camara;
    _camara = null;
    if (camara != null) {
      try {
        await camara.dispose();
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _capturar() async {
    final camara = _camara;
    final dni = _dniSeleccionado;
    if (camara == null || !camara.value.isInitialized || dni == null) {
      setState(() {
        _mensaje = 'Activa la cámara y selecciona un alumno antes de capturar.';
      });
      return;
    }
    setState(() {
      _capturando = true;
      _progreso = 0;
      _mensaje = 'Mira a la cámara. Capturando muestras…';
    });
    var capturadas = 0;
    var intentos = 0;
    try {
      while (capturadas < _objetivo && intentos < _objetivo * 4 && mounted) {
        intentos++;
        final foto = await camara.takePicture();
        final bytes = await leerYDescartar(foto);
        final resultado = await _servicio.registrarMuestra(
          dni: dni,
          jpeg: bytes,
          indice: capturadas,
        );
        if (!mounted) return;
        if (resultado.ok && resultado.detectado) {
          capturadas++;
          setState(() {
            _progreso = capturadas;
            _mensaje = 'Capturando muestra $capturadas de $_objetivo…';
          });
        } else {
          setState(() => _mensaje = resultado.mensaje);
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
      }
      if (!mounted) return;
      if (capturadas < _objetivo) {
        setState(() {
          _mensaje =
              'Solo se capturaron $capturadas de $_objetivo muestras. '
              'Mejora la iluminación y vuelve a intentarlo.';
        });
        return;
      }
      setState(() => _mensaje = 'Entrenando el modelo facial…');
      final estado = await _servicio.entrenar();
      if (!mounted) return;
      setState(() {
        _estado = estado;
        _mensaje = estado == null
            ? 'No se pudo entrenar el modelo facial.'
            : 'Rostro enrolado correctamente. '
                  '${estado.personas} personas y ${estado.muestras} muestras.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _mensaje = 'Error durante la captura: $error');
      }
    } finally {
      if (mounted) setState(() => _capturando = false);
    }
  }

  Future<void> _entrenar() async {
    setState(() => _mensaje = 'Reentrenando el modelo facial…');
    final estado = await _servicio.entrenar();
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _mensaje = estado == null
          ? 'No se pudo entrenar el modelo facial.'
          : 'Modelo actualizado con ${estado.personas} personas.';
    });
  }

  Future<void> _olvidar(String dni) async {
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Eliminar rostro',
      mensaje:
          'Se eliminarán las muestras faciales del DNI $dni. La asistencia ya registrada no se modifica.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!confirmado || !mounted) return;
    final estado = await _servicio.olvidar(dni);
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _mensaje = estado == null
          ? 'No se pudo eliminar el rostro.'
          : 'Rostro eliminado y modelo actualizado.';
    });
  }

  Future<void> _reiniciarTodos() async {
    final total = _estado?.personas ?? 0;
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Reiniciar rostros registrados',
      mensaje:
          'Se eliminarán las muestras faciales de las $total persona(s) registradas '
          'y el kiosco dejará de reconocer a todos hasta que se vuelvan a enrolar. '
          'Las personas y su asistencia ya registrada no se modifican. '
          'Esta acción no se puede deshacer.',
      confirmar: 'Reiniciar todo',
      peligroso: true,
    );
    if (!confirmado || !mounted) return;
    setState(() => _mensaje = 'Eliminando los rostros registrados…');
    final estado = await _servicio.reiniciar();
    if (!mounted) return;
    RostrosEnrolados.actualizarDesde(estado);
    setState(() {
      if (estado != null) _estado = estado;
      _mensaje = estado == null
          ? 'No se pudieron reiniciar los rostros. ${_servicio.ultimoError ?? ''}'
          : 'Rostros reiniciados. Ya no hay personas registradas en el motor facial.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final alumnos = ctrl.personas.usuarios
        .where((u) => u.rol != Rol.admin)
        .toList();
    final esquema = Theme.of(context).colorScheme;
    final estado = _estado;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        BannerNota(
          icono: Icons.face_retouching_natural,
          texto:
              'Enrola el rostro de cada alumno para que el kiosco de puerta pueda identificarlo. '
              'Los recortes faciales se guardan solo en este equipo (tools/rostros).',
        ),
        const SizedBox(height: 14),
        TarjetaSeccion(
          titulo: 'Persona a enrolar',
          subtitulo: 'Selecciona a quién pertenece el rostro que capturarás.',
          hijo: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _dniSeleccionado,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Alumno o personal',
                  prefixIcon: Icon(Icons.school_outlined),
                ),
                items: [
                  for (final alumno in alumnos)
                    DropdownMenuItem(
                      value: alumno.dni,
                      child: Text('${alumno.nombres} · ${alumno.dni}'),
                    ),
                ],
                onChanged: _capturando
                    ? null
                    : (valor) => setState(() => _dniSeleccionado = valor),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _EstadoServicio(estado: estado),
                  const Spacer(),
                  if (_cargandoEstado)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TarjetaSeccion(
          titulo: 'Cámara del terminal',
          subtitulo: 'Captura 12 muestras mirando de frente a la cámara.',
          accion: _camara == null
              ? null
              : TextButton.icon(
                  onPressed: _capturando ? null : _detenerCamara,
                  icon: const Icon(Icons.videocam_off_outlined, size: 18),
                  label: const Text('Detener'),
                ),
          hijo: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: AspectRatio(
                  aspectRatio: _camara?.value.aspectRatio ?? 4 / 3,
                  child: _camara == null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.videocam_outlined,
                                  size: 44,
                                  color: Colors.white.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _errorCamara ?? 'Activa la cámara para enrolar el rostro.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: _activando
                                      ? null
                                      : () => unawaited(_activarCamara()),
                                  icon: const Icon(Icons.videocam),
                                  label: Text(
                                    _activando
                                        ? 'Activando…'
                                        : 'Activar cámara',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : CameraPreview(_camara!),
                ),
              ),
              if (_capturando) ...[
                const SizedBox(height: 14),
                LinearProgressIndicator(value: _progreso / _objetivo),
              ],
              if (_mensaje != null) ...[
                const SizedBox(height: 12),
                BannerNota(
                  icono: Icons.info_outline,
                  texto: _mensaje!,
                  color: esquema.primary,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed:
                        _camara == null ||
                            _capturando ||
                            _dniSeleccionado == null
                        ? null
                        : () => unawaited(_capturar()),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      _capturando
                          ? 'Capturando $_progreso/$_objetivo…'
                          : 'Capturar $_objetivo muestras',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _capturando
                        ? null
                        : () => unawaited(_entrenar()),
                    icon: const Icon(Icons.model_training_outlined),
                    label: const Text('Reentrenar modelo'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TarjetaSeccion(
          titulo: 'Rostros enrolados',
          subtitulo: estado == null
              ? 'Consultando el motor facial…'
              : '${estado.personas} personas · ${estado.muestras} muestras',
          accion: estado == null || estado.rostros.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: _capturando
                      ? null
                      : () => unawaited(_reiniciarTodos()),
                  style: TextButton.styleFrom(foregroundColor: esquema.error),
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Reiniciar todos'),
                ),
          hijo: estado == null || estado.rostros.isEmpty
              ? Text(
                  'Aún no hay rostros registrados. Captura el primero para habilitar el kiosco.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : Column(
                  children: [
                    for (final entrada in estado.rostros.entries)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          child: Icon(Icons.face_retouching_natural),
                        ),
                        title: Text(
                          _nombreAlumno(ctrl, entrada.key) ??
                              'DNI ${entrada.key}',
                        ),
                        subtitle: Text(
                          'DNI ${entrada.key} · ${entrada.value} muestras',
                        ),
                        trailing: IconButton(
                          tooltip: 'Eliminar rostro',
                          onPressed: _capturando
                              ? null
                              : () => unawaited(_olvidar(entrada.key)),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  String? _nombreAlumno(Controladores ctrl, String dni) {
    for (final usuario in ctrl.personas.usuarios) {
      if (usuario.dni == dni) return usuario.nombres;
    }
    return null;
  }
}

class _EstadoServicio extends StatelessWidget {
  const _EstadoServicio({required this.estado});

  final EstadoMotorFacial? estado;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final disponible = estado?.disponible == true;
    final color = disponible
        ? (estado!.entrenado
              ? const Color(0xFF2E7D32)
              : const Color(0xFFEF6C00))
        : esquema.error;
    final texto = estado == null
        ? 'Motor facial no disponible'
        : disponible
        ? (estado!.entrenado
              ? 'Motor facial listo'
              : 'Motor sin rostros entrenados')
        : 'Motor facial no disponible';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          disponible ? Icons.memory : Icons.error_outline,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
