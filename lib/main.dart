import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'controllers/controladores.dart';
import 'services/almacenamiento_service.dart';
import 'services/servidor_movil.dart';
import 'views/menu_inicio_screen.dart';
import 'views/login_screen.dart';
import 'views/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final prefs = await SharedPreferences.getInstance();
  // Los datos van en una base SQLite en la carpeta de datos de la app.
  final carpeta = await getApplicationSupportDirectory();
  await carpeta.create(recursive: true);
  final sqlite = Almacenamiento.abrirArchivo(
    '${carpeta.path}${Platform.pathSeparator}asisteu.db',
  );
  final ctrl = Controladores.crear(prefs, sqlite: sqlite);
  await ctrl.db.cargar();
  if (ctrl.auth.usuarioActual != null) ctrl.auth.logout();
  // Servicio para la app Android del alumno (red local, puerto 8780).
  final servidor = ServidorMovil(ctrl);
  ServidorMovil.actual = servidor;
  unawaited(servidor.iniciar());
  runApp(
    ProveedorControladores(controladores: ctrl, child: const AsisteUApp()),
  );
}

class AsisteUApp extends StatelessWidget {
  const AsisteUApp({super.key, this.modoKiosco = true});

  final bool modoKiosco;

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    return MaterialApp(
      title: 'AsisteU',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.claro,
      darkTheme: AppTheme.oscuro,
      themeMode: ThemeMode.light,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: usuario == null
          ? (modoKiosco ? const MenuInicioScreen() : const LoginScreen())
          : AppShell(key: ValueKey(usuario.id)),
    );
  }
}
