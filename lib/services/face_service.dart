import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'arranque_servicio_stub.dart'
    if (dart.library.io) 'arranque_servicio_io.dart';

class EstadoMotorFacial {
  final bool disponible;
  final bool cargando;
  final bool entrenado;
  final int personas;
  final int muestras;
  final Map<String, int> rostros;
  final String? mensaje;

  /// Versión del protocolo del servidor (1 si no la informa).
  final int version;

  const EstadoMotorFacial({
    this.version = 1,
    required this.disponible,
    this.cargando = false,
    required this.entrenado,
    required this.personas,
    required this.muestras,
    required this.rostros,
    this.mensaje,
  });

  factory EstadoMotorFacial.noDisponible(String mensaje) => EstadoMotorFacial(
    disponible: false,
    entrenado: false,
    personas: 0,
    muestras: 0,
    rostros: const {},
    mensaje: mensaje,
  );

  factory EstadoMotorFacial.fromJson(Map<String, dynamic> json) {
    final rostros = <String, int>{};
    final crudo = json['rostros'];
    if (crudo is Map) {
      crudo.forEach((clave, valor) {
        if (valor is num) rostros['$clave'] = valor.toInt();
      });
    }
    return EstadoMotorFacial(
      version: (json['version'] as num? ?? 1).toInt(),
      disponible: true,
      cargando: json['cargando'] == true,
      entrenado: json['entrenado'] == true,
      personas: (json['personas'] as num? ?? 0).toInt(),
      muestras: (json['muestras'] as num? ?? 0).toInt(),
      rostros: rostros,
    );
  }
}

class ResultadoReconocimientoFacial {
  final bool reconocido;
  final String? dni;
  final String motivo;
  final int rostros;
  final double? distancia;
  final bool servicioOk;

  const ResultadoReconocimientoFacial({
    required this.reconocido,
    required this.dni,
    required this.motivo,
    required this.rostros,
    this.distancia,
    this.servicioOk = true,
  });

  factory ResultadoReconocimientoFacial.error(String motivo) =>
      ResultadoReconocimientoFacial(
        reconocido: false,
        dni: null,
        motivo: motivo,
        rostros: 0,
        servicioOk: false,
      );

  factory ResultadoReconocimientoFacial.fromJson(Map<String, dynamic> json) =>
      ResultadoReconocimientoFacial(
        reconocido: json['reconocido'] == true,
        dni: json['dni'] as String?,
        motivo: json['motivo'] as String? ?? 'error',
        rostros: (json['rostros'] as num? ?? 0).toInt(),
        distancia: (json['distancia'] as num?)?.toDouble(),
      );
}

class ResultadoMuestraFacial {
  final bool ok;
  final bool detectado;
  final int total;
  final String mensaje;

  const ResultadoMuestraFacial({
    required this.ok,
    required this.detectado,
    required this.total,
    required this.mensaje,
  });
}

class FaceService {
  FaceService._();

  static final FaceService instancia = FaceService._();

  static const String baseUrl = String.fromEnvironment(
    'ASISTEU_FACE_URL',
    defaultValue: 'http://127.0.0.1:8765',
  );

  /// Versión mínima del servidor que entiende los grupos de visitantes.
  static const versionRequerida = 2;

  /// Grupo de rostros de los visitantes (ver face_server.py).
  static const grupoVisitantes = 'visitantes';

  final http.Client _cliente = http.Client();
  Future<bool>? _inicio;
  String? ultimoError;

  Future<bool> iniciar({bool forzar = false}) {
    if (forzar) {
      _inicio = null;
      ultimoError = null;
    }
    return _inicio ??= _iniciar();
  }

  Future<bool> _iniciar() async {
    if (await _salud()) {
      final actual = await estado();
      if (actual.version >= versionRequerida) return _esperarPreparado();
      // Quedó abierto un servidor de una versión anterior: se reinicia.
    }
    final error = await intentarLanzarServidorFacial(baseUrl);
    if (error != null) {
      ultimoError = error;
      return false;
    }
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (await _salud()) return _esperarPreparado();
    }
    ultimoError = 'El motor facial no respondió. Revisa que Python y OpenCV estén instalados en tools/.venv.';
    return false;
  }

  /// El motor abre el puerto enseguida pero puede seguir cargando (o
  /// descargando la primera vez) sus modelos; se espera hasta que termine.
  Future<bool> _esperarPreparado() async {
    final limite = DateTime.now().add(const Duration(minutes: 5));
    while (DateTime.now().isBefore(limite)) {
      final actual = await estado();
      if (!actual.disponible) return false;
      if (!actual.cargando) return true;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    ultimoError =
        'El motor facial tardó demasiado en cargar sus modelos. '
        'Revisa la conexión a internet o la carpeta tools/models.';
    return false;
  }

  Future<bool> _salud() async {
    try {
      final respuesta = await _cliente
          .get(Uri.parse('$baseUrl/estado'))
          .timeout(const Duration(seconds: 2));
      return respuesta.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<EstadoMotorFacial> estado() async {
    try {
      final respuesta = await _cliente
          .get(Uri.parse('$baseUrl/estado'))
          .timeout(const Duration(seconds: 4));
      if (respuesta.statusCode != 200) {
        return EstadoMotorFacial.noDisponible(
          'El motor facial respondió con estado ${respuesta.statusCode}.',
        );
      }
      return EstadoMotorFacial.fromJson(_json(respuesta));
    } catch (error) {
      ultimoError = '$error';
      return EstadoMotorFacial.noDisponible(
        'No se pudo consultar el motor facial.',
      );
    }
  }

  /// Reconoce el rostro de la imagen. Sin [grupo] busca entre alumnos y
  /// personal; con [grupoVisitantes], solo entre los visitantes.
  Future<ResultadoReconocimientoFacial> reconocer(
    Uint8List jpeg, {
    String? grupo,
  }) async {
    try {
      final respuesta = await _cliente
          .post(
            Uri.parse(
              '$baseUrl/reconocer',
            ).replace(queryParameters: grupo == null ? null : {'grupo': grupo}),
            headers: const {'Content-Type': 'image/jpeg'},
            body: jpeg,
          )
          .timeout(const Duration(seconds: 8));
      if (respuesta.statusCode != 200) {
        return ResultadoReconocimientoFacial.error('error_servicio');
      }
      return ResultadoReconocimientoFacial.fromJson(_json(respuesta));
    } catch (error) {
      ultimoError = '$error';
      return ResultadoReconocimientoFacial.error('servicio_no_disponible');
    }
  }

  /// Cuántos rostros hay en la imagen, o null si el motor no responde.
  Future<int?> detectar(Uint8List jpeg) async {
    try {
      final respuesta = await _cliente
          .post(
            Uri.parse('$baseUrl/detectar'),
            headers: const {'Content-Type': 'image/jpeg'},
            body: jpeg,
          )
          .timeout(const Duration(seconds: 8));
      if (respuesta.statusCode != 200) return null;
      return (_json(respuesta)['rostros'] as num? ?? 0).toInt();
    } catch (error) {
      ultimoError = '$error';
      return null;
    }
  }

  Future<ResultadoMuestraFacial> registrarMuestra({
    required String dni,
    required Uint8List jpeg,
    required int indice,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/registrar')
          .replace(queryParameters: {'dni': dni, 'indice': '$indice'});
      final respuesta = await _cliente
          .post(uri, headers: const {'Content-Type': 'image/jpeg'}, body: jpeg)
          .timeout(const Duration(seconds: 8));
      final datos = _json(respuesta);
      return ResultadoMuestraFacial(
        ok: datos['ok'] == true,
        detectado: datos['detectado'] == true,
        total: (datos['total'] as num? ?? 0).toInt(),
        mensaje:
            datos['mensaje'] as String? ??
            (datos['detectado'] == true
                ? 'Muestra capturada.'
                : 'No se detectó el rostro.'),
      );
    } catch (error) {
      ultimoError = '$error';
      return const ResultadoMuestraFacial(
        ok: false,
        detectado: false,
        total: 0,
        mensaje: 'No se pudo enviar la muestra al motor facial.',
      );
    }
  }

  Future<EstadoMotorFacial?> entrenar() async {
    try {
      final respuesta = await _cliente
          .post(Uri.parse('$baseUrl/entrenar'))
          .timeout(const Duration(seconds: 30));
      if (respuesta.statusCode != 200) return null;
      return EstadoMotorFacial.fromJson(_json(respuesta));
    } catch (error) {
      ultimoError = '$error';
      return null;
    }
  }

  Future<EstadoMotorFacial?> olvidar(String dni) async {
    try {
      final uri = Uri.parse('$baseUrl/olvidar')
          .replace(queryParameters: {'dni': dni});
      final respuesta = await _cliente
          .post(uri, headers: _cabeceraBorrado)
          .timeout(const Duration(seconds: 20));
      if (respuesta.statusCode != 200) return null;
      return EstadoMotorFacial.fromJson(_json(respuesta));
    } catch (error) {
      ultimoError = '$error';
      return null;
    }
  }

  /// Borra las muestras de todas las personas registradas en el motor.
  Future<EstadoMotorFacial?> reiniciar() async {
    try {
      final respuesta = await _cliente
          .post(Uri.parse('$baseUrl/reiniciar'), headers: _cabeceraBorrado)
          .timeout(const Duration(seconds: 30));
      if (respuesta.statusCode != 200) return null;
      return EstadoMotorFacial.fromJson(_json(respuesta));
    } catch (error) {
      ultimoError = '$error';
      return null;
    }
  }

  /// El motor solo acepta borrados que traen esta cabecera (ver face_server.py).
  static const _cabeceraBorrado = {'X-AsisteU': '1'};

  Map<String, dynamic> _json(http.Response respuesta) {
    final cuerpo = utf8.decode(respuesta.bodyBytes);
    final datos = jsonDecode(cuerpo);
    return datos is Map<String, dynamic> ? datos : <String, dynamic>{};
  }
}
