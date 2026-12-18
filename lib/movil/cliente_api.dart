// App del alumno (Android): conexión con la PC del kiosco.
//
// La PC atiende en el puerto 8780 (ver lib/services/servidor_movil.dart). El
// celular guarda la dirección de la PC y el token de su sesión para no pedir
// los datos cada vez que se abre.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos_movil.dart';

/// Error que se muestra al alumno tal cual.
class ErrorApi implements Exception {
  ErrorApi(this.mensaje, {this.sinSesion = false});

  final String mensaje;

  /// La sesión venció: hay que volver a ingresar.
  final bool sinSesion;

  @override
  String toString() => mensaje;
}

class ClienteApi {
  ClienteApi(this._prefs, {http.Client? http_})
    : _http = http_ ?? http.Client();

  static const puerto = 8780;
  static const _claveServidor = 'movil_servidor';
  static const _claveToken = 'movil_token';
  static const _claveNombre = 'movil_nombre';

  final SharedPreferences _prefs;
  final http.Client _http;

  /// Dirección de la PC (por ejemplo 192.168.1.34).
  String? get servidor => _prefs.getString(_claveServidor);
  String? get token => _prefs.getString(_claveToken);
  String? get nombre => _prefs.getString(_claveNombre);

  Uri _uri(String ruta, [String? direccion]) {
    final base = (direccion ?? servidor ?? '').trim();
    final conPuerto = base.contains(':') ? base : '$base:$puerto';
    return Uri.parse('http://$conPuerto$ruta');
  }

  Map<String, String> get _cabeceras => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _enviar(
    Future<http.Response> Function() pedido, {
    Duration espera = const Duration(seconds: 8),
  }) async {
    final http.Response respuesta;
    try {
      respuesta = await pedido().timeout(espera);
    } on TimeoutException {
      throw ErrorApi(
        'La PC no responde. Revisa que la app AsisteU esté abierta en la PC '
        'y que ambos estén en la misma red Wi-Fi.',
      );
    } catch (_) {
      throw ErrorApi(
        'No se pudo conectar con la PC. Revisa la dirección y que estén en '
        'la misma red Wi-Fi.',
      );
    }
    Map<String, dynamic> datos;
    try {
      final decodificado = jsonDecode(utf8.decode(respuesta.bodyBytes));
      datos = decodificado is Map<String, dynamic> ? decodificado : {};
    } catch (_) {
      throw ErrorApi('La dirección no corresponde a una PC con AsisteU.');
    }
    if (respuesta.statusCode == 401 && token != null) {
      await _olvidarSesion();
      throw ErrorApi(
        '${datos['mensaje'] ?? 'Tu sesión terminó.'}',
        sinSesion: true,
      );
    }
    if (respuesta.statusCode >= 400) {
      throw ErrorApi('${datos['mensaje'] ?? 'La PC rechazó la solicitud.'}');
    }
    return datos;
  }

  /// Comprueba que en [direccion] haya una PC con AsisteU y la recuerda.
  Future<void> conectar(String direccion) async {
    final limpia = direccion.trim();
    if (limpia.isEmpty) throw ErrorApi('Escribe la dirección de la PC.');
    final datos = await _enviar(
      () => _http.get(_uri('/api/estado', limpia)),
      espera: const Duration(seconds: 5),
    );
    if (datos['app'] != 'AsisteU') {
      throw ErrorApi('La dirección no corresponde a una PC con AsisteU.');
    }
    await _prefs.setString(_claveServidor, limpia);
  }

  Future<void> olvidarServidor() async {
    await _olvidarSesion();
    await _prefs.remove(_claveServidor);
  }

  Future<void> ingresar(String usuario, String clave) async {
    final datos = await _enviar(
      () => _http.post(
        _uri('/api/sesion'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'usuario': usuario.trim(), 'clave': clave}),
      ),
    );
    await _prefs.setString(_claveToken, '${datos['token']}');
    await _prefs.setString(_claveNombre, '${datos['nombre']}');
  }

  Future<void> salir() async {
    if (token != null) {
      try {
        await _http
            .delete(_uri('/api/sesion'), headers: _cabeceras)
            .timeout(const Duration(seconds: 4));
      } catch (_) {
        // Aunque la PC no responda, en el celular la sesión se cierra.
      }
    }
    await _olvidarSesion();
  }

  Future<void> _olvidarSesion() async {
    await _prefs.remove(_claveToken);
    await _prefs.remove(_claveNombre);
  }

  Future<ResumenAlumno> resumen() async {
    final datos = await _enviar(
      () => _http.get(_uri('/api/resumen'), headers: _cabeceras),
    );
    return ResumenAlumno.fromJson(datos);
  }

  Future<String> justificar({
    required String ausenciaId,
    required String motivo,
    Uint8List? foto,
  }) async {
    final datos = await _enviar(
      () => _http.post(
        _uri('/api/justificaciones'),
        headers: _cabeceras,
        body: jsonEncode({
          'ausencia': ausenciaId,
          'motivo': motivo,
          if (foto != null) 'foto': base64Encode(foto),
        }),
      ),
      espera: const Duration(seconds: 30),
    );
    return '${datos['mensaje'] ?? 'Justificación enviada.'}';
  }
}
