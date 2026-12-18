import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asisteu/controllers/controladores.dart';
import 'package:asisteu/models/models.dart';
import 'package:asisteu/main.dart';
import 'package:asisteu/views/screens/academico/personas_tab.dart';
import 'package:asisteu/views/visitante_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  testWidgets('La pantalla de login muestra la marca AsisteU', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs, demo: true);
    await ctrl.db.cargar();

    await tester.pumpWidget(
      ProveedorControladores(
        controladores: ctrl,
        child: const AsisteUApp(modoKiosco: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ingresar'), findsWidgets);
    expect(find.text('Bienvenido'), findsOneWidget);
    expect(
      find.text('Ingresa con tu cuenta institucional para continuar.'),
      findsOneWidget,
    );

    expect(ctrl.auth.login('70123451', '123456'), isFalse);
    final exito = ctrl.auth.login('admin', 'admin');
    expect(exito, isTrue);
    expect(ctrl.auth.usuarioActual?.rol, Rol.admin);
  });

  testWidgets('El sistema arranca en el menú y Reportes pide iniciar sesión', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs, demo: true);
    await ctrl.db.cargar();
    await tester.binding.setSurfaceSize(const Size(1366, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    _simularSinCamara(tester);

    await tester.pumpWidget(
      ProveedorControladores(controladores: ctrl, child: const AsisteUApp()),
    );
    await tester.pumpAndSettle();

    // Menú con las cuatro opciones; ninguna cámara se enciende todavía.
    expect(find.text('Asistencia'), findsOneWidget);
    expect(find.text('Visitante'), findsOneWidget);
    expect(find.text('Reportes'), findsOneWidget);
    expect(find.text('Administración'), findsOneWidget);
    expect(find.text('Sin cuenta'), findsNWidgets(2));
    expect(find.text('Con cuenta'), findsNWidgets(2));

    // Visitante: sin cuenta, ofrece ingreso y salida, y vuelve al menú.
    await tester.tap(find.text('Visitante'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar ingreso'), findsOneWidget);
    expect(find.text('Registrar salida'), findsOneWidget);
    await tester.tap(find.text('Registrar salida'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '99999999');
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar salida'));
    await tester.pumpAndSettle();
    expect(
      find.text('No hay un ingreso activo con ese número de documento.'),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Administración'), findsOneWidget);

    // Reportes pide iniciar sesión y, al ingresar, abre directamente Reportes.
    await tester.tap(find.text('Reportes'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido'), findsOneWidget);
    expect(find.text('Volver al menú'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'admin');
    await tester.enterText(find.byType(TextField).at(1), 'admin');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(ctrl.auth.usuarioActual?.rol, Rol.admin);
    expect(find.text('Asistencia por curso'), findsNothing);
    expect(find.text('Reportes'), findsWidgets);
  });

  testWidgets('El formulario del visitante se muestra sin foto ni errores', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();
    _simularSinCamara(tester);
    for (final tamano in const [Size(1920, 1000), Size(800, 900)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = tamano;
      await tester.pumpWidget(
        ProveedorControladores(
          key: ValueKey(tamano),
          controladores: ctrl,
          child: const MaterialApp(home: VisitanteScreen()),
        ),
      );
      expect(find.text('No hay visitantes dentro del campus'), findsOneWidget);
      await tester.tap(find.text('Registrar ingreso'));
      await tester.pumpAndSettle();
      // Sin cámara aparece el aviso y se puede seguir sin foto.
      await tester.tap(find.text('Continuar sin foto'));
      await tester.pumpAndSettle();
      expect(find.text('Datos del visitante'), findsOneWidget);
      await tester.tap(find.text('Trámite'));
      await tester.pump();
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    tester.view.reset();
  });
  testWidgets('Un DNI ya registrado ofrece cargar la ficha de esa persona', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs, demo: true);
    await ctrl.db.cargar();
    await tester.binding.setSurfaceSize(const Size(1366, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final admin = ctrl.personas.usuarios.firstWhere((u) => u.rol == Rol.admin);

    await tester.pumpWidget(
      ProveedorControladores(
        controladores: ctrl,
        child: MaterialApp(
          home: FichaPersonaPage(persona: admin, esAlumno: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cargar sus datos'), findsNothing);

    // Se escribe en la ficha del administrador el DNI de una alumna.
    await tester.enterText(
      find.widgetWithText(TextFormField, admin.dni),
      '70123451',
    );
    await tester.pump();
    expect(find.textContaining('Lucía Quispe Huamán (Alumno'), findsOneWidget);

    await tester.tap(find.text('Cargar sus datos'));
    await tester.pumpAndSettle();
    expect(find.text('Cargar sus datos'), findsNothing);
    expect(
      find.widgetWithText(TextFormField, 'lucia.quispe@utea.edu.pe'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(TextFormField, 'Lucía Quispe Huamán'),
      findsOneWidget,
    );
  });
}

/// Simula un equipo sin cámaras conectadas.
void _simularSinCamara(WidgetTester tester) {
  const canal = MethodChannel('plugins.flutter.io/camera');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    canal,
    (llamada) async => llamada.method == 'availableCameras' ? [] : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      canal,
      null,
    ),
  );
}
