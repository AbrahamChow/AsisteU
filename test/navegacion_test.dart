import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asisteu/controllers/controladores.dart';
import 'package:asisteu/models/models.dart';
import 'package:asisteu/main.dart';

Future<Controladores> _repositorioConSesion(String identificador) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final ctrl = Controladores.crear(prefs, demo: true);
  await ctrl.db.cargar();
  expect(ctrl.auth.login('admin', 'admin'), isTrue);
  final usuario = ctrl.auth.buscarUsuario(identificador);
  expect(usuario, isNotNull);
  final error = await ctrl.personas.habilitarAcceso(usuario!.id, '123456');
  expect(error, isNull);
  ctrl.auth.logout();
  final exito = ctrl.auth.login(identificador, '123456');
  expect(exito, isTrue);
  return ctrl;
}

Future<Controladores> _repositorioAdmin() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final ctrl = Controladores.crear(prefs, demo: true);
  await ctrl.db.cargar();
  expect(ctrl.auth.login('admin', 'admin'), isTrue);
  return ctrl;
}

Future<void> _montar(WidgetTester tester, Controladores ctrl) async {
  await tester.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProveedorControladores(
      controladores: ctrl,
      child: const AsisteUApp(modoKiosco: false),
    ),
  );
  await tester.pumpAndSettle();
}

/// Baja por el panel hasta que el texto quede a la vista.
Future<void> _desplazarHasta(WidgetTester tester, String texto) async {
  await tester.scrollUntilVisible(
    find.text(texto),
    300,
    // La lista del panel (no la del menú lateral).
    scrollable: find
        .ancestor(
          of: find.text('Asistencia por curso'),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  testWidgets('El alumno ve su panel con cursos e inasistencias', (
    tester,
  ) async {
    final ctrl = await _repositorioConSesion('70123451');
    await _montar(tester, ctrl);

    expect(find.text('Asistencia global'), findsOneWidget);
    expect(find.text('Mis cursos'), findsOneWidget);
    expect(find.text('Acciones rápidas'), findsWidgets);
  });

  testWidgets('El docente ve sus secciones y alumnos', (tester) async {
    final ctrl = await _repositorioConSesion('40123456');
    await _montar(tester, ctrl);

    expect(find.text('Secciones a cargo'), findsOneWidget);
    expect(find.text('Alumnos matriculados'), findsOneWidget);
    expect(find.text('Mis secciones'), findsOneWidget);
  });

  testWidgets('Seguridad ve el puesto de control', (tester) async {
    final ctrl = await _repositorioConSesion('40678901');
    await _montar(tester, ctrl);

    expect(find.text('Ingresos al campus hoy'), findsOneWidget);
    expect(find.text('Visitantes dentro'), findsOneWidget);
    expect(find.text('Puesto de control'), findsWidgets);
  });

  testWidgets('El administrativo ve justificaciones pendientes', (
    tester,
  ) async {
    final ctrl = await _repositorioConSesion('40456789');
    await _montar(tester, ctrl);

    expect(find.text('Justificaciones pendientes'), findsOneWidget);
    expect(find.text('Aulas por confirmar'), findsOneWidget);
    expect(find.text('Asistencia por curso'), findsOneWidget);
    await _desplazarHasta(tester, 'Solicitudes recientes');
    expect(find.text('Solicitudes recientes'), findsOneWidget);
  });

  testWidgets('El director ve indicadores institucionales', (tester) async {
    final ctrl = await _repositorioConSesion('40567890');
    await _montar(tester, ctrl);

    expect(find.text('Asistencia institucional'), findsOneWidget);
    expect(find.text('Inasistencia por curso'), findsOneWidget);
    expect(find.text('Reportes institucionales'), findsWidgets);
  });

  testWidgets('El administrador ve el panel y abre la gestión de usuarios', (
    tester,
  ) async {
    final ctrl = await _repositorioAdmin();
    await _montar(tester, ctrl);

    expect(find.text('Usuarios registrados'), findsOneWidget);
    expect(find.text('Asistencia por curso'), findsOneWidget);
    await _desplazarHasta(tester, 'Cuentas con acceso');
    expect(find.text('Crear usuarios y roles'), findsOneWidget);
    expect(find.text('Cuentas con acceso'), findsOneWidget);

    await tester.ensureVisible(find.text('Crear usuarios y roles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear usuarios y roles'));
    await tester.pumpAndSettle();

    expect(
      find.text('Buscar por nombre, DNI, código o correo'),
      findsOneWidget,
    );
    expect(find.text('Administrador del sistema'), findsOneWidget);
    expect(find.text('Lucía Quispe Huamán'), findsOneWidget);
    expect(find.text('Sin acceso'), findsWidgets);
  });

  test('El administrador crea usuarios y habilita su acceso', () async {
    final ctrl = await _repositorioAdmin();
    final error = await ctrl.personas.crearUsuario(
      dni: '70999999',
      nombres: 'Nuevo Usuario de Prueba',
      correo: 'nuevo@utea.edu.pe',
      codigo: '70999999',
      rol: Rol.alumno,
      password: 'clave123',
      escuela: 'Ingeniería de Sistemas e Informática',
    );
    expect(error, isNull);

    final creado = ctrl.auth.buscarUsuario('70999999');
    expect(creado, isNotNull);
    expect(creado!.acceso, isTrue);

    ctrl.auth.logout();
    expect(ctrl.auth.login('70999999', 'clave123'), isTrue);

    final alumno = ctrl.auth.buscarUsuario('70123451')!;
    expect(alumno.acceso, isFalse);
    expect(ctrl.auth.login('admin', 'admin'), isTrue);
    await ctrl.personas.habilitarAcceso(alumno.id, 'nuevaClave');
    ctrl.auth.logout();
    expect(ctrl.auth.login('70123451', 'nuevaClave'), isTrue);
  });

  test('Marcado de asistencia bloquea duplicados', () async {
    final ctrl = await _repositorioConSesion('70123451');
    final usuario = ctrl.auth.usuarioActual!;
    final ahora = DateTime.now();
    final sesiones = ctrl.academico
        .bloquesProgramadosDelDia(usuario, ahora)
        .where((s) => !ctrl.asistencia.yaMarco(usuario.id, s.bloque.id, ahora))
        .toList();
    if (sesiones.isEmpty) return;

    final primera = await ctrl.asistencia.marcarAsistencia(
      usuario,
      sesiones.first,
      MetodoMarcado.qr,
      forzarVentana: true,
    );
    expect(primera.exito, isTrue);

    final segunda = await ctrl.asistencia.marcarAsistencia(
      usuario,
      sesiones.first,
      MetodoMarcado.qr,
      forzarVentana: true,
    );
    expect(segunda.exito, isFalse);
    expect(
      ctrl.asistencia.yaMarco(
        usuario.id,
        sesiones.first.bloque.id,
        DateTime.now(),
      ),
      isTrue,
    );
  });
}
