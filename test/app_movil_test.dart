import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asisteu/movil/cliente_api.dart';
import 'package:asisteu/movil/main_movil.dart';

Map<String, dynamic> _resumen() => {
  'alumno': {
    'nombre': 'Lucía Torres',
    'codigo': '20231001',
    'carrera': 'Ingeniería de Sistemas',
  },
  'periodo': '2026-II',
  'total': {
    'sesiones': 10,
    'asistidas': 6,
    'justificadas': 0,
    'inasistencias': 4,
    'porcentajeInasistencia': 40.0,
  },
  'cursos': [
    {
      'curso': 'Base de Datos',
      'seccion': 'A',
      'sesiones': 10,
      'asistidas': 6,
      'justificadas': 0,
      'inasistencias': 4,
      'porcentajeInasistencia': 40.0,
      'enRiesgo': true,
    },
  ],
  'horario': [
    {
      'curso': 'Base de Datos',
      'seccion': 'A',
      'dia': DateTime.now().weekday,
      'inicio': '08:00',
      'fin': '10:00',
      'aula': 'Pabellón A · Aula 201',
      'porConfirmar': false,
      'docente': 'Carlos Ruiz',
      'hoy': true,
    },
  ],
  'justificaciones': [],
  'ausencias': [
    {
      'id': 'b1|20261215',
      'curso': 'Base de Datos',
      'seccion': 'A',
      'fecha': DateTime(2026, 12, 15).toIso8601String(),
      'inicio': '08:00',
      'fin': '10:00',
    },
  ],
};

void main() {
  setUpAll(() async => initializeDateFormatting('es'));

  testWidgets('La app del alumno se conecta, ingresa y muestra su asistencia', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final pedidos = <String>[];
    final pc = MockClient((pedido) async {
      pedidos.add('${pedido.method} ${pedido.url.path}');
      final Object cuerpo = switch (pedido.url.path) {
        '/api/estado' => {'app': 'AsisteU', 'version': 1},
        '/api/sesion' => {
          'token': 'abc',
          'nombre': 'Lucía Torres',
          'codigo': '20231001',
        },
        '/api/resumen' => _resumen(),
        _ => {'mensaje': 'Justificación enviada.'},
      };
      return http.Response.bytes(
        utf8.encode(jsonEncode(cuerpo)),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ClienteApi(prefs, http_: pc);

    await tester.pumpWidget(AppAlumno(api: api));
    expect(find.text('Conecta con tu universidad'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '192.168.1.34');
    await tester.tap(find.text('Conectar'));
    await tester.pumpAndSettle();
    expect(api.servidor, '192.168.1.34');
    expect(find.text('Ingresar'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '20231001');
    await tester.enterText(find.byType(TextField).at(1), '12345678');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('Hola, Lucía'), findsOneWidget);
    expect(
      find.textContaining('30 % de faltas en Base de Datos'),
      findsOneWidget,
    );
    expect(find.text('En riesgo'), findsOneWidget);

    await tester.tap(find.text('Horario'));
    await tester.pumpAndSettle();
    expect(find.text('Pabellón A · Aula 201'), findsWidgets);

    await tester.tap(find.text('Justificar').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('1 falta que puedes justificar'),
      findsOneWidget,
    );
    await tester.tap(find.text('Justificar falta'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'Cita médica en el hospital regional.',
    );
    await tester.ensureVisible(find.text('Enviar a Secretaría'));
    await tester.tap(find.text('Enviar a Secretaría'));
    await tester.pumpAndSettle();
    expect(pedidos, contains('POST /api/justificaciones'));
    expect(find.text('Justificación enviada.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
