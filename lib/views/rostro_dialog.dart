import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/models.dart';
import '../services/face_service.dart';
import '../services/foto_temporal.dart';
import 'widgets.dart';

/// Caché compartida de los DNI con rostro enrolado en el motor facial.
class RostrosEnrolados {
  RostrosEnrolados._();

  static final ValueNotifier<Set<String>?> dnis = ValueNotifier(null);
  static Future<void>? _carga;

  /// Si es false no se lanza el motor facial automáticamente (p. ej. en tests);
  /// solo se consulta si ya está en ejecución.
  static bool autoIniciar = true;

  static Future<void> refrescar({bool forzar = false}) {
    if (!forzar && _carga != null) return _carga!;
    return _carga = () async {
      final servicio = FaceService.instancia;
      var estado = await servicio.estado();
      if (!estado.disponible && autoIniciar && await servicio.iniciar()) {
        estado = await servicio.estado();
      }
      dnis.value = estado.disponible
          ? estado.rostros.keys.toSet()
          : (dnis.value ?? <String>{});
    }();
  }

  static void actualizarDesde(EstadoMotorFacial? estado) {
    if (estado == null) return;
    dnis.value = estado.rostros.keys.toSet();
  }
}

/// Abre el asistente de captura facial para [persona]. Devuelve true si el
/// rostro quedó enrolado y el modelo se reentrenó.
Future<bool> enrolarRostro(BuildContext context, Usuario persona) async {
  final resultado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoRostro(persona: persona),
  );
  return resultado ?? false;
}

class _DialogoRostro extends StatefulWidget {
  const _DialogoRostro({required this.persona});

  final Usuario persona;

  @override
  State<_DialogoRostro> createState() => _DialogoRostroState();
}

class _DialogoRostroState extends State<_DialogoRostro> {
  static const int _objetivo = 12;
  final FaceService _servicio = FaceService.instancia;

  CameraController? _camara;
  String _mensaje = 'Preparando cámara y motor facial…';
  bool _listo = false;
  bool _capturando = false;
  bool _exito = false;
  int _progreso = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_preparar());
  }

  @override
  void dispose() {
    _camara?.dispose();
    super.dispose();
  }

  Future<void> _preparar() async {
    final disponible = await _servicio.iniciar();
    if (!mounted) return;
    if (!disponible) {
      setState(() {
        _mensaje =
            _servicio.ultimoError ??
            'No se pudo iniciar el motor de reconocimiento facial.';
      });
      return;
    }
    try {
      final camaras = await availableCameras();
      if (camaras.isEmpty) throw 'No se encontró una cámara conectada.';
      final descripcion = camaras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => camaras.first,
      );
      CameraController? controlador;
      Object? ultimo;
      for (final r in const [
        ResolutionPreset.high,
        ResolutionPreset.medium,
        ResolutionPreset.low,
      ]) {
        final intento = CameraController(descripcion, r, enableAudio: false);
        try {
          await intento.initialize();
          controlador = intento;
          break;
        } catch (e) {
          ultimo = e;
          try {
            await intento.dispose();
          } catch (_) {}
        }
      }
      if (controlador == null) throw ultimo ?? 'No se pudo iniciar la cámara.';
      if (!mounted) {
        await controlador.dispose();
        return;
      }
      setState(() {
        _camara = controlador;
        _listo = true;
        _mensaje =
            'Ubica el rostro de ${widget.persona.nombres.split(' ').first} '
            'de frente, con buena luz, y pulsa Capturar.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _mensaje = 'Cámara no disponible: $e');
    }
  }

  Future<void> _capturar() async {
    final camara = _camara;
    if (camara == null) return;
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
        final r = await _servicio.registrarMuestra(
          dni: widget.persona.dni,
          jpeg: bytes,
          indice: capturadas,
        );
        if (!mounted) return;
        if (r.ok && r.detectado) {
          capturadas++;
          setState(() {
            _progreso = capturadas;
            _mensaje = 'Muestra $capturadas de $_objetivo…';
          });
        } else {
          setState(() => _mensaje = r.mensaje);
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
      }
      if (!mounted) return;
      if (capturadas < _objetivo) {
        setState(() {
          _mensaje =
              'Solo se capturaron $capturadas de $_objetivo muestras. '
              'Mejora la iluminación e inténtalo de nuevo.';
        });
        return;
      }
      setState(() => _mensaje = 'Entrenando el modelo facial…');
      final estado = await _servicio.entrenar();
      if (!mounted) return;
      RostrosEnrolados.actualizarDesde(estado);
      setState(() {
        _exito = estado != null;
        _mensaje = estado == null
            ? 'No se pudo entrenar el modelo facial.'
            : 'Rostro registrado. El kiosco ya puede reconocer a '
                  '${widget.persona.nombres}.';
      });
    } catch (e) {
      if (mounted) setState(() => _mensaje = 'Error durante la captura: $e');
    } finally {
      if (mounted) setState(() => _capturando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      title: Row(
        children: [
          AvatarPersona(usuario: widget.persona, radio: 20),
          const SizedBox(width: AppEspacio.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Registrar rostro'),
                Text(
                  '${widget.persona.nombres} · DNI ${widget.persona.dni}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                color: Colors.black,
                child: AspectRatio(
                  aspectRatio: _camara?.value.aspectRatio ?? 4 / 3,
                  child: _camara == null
                      ? Center(
                          child: _exito
                              ? const SizedBox.shrink()
                              : const CircularProgressIndicator(),
                        )
                      : CameraPreview(_camara!),
                ),
              ),
            ),
            const SizedBox(height: AppEspacio.md),
            if (_capturando || _progreso > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: AppEspacio.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: _progreso / _objetivo,
                  ),
                ),
              ),
            BannerNota(
              icono: _exito ? Icons.verified_outlined : Icons.info_outline,
              texto: _mensaje,
              color: _exito ? AppColores.exito : esquema.primary,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _capturando
              ? null
              : () => Navigator.of(context).pop(_exito),
          child: Text(_exito ? 'Listo' : 'Cerrar'),
        ),
        if (!_exito)
          FilledButton.icon(
            onPressed: _listo && !_capturando ? _capturar : null,
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text(
              _capturando
                  ? 'Capturando $_progreso/$_objetivo…'
                  : 'Capturar $_objetivo muestras',
            ),
          ),
      ],
    );
  }
}
