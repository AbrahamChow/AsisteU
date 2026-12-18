import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asisteu/controllers/controladores.dart';
import 'package:asisteu/services/servidor_movil.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('es'));

  late Controladores ctrl;
  late ServidorMovil servidor;
  late HttpClient cliente;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ctrl = Controladores.crear(prefs, demo: true);
    await ctrl.db.cargar();
    servidor = ServidorMovil(ctrl, puerto: 0);
    await servidor.iniciar();
    cliente = HttpClient();
  });

  tearDown(() async {
    cliente.close(force: true);
    await servidor.detener();
  });

  Future<(int, Map<String, dynamic>)> pedir(
    String metodo,
    String ruta, {
    Object? cuerpo,
    String? token,
  }) async {
    final uri = Uri.parse('http://127.0.0.1:${servidor.puertoReal}$ruta');
    final solicitud = await cliente.openUrl(metodo, uri);
    if (token != null) {
      solicitud.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (cuerpo != null) {
      solicitud.headers.contentType = ContentType.json;
      solicitud.write(jsonEncode(cuerpo));
    }
    final respuesta = await solicitud.close();
    final texto = await utf8.decodeStream(respuesta);
    return (respuesta.statusCode, jsonDecode(texto) as Map<String, dynamic>);
  }

  test('El servidor responde y solo deja entrar alumnos', () async {
    final (codigoEstado, estado) = await pedir('GET', '/api/estado');
    expect(codigoEstado, 200);
    expect(estado['app'], 'AsisteU');

    final (codigoMalo, _) = await pedir(
      'POST',
      '/api/sesion',
      cuerpo: {'usuario': '20231001', 'clave': 'incorrecta'},
    );
    expect(codigoMalo, 401);

    final (codigoAdmin, admin) = await pedir(
      'POST',
      '/api/sesion',
      cuerpo: {'usuario': 'admin', 'clave': 'admin'},
    );
    expect(codigoAdmin, 401);
    expect(admin['mensaje'], contains('alumnos'));

    final (sinToken, _) = await pedir('GET', '/api/resumen');
    expect(sinToken, 401);
  });

  test('El alumno ve su resumen y justifica una falta', () async {
    final alumna = ctrl.personas.alumnos.firstWhere(
      (u) => u.codigo == '20231001',
    );
    final (codigo, sesion) = await pedir(
      'POST',
      '/api/sesion',
      cuerpo: {'usuario': alumna.codigo, 'clave': alumna.password},
    );
    expect(codigo, 200);
    final token = sesion['token'] as String;

    final (codigoResumen, resumen) = await pedir(
      'GET',
      '/api/resumen',
      token: token,
    );
    expect(codigoResumen, 200);
    expect(resumen['alumno']['nombre'], alumna.nombres);
    expect(resumen['cursos'], isNotEmpty);
    expect(resumen['horario'], isNotEmpty);

    final ausencias = resumen['ausencias'] as List;
    if (ausencias.isNotEmpty) {
      final antes = ctrl.justificacion.justificacionesDe(alumna.id).length;
      final (corto, _) = await pedir(
        'POST',
        '/api/justificaciones',
        token: token,
        cuerpo: {'ausencia': ausencias.first['id'], 'motivo': 'corto'},
      );
      expect(corto, 422);
      final (ok, respuesta) = await pedir(
        'POST',
        '/api/justificaciones',
        token: token,
        cuerpo: {
          'ausencia': ausencias.first['id'],
          'motivo': 'Cita médica en el hospital regional.',
        },
      );
      expect(ok, 200, reason: '${respuesta['mensaje']}');
      expect(ctrl.justificacion.justificacionesDe(alumna.id).length, antes + 1);
    }

    final (cerrar, _) = await pedir('DELETE', '/api/sesion', token: token);
    expect(cerrar, 200);
    final (despues, _) = await pedir('GET', '/api/resumen', token: token);
    expect(despues, 401);
  });
}
