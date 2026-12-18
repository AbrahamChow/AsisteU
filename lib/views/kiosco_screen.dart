import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/helpers.dart';
import '../controllers/controladores.dart';
import '../core/fechas.dart';
import '../models/models.dart';
import '../services/face_service.dart';
import '../services/foto_temporal.dart';
import 'login_screen.dart';

const _oro = Color(0xFFF2B705);
const _papel = Color(0xFFF4F6F8);
const _verde = Color(0xFF12704A);
const _ambar = Color(0xFF8A5B00);
const _rojo = Color(0xFFA72F24);
const _rojoLuz = Color(0xFFFF9B8C);
const _noche = Color(0xFF0C1520);
const _pizarra = Color(0xFF1B2836);
const _lineaOscura = Color(0xFF24364A);
const _lineaClara = Color(0xFF2F465E);
const _textoClaro = Color(0xFFC9D6E3);
const _textoSuave = Color(0xFF9FB0C2);
const _textoTenue = Color(0xFF7F93A8);
const _verdeLuz = Color(0xFF3DDC84);

class KioscoScreen extends StatefulWidget {
  const KioscoScreen({super.key});

  @override
  State<KioscoScreen> createState() => _KioscoScreenState();
}

class _KioscoScreenState extends State<KioscoScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final FaceService _servicio = FaceService.instancia;
  final _hora = DateFormat('HH:mm');
  final _fecha = DateFormat("EEEE d 'de' MMMM", 'es');

  CameraController? _camara;
  Timer? _reloj;
  Timer? _escaneo;
  Timer? _pausa;
  late final AnimationController _barrido;

  String _horaActual = '';
  String _fechaActual = '';
  String? _error;
  _ResultadoKiosco? _resultado;
  bool _iniciando = true;
  bool _activo = false;
  bool _procesando = false;
  bool _sinModelo = false;
  bool _abriendoAdministracion = false;
  String? _ultimoDni;
  DateTime? _ultimaVez;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _barrido = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _actualizarReloj();
    _reloj = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _actualizarReloj(),
    );
    unawaited(_iniciar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reloj?.cancel();
    _escaneo?.cancel();
    _pausa?.cancel();
    _barrido.dispose();
    _camara?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _activo = false;
      _escaneo?.cancel();
      unawaited(_detenerCamara());
    } else if (state == AppLifecycleState.resumed &&
        !_iniciando &&
        _error == null &&
        !_abriendoAdministracion) {
      unawaited(_iniciar());
    }
  }

  void _actualizarReloj() {
    final ahora = DateTime.now();
    if (!mounted) return;
    setState(() {
      _horaActual = _hora.format(ahora);
      _fechaActual = capitalizar(_fecha.format(ahora));
    });
  }

  Future<void> _iniciar({bool forzarServicio = false}) async {
    _escaneo?.cancel();
    _pausa?.cancel();
    setState(() {
      _iniciando = true;
      _error = null;
      _resultado = null;
      _activo = false;
    });
    await _detenerCamara();
    final servicioOk = await _servicio.iniciar(forzar: forzarServicio);
    final estado = servicioOk ? await _servicio.estado() : null;
    if (!mounted) return;

    String? errorCamara;
    try {
      final camaras = await availableCameras();
      if (camaras.isEmpty) {
        errorCamara = 'No hay una cámara conectada al terminal.';
      } else {
        final descripcion = camaras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => camaras.first,
        );
        _camara = await _abrirCamara(descripcion);
      }
    } on CameraException catch (error) {
      errorCamara = _mensajeCamara(error);
    } catch (error) {
      errorCamara = 'No se pudo iniciar la cámara: $error';
    }
    if (!mounted) {
      await _camara?.dispose();
      return;
    }

    final error = !servicioOk
        ? (_servicio.ultimoError ?? 'No se pudo iniciar el motor facial.')
        : errorCamara;
    if (error != null) {
      await _detenerCamara();
      if (!mounted) return;
    }
    setState(() {
      _iniciando = false;
      _error = error;
      _sinModelo = estado != null && !estado.entrenado;
      _activo = error == null;
    });
    if (error == null) _iniciarEscaneo();
  }

  Future<CameraController> _abrirCamara(CameraDescription descripcion) async {
    Object? ultimoError;
    for (final resolucion in const [
      ResolutionPreset.high,
      ResolutionPreset.medium,
      ResolutionPreset.low,
    ]) {
      final controlador = CameraController(
        descripcion,
        resolucion,
        enableAudio: false,
      );
      try {
        await controlador.initialize();
        return controlador;
      } catch (error) {
        ultimoError = error;
        try {
          await controlador.dispose();
        } catch (_) {}
      }
    }
    throw ultimoError ??
        CameraException('sin_camara', 'No se pudo iniciar la cámara.');
  }

  String _mensajeCamara(CameraException error) {
    return switch (error.code) {
      'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' => 'Permiso de cámara denegado. Habilítalo en la configuración de Windows.',
      'CameraAccessRestricted' =>
        'El acceso a la cámara está restringido en este equipo.',
      _ => 'No se pudo iniciar la cámara: ${error.description ?? error.code}',
    };
  }

  void _iniciarEscaneo() {
    _escaneo?.cancel();
    _escaneo = Timer.periodic(
      const Duration(milliseconds: 2400),
      (_) => unawaited(_escanear()),
    );
    Timer(const Duration(milliseconds: 600), () {
      if (mounted) unawaited(_escanear());
    });
  }

  Future<void> _detenerCamara() async {
    final camara = _camara;
    _camara = null;
    if (camara != null) {
      try {
        await camara.dispose();
      } catch (_) {}
    }
  }

  Future<void> _escanear() async {
    if (!mounted || !_activo || _procesando) return;
    final camara = _camara;
    if (camara == null || !camara.value.isInitialized) return;
    setState(() => _procesando = true);
    try {
      final foto = await camara.takePicture();
      final bytes = await leerYDescartar(foto);
      final reconocimiento = await _servicio.reconocer(bytes);
      if (!mounted) return;
      if (!reconocimiento.servicioOk) {
        _fallar(
          'Se perdió la conexión con el motor facial. Pulsa Reintentar para reiniciarlo.',
        );
        return;
      }
      if (reconocimiento.reconocido && reconocimiento.dni != null) {
        final ahora = DateTime.now();
        final repetido =
            _ultimoDni == reconocimiento.dni &&
            _ultimaVez != null &&
            ahora.difference(_ultimaVez!) < const Duration(seconds: 45);
        if (repetido) return;
        _ultimoDni = reconocimiento.dni;
        _ultimaVez = ahora;
        await _registrarAsistencia(reconocimiento.dni!);
        return;
      }
      switch (reconocimiento.motivo) {
        case 'sin_modelo':
          _mostrar(
            const _ResultadoKiosco.aviso(
              titulo: 'Sin rostros registrados',
              mensaje: 'Un administrador debe enrolar tu rostro para usar el terminal.',
              detalle: 'Ingresa a Administración y abre “Enrolar rostros”.',
              icono: Icons.face_retouching_natural,
              segundos: 10,
              // Sin rostros enrolados el aviso se repetiría sin parar ante
              // cualquier cara; la pausa deja libre el acceso administrativo.
              reanudarTras: 10,
            ),
          );
        case 'desconocido':
          _mostrar(
            const _ResultadoKiosco.aviso(
              titulo: 'Rostro no identificado',
              mensaje: 'No encontramos tu rostro en el registro del terminal.',
              detalle: 'Acércate un poco más o pide apoyo en administración.',
              icono: Icons.person_search_outlined,
              segundos: 5,
            ),
          );
      }
    } catch (error) {
      if (!mounted) return;
      _fallar('No se pudo capturar la imagen de la cámara: $error');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _registrarAsistencia(String dni) async {
    final ctrl = Controladores.of(context);
    final ahora = DateTime.now();
    Usuario? persona;
    for (final usuario in ctrl.personas.usuarios) {
      if (usuario.dni == dni) {
        persona = usuario;
        break;
      }
    }
    if (persona == null) {
      _mostrar(
        _ResultadoKiosco.aviso(
          titulo: 'Identidad reconocida',
          mensaje: 'El DNI $dni no está registrado en AsisteU.',
          detalle: 'Solicita apoyo en administración.',
          icono: Icons.badge_outlined,
        ),
      );
      return;
    }
    final alumno = persona;
    final primerNombre = alumno.nombres
        .replaceAll(RegExp(r'^(Ing\.|Dra?\.|Mg\.)\s*'), '')
        .split(' ')
        .first;

    if (alumno.rol != Rol.alumno && alumno.rol != Rol.docente) {
      await ctrl.campus.registrarIngreso(
        alumno,
        MetodoMarcado.facial,
        momento: ahora,
      );
      if (!mounted) return;
      _mostrar(
        _ResultadoKiosco.exito(
          titulo: 'Ingreso registrado',
          alumno: alumno.nombres,
          mensaje: alumno.rol.etiqueta,
          detalle: '${horaCorta(ahora)}, reconocimiento facial',
        ),
      );
      return;
    }

    // Llega a la universidad: cuenta como asistencia si la clase está en
    // curso o empieza dentro de los próximos minutos de anticipación.
    final sesion = ctrl.asistencia.sesionParaMarcar(alumno, ahora);
    final anticipado = sesion != null && ahora.isBefore(sesion.inicio);

    if (sesion == null) {
      final siguiente = ctrl.academico.proximoBloque(alumno, ahora);
      final esHoy =
          siguiente != null &&
          claveFecha(siguiente.inicio) == claveFecha(ahora);
      _mostrar(
        _ResultadoKiosco.aviso(
          titulo: 'Hola, $primerNombre',
          mensaje: esHoy
              ? 'Aún es temprano para tu próxima clase.'
              : 'No tienes clase en este momento.',
          detalle: siguiente == null
              ? 'No hay clases programadas este semestre.'
              : esHoy
              ? '${ctrl.academico.nombreCursoDe(siguiente.bloque)} a las ${horaCorta(siguiente.inicio)}. '
                    'Vuelve a marcar desde las ${horaCorta(ctrl.asistencia.aperturaDe(siguiente))} '
                    '(${AsistenciaController.minutosAnticipacion} min antes).'
              : 'Próxima clase: ${ctrl.academico.nombreCursoDe(siguiente.bloque)}, '
                    '${capitalizar(DateFormat("EEEE HH:mm", 'es').format(siguiente.inicio))}',
          icono: Icons.schedule_outlined,
          segundos: 7,
        ),
      );
      return;
    }

    final existente = ctrl.asistencia.asistenciaDe(
      alumno.id,
      sesion.bloque.id,
      ahora,
    );
    if (existente != null) {
      _mostrar(
        _ResultadoKiosco.exito(
          titulo: 'Asistencia ya registrada',
          alumno: alumno.nombres,
          mensaje:
              '${ctrl.academico.nombreCursoDe(sesion.bloque)}, ${_aula(sesion.bloque)}',
          detalle: 'Registrada a las ${horaCorta(existente.horaRegistro)}',
        ),
      );
      return;
    }

    final resultado = await ctrl.asistencia.marcarAsistencia(
      alumno,
      sesion,
      MetodoMarcado.facial,
      momento: ahora,
    );
    if (!mounted) return;
    if (resultado.exito) {
      _mostrar(
        _ResultadoKiosco.exito(
          titulo: anticipado
              ? 'Asistencia anticipada'
              : 'Asistencia registrada',
          alumno: alumno.nombres,
          mensaje:
              '${ctrl.academico.nombreCursoDe(sesion.bloque)}, ${_aula(sesion.bloque)}',
          detalle:
              '${horaCorta(ahora)}, reconocimiento facial'
              '${anticipado ? ' (clase de ${horaCorta(sesion.inicio)})' : ''}',
        ),
      );
    } else {
      _mostrar(
        _ResultadoKiosco.aviso(
          titulo: 'No se pudo registrar',
          mensaje: resultado.mensaje,
          detalle: 'Acércate a administración para regularizar tu asistencia.',
          icono: Icons.error_outline,
        ),
      );
    }
  }

  String _aula(BloqueHorario bloque) {
    final lugar = bloque.aulaPorConfirmar
        ? '${bloque.aula} (por confirmar)'
        : bloque.aula;
    if (bloque.pabellon.isEmpty) return lugar;
    return '$lugar, ${bloque.pabellon}';
  }

  void _mostrar(_ResultadoKiosco resultado) {
    if (!mounted) return;
    _escaneo?.cancel();
    setState(() {
      _activo = false;
      _procesando = false;
      _resultado = resultado;
    });
    _pausa?.cancel();
    _pausa = Timer(
      Duration(seconds: resultado.segundos),
      () => _cerrarResultado(),
    );
  }

  void _cerrarResultado() {
    _pausa?.cancel();
    if (!mounted) return;
    final espera = _resultado?.reanudarTras ?? 0;
    setState(() {
      _resultado = null;
      if (_error == null) _activo = true;
    });
    if (_error != null) return;
    if (espera == 0) {
      _iniciarEscaneo();
      return;
    }
    _pausa = Timer(Duration(seconds: espera), () {
      if (mounted && _activo && _error == null) _iniciarEscaneo();
    });
  }

  void _fallar(String mensaje) {
    _activo = false;
    _escaneo?.cancel();
    _pausa?.cancel();
    unawaited(_detenerCamara());
    if (!mounted) return;
    setState(() {
      _error = mensaje;
      _resultado = null;
      _procesando = false;
    });
  }

  Future<void> _abrirAdministracion() async {
    if (_abriendoAdministracion) return;
    _abriendoAdministracion = true;
    _activo = false;
    _escaneo?.cancel();
    _pausa?.cancel();
    await _detenerCamara();
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const LoginScreen()));
    _abriendoAdministracion = false;
    if (!mounted) return;
    final ctrl = Controladores.of(context);
    if (ctrl.auth.usuarioActual == null) {
      await _iniciar(forzarServicio: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final amplio = ancho >= 960;
    return Scaffold(
      backgroundColor: _noche,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                amplio ? 32 : 18,
                amplio ? 22 : 16,
                amplio ? 32 : 18,
                amplio ? 18 : 16,
              ),
              child: Column(
                children: [
                  _Cabecera(
                    compacta: !amplio,
                    onAdministracion: _abrirAdministracion,
                  ),
                  SizedBox(height: amplio ? 16 : 14),
                  Expanded(
                    child: amplio
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: _marcoCamara()),
                              const SizedBox(width: 32),
                              SizedBox(width: 330, child: _panelInformacion()),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(child: _marcoCamara()),
                              const SizedBox(height: 14),
                              _panelInformacion(compacto: true),
                            ],
                          ),
                  ),
                  if (amplio) ...[
                    const SizedBox(height: 14),
                    const _PieTerminal(),
                  ],
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              layoutBuilder: (actual, anteriores) => Stack(
                fit: StackFit.expand,
                children: [...anteriores, ?actual],
              ),
              child: _resultado == null
                  ? const SizedBox.shrink(key: ValueKey('sin-resultado'))
                  : _PantallaResultado(
                      key: ValueKey(
                        'resultado-${_resultado!.titulo}-${_resultado!.alumno}',
                      ),
                      resultado: _resultado!,
                      hora: _horaActual,
                      onSiguiente: _cerrarResultado,
                      onAdministracion: _abrirAdministracion,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _marcoCamara() {
    final (estado, colorEstado) = _estadoTerminal();
    final guia = _camaraLista && _error == null && !_iniciando;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _lineaOscura),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: ColoredBox(
          color: _pizarra,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _contenidoCamara(),
              if (guia) const IgnorePointer(child: _GuiaRostro()),
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _barrido,
                  builder: (context, _) => CustomPaint(
                    painter: _BarridoPainter(
                      progreso: _barrido.value,
                      animado: _activo && _resultado == null,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 18,
                left: 18,
                child: _EtiquetaSistema(color: colorEstado, texto: estado),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _camaraLista => _camara?.value.isInitialized ?? false;

  (String, Color) _estadoTerminal() {
    if (_iniciando) return ('Preparando el terminal', _oro);
    if (_error != null) return ('Terminal detenido', _rojoLuz);
    if (!_camaraLista) return ('Cámara no disponible', _rojoLuz);
    if (_sinModelo) return ('Sin rostros registrados', _oro);
    return ('Listo para reconocer', _verdeLuz);
  }

  String _tituloInformacion() {
    if (_iniciando) return 'Un momento.';
    if (_error != null) return 'El terminal está detenido.';
    if (!_camaraLista) return 'Conecta la cámara.';
    if (_sinModelo) return 'Primero hay que enrolar un rostro.';
    return 'Pasa y mira la cámara.';
  }

  String _detalleInformacion() {
    if (_iniciando) {
      return 'Estamos conectando la cámara y el motor de reconocimiento facial.';
    }
    if (_error != null) return _error!;
    if (!_camaraLista) {
      return 'Revisa que la cámara USB esté conectada y pulsa Reintentar.';
    }
    if (_sinModelo) {
      return 'Pide apoyo en administración para registrar tu rostro. Cuando esté enrolado, podrás marcar tu asistencia aquí.';
    }
    return 'Tu asistencia se registra sola, en un segundo. No necesitas tocar la pantalla.';
  }

  Widget _contenidoCamara() {
    if (_iniciando) {
      return const _CentroCamara(
        icono: Icons.face_retouching_natural,
        titulo: 'Iniciando el terminal',
        mensaje: 'Conectando la cámara y el motor de reconocimiento facial…',
        hijo: Padding(
          padding: EdgeInsets.only(top: 18),
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: _oro),
          ),
        ),
      );
    }
    if (_error != null) {
      return _CentroCamara(
        icono: Icons.videocam_off_outlined,
        titulo: 'Terminal sin conexión',
        mensaje: _error!,
        color: _rojoLuz,
        hijo: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => unawaited(_iniciar(forzarServicio: true)),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Reintentar'),
                style: FilledButton.styleFrom(
                  backgroundColor: _oro,
                  foregroundColor: _noche,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _abrirAdministracion,
                icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                label: const Text('Acceso administrativo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _papel,
                  side: BorderSide(color: _papel.withValues(alpha: 0.32)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final camara = _camara;
    if (camara == null || !camara.value.isInitialized) {
      return _CentroCamara(
        icono: Icons.videocam_outlined,
        titulo: 'Cámara no disponible',
        mensaje: 'Conecta la cámara USB y vuelve a intentarlo.',
        hijo: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: FilledButton.icon(
            onPressed: () => unawaited(_iniciar(forzarServicio: true)),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Reintentar'),
            style: FilledButton.styleFrom(
              backgroundColor: _oro,
              foregroundColor: _noche,
            ),
          ),
        ),
      );
    }
    final proporcion = camara.value.aspectRatio <= 0
        ? 4 / 3
        : camara.value.aspectRatio;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: 1280,
              height: 1280 / proporcion,
              child: CameraPreview(camara),
            ),
          ),
        ),
        if (_procesando)
          const Positioned(
            top: 18,
            right: 18,
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: _oro),
            ),
          ),
      ],
    );
  }

  Widget _panelInformacion({bool compacto = false}) {
    if (compacto) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tituloInformacion(),
            style: const TextStyle(
              color: _papel,
              fontSize: 20,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _detalleInformacion(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textoSuave,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _horaActual,
            style: const TextStyle(
              color: _papel,
              fontSize: 84,
              height: 0.95,
              fontWeight: FontWeight.w700,
              letterSpacing: -3,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _fechaActual,
          style: const TextStyle(color: _textoSuave, fontSize: 16),
        ),
        const SizedBox(height: 32),
        Container(
          width: 48,
          height: 4,
          decoration: BoxDecoration(
            color: _oro,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _tituloInformacion(),
          style: const TextStyle(
            color: _papel,
            fontSize: 30,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _detalleInformacion(),
          style: const TextStyle(color: _textoSuave, fontSize: 15, height: 1.5),
        ),
        if (_sinModelo && _error == null && _resultado == null) ...[
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: _oro.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _oro.withValues(alpha: 0.35)),
            ),
            child: const Text(
              'Pide en administración que enrolen tu rostro. Sin registros, la cámara no puede identificar a nadie.',
              style: TextStyle(color: _oro, fontSize: 12.5, height: 1.45),
            ),
          ),
        ],
      ],
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.compacta, required this.onAdministracion});

  final bool compacta;
  final VoidCallback onAdministracion;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Image.asset(
            'assets/logo/asisteu_mark.png',
            height: compacta ? 20 : 24,
            filterQuality: FilterQuality.high,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'AsisteU',
          style: TextStyle(
            color: _papel,
            fontSize: compacta ? 16 : 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        if (Navigator.of(context).canPop()) ...[
          TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.grid_view_rounded, size: 18),
            label: Text(compacta ? 'Menú' : 'Volver al menú'),
            style: TextButton.styleFrom(
              foregroundColor: _textoClaro,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (compacta)
          IconButton(
            tooltip: 'Acceso administrativo',
            onPressed: onAdministracion,
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
            color: _textoClaro,
          )
        else
          OutlinedButton.icon(
            onPressed: onAdministracion,
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
            label: const Text('Acceso administrativo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _textoClaro,
              side: const BorderSide(color: _lineaClara),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _PieTerminal extends StatelessWidget {
  const _PieTerminal();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Icon(Icons.lock_outline, size: 14, color: _textoTenue),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            'El reconocimiento facial se ejecuta en este equipo. Las imágenes no salen del terminal.',
            style: TextStyle(color: _textoTenue, fontSize: 11.5),
          ),
        ),
        SizedBox(width: 20),
        Text(
          'Terminal de puerta de UTEA Cusco',
          style: TextStyle(color: _textoTenue, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _EtiquetaSistema extends StatelessWidget {
  const _EtiquetaSistema({required this.color, required this.texto});

  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _noche.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _lineaClara),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            texto,
            style: const TextStyle(
              color: _papel,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Óvalo dorado que indica dónde ubicar el rostro frente a la cámara.
class _GuiaRostro extends StatelessWidget {
  const _GuiaRostro();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final alto = constraints.maxHeight * 0.55;
        return Center(
          child: Container(
            width: alto * 0.78,
            height: alto,
            decoration: ShapeDecoration(
              shape: OvalBorder(
                side: BorderSide(color: _oro.withValues(alpha: 0.9), width: 3),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CentroCamara extends StatelessWidget {
  const _CentroCamara({
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.color = _oro,
    this.hijo,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final Color color;
  final Widget? hijo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 44, color: color),
            const SizedBox(height: 14),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _papel,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _papel.withValues(alpha: 0.66),
                fontSize: 13,
                height: 1.5,
              ),
            ),
            ?hijo,
          ],
        ),
      ),
    );
  }
}

enum _TipoResultado { exito, aviso, error }

class _ResultadoKiosco {
  final _TipoResultado tipo;
  final String titulo;
  final String? alumno;
  final String mensaje;
  final String? detalle;
  final IconData icono;
  final int segundos;

  /// Segundos de espera, ya cerrado el aviso, antes de volver a escanear.
  final int reanudarTras;

  const _ResultadoKiosco.exito({
    required this.titulo,
    required this.alumno,
    required this.mensaje,
    required this.detalle,
  }) : tipo = _TipoResultado.exito,
       icono = Icons.check_circle_outline,
       segundos = 7,
       reanudarTras = 0;

  const _ResultadoKiosco.aviso({
    required this.titulo,
    required this.mensaje,
    this.detalle,
    this.icono = Icons.info_outline,
    this.segundos = 7,
    this.reanudarTras = 0,
  }) : tipo = _TipoResultado.aviso,
       alumno = null;
}

class _PantallaResultado extends StatelessWidget {
  const _PantallaResultado({
    super.key,
    required this.resultado,
    required this.hora,
    required this.onSiguiente,
    required this.onAdministracion,
  });

  final _ResultadoKiosco resultado;
  final String hora;
  final VoidCallback onSiguiente;
  final VoidCallback onAdministracion;

  @override
  Widget build(BuildContext context) {
    final exito = resultado.tipo == _TipoResultado.exito;
    final fondo = switch (resultado.tipo) {
      _TipoResultado.exito => _verde,
      _TipoResultado.aviso => _ambar,
      _TipoResultado.error => _rojo,
    };
    return Material(
      color: fondo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compacto =
                constraints.maxWidth < 900 || constraints.maxHeight < 680;
            final titulo = compacto ? 40.0 : 76.0;
            final nombre = compacto ? 26.0 : 44.0;
            final cuerpo = compacto ? 14.0 : 19.0;
            final icono = compacto ? 74.0 : 112.0;
            return Stack(
              children: [
                Positioned(
                  right: -120,
                  top: -160,
                  child: _CirculoDecorativo(tamano: compacto ? 320 : 520),
                ),
                Positioned(
                  left: -140,
                  bottom: -200,
                  child: _CirculoDecorativo(tamano: compacto ? 280 : 460),
                ),
                SafeArea(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      compacto ? 26 : 64,
                      compacto ? 20 : 30,
                      compacto ? 26 : 64,
                      compacto ? 22 : 34,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Text(
                              'AsisteU',
                              style: TextStyle(
                                color: _papel,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: _oro,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Terminal de puerta',
                              style: TextStyle(
                                color: _papel.withValues(alpha: 0.62),
                                fontSize: 12.5,
                              ),
                            ),
                            const Spacer(),
                            // El acceso administrativo nunca queda tapado.
                            compacto
                                ? IconButton(
                                    tooltip: 'Acceso administrativo',
                                    onPressed: onAdministracion,
                                    icon: const Icon(
                                      Icons.admin_panel_settings_outlined,
                                      size: 20,
                                    ),
                                    color: _papel,
                                  )
                                : OutlinedButton.icon(
                                    onPressed: onAdministracion,
                                    icon: const Icon(
                                      Icons.admin_panel_settings_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Acceso administrativo'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _papel,
                                      side: BorderSide(
                                        color: _papel.withValues(alpha: 0.45),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                            const SizedBox(width: 18),
                            Text(
                              hora,
                              style: TextStyle(
                                color: _papel.withValues(alpha: 0.82),
                                fontSize: compacto ? 15 : 20,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: icono,
                                    height: icono,
                                    decoration: BoxDecoration(
                                      color: _papel.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      resultado.icono,
                                      color: _papel,
                                      size: icono * 0.5,
                                    ),
                                  ),
                                  SizedBox(height: compacto ? 18 : 28),
                                  Text(
                                    exito ? 'Bienvenido' : resultado.titulo,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _papel,
                                      fontSize: titulo,
                                      height: 1.0,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: compacto ? -0.8 : -2,
                                    ),
                                  ),
                                  if (resultado.alumno != null) ...[
                                    SizedBox(height: compacto ? 8 : 14),
                                    Text(
                                      resultado.alumno!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _papel,
                                        fontSize: nombre,
                                        height: 1.08,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                  ],
                                  if (exito) ...[
                                    SizedBox(height: compacto ? 12 : 18),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: compacto ? 12 : 16,
                                        vertical: compacto ? 6 : 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _papel.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        resultado.titulo,
                                        style: TextStyle(
                                          color: _papel,
                                          fontSize: compacto ? 12 : 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  SizedBox(height: compacto ? 16 : 24),
                                  Text(
                                    resultado.mensaje,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _papel.withValues(alpha: 0.94),
                                      fontSize: cuerpo,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (resultado.detalle != null) ...[
                                    SizedBox(height: compacto ? 4 : 8),
                                    Text(
                                      resultado.detalle!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _papel.withValues(alpha: 0.68),
                                        fontSize: compacto ? 12.5 : 15.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton.icon(
                              onPressed: onSiguiente,
                              icon: const Icon(Icons.arrow_forward),
                              label: const Text('Siguiente persona'),
                              style: FilledButton.styleFrom(
                                backgroundColor: _papel,
                                foregroundColor: fondo,
                                padding: EdgeInsets.symmetric(
                                  horizontal: compacto ? 24 : 38,
                                  vertical: compacto ? 16 : 22,
                                ),
                                textStyle: TextStyle(
                                  fontSize: compacto ? 15 : 18,
                                  fontWeight: FontWeight.w700,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            if (!compacto) ...[
                              const SizedBox(height: 12),
                              Text(
                                'El terminal vuelve al escaneo en unos segundos.',
                                style: TextStyle(
                                  color: _papel.withValues(alpha: 0.5),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CirculoDecorativo extends StatelessWidget {
  const _CirculoDecorativo({required this.tamano});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: tamano,
        height: tamano,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.05),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
      ),
    );
  }
}

class _BarridoPainter extends CustomPainter {
  _BarridoPainter({required this.progreso, required this.animado});

  final double progreso;
  final bool animado;

  @override
  void paint(Canvas canvas, Size size) {
    if (!animado) return;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
    );
    final y = size.height * progreso;
    final franja = Paint()
      ..shader = LinearGradient(
        colors: [
          _oro.withValues(alpha: 0),
          _oro.withValues(alpha: 0.55),
          _oro.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, y - 2, size.width, 4));
    canvas.drawRect(Rect.fromLTWH(0, y - 1.2, size.width, 2.4), franja);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BarridoPainter oldDelegate) =>
      oldDelegate.progreso != progreso || oldDelegate.animado != animado;
}
