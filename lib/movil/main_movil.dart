// App del alumno (Android).
//
// Se compila aparte de la app de escritorio, desde el mismo proyecto:
//   flutter build apk -t lib/movil/main_movil.dart
//
// El alumno consulta su asistencia, su horario y sus justificaciones, y
// puede justificar una falta con la foto del certificado. La asistencia se
// sigue marcando solo con el rostro en el kiosco.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import 'cliente_api.dart';
import 'pantallas_movil.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final prefs = await SharedPreferences.getInstance();
  runApp(AppAlumno(api: ClienteApi(prefs)));
}

class AppAlumno extends StatelessWidget {
  const AppAlumno({super.key, required this.api});

  final ClienteApi api;

  /// Tema de escritorio con avisos a lo ancho del celular.
  static ThemeData get tema {
    final base = AppTheme.claro;
    final esquema = base.colorScheme;
    return base.copyWith(
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        showCloseIcon: true,
        closeIconColor: esquema.surface,
        backgroundColor: esquema.onSurface,
        contentTextStyle: TextStyle(color: esquema.surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AsisteU Alumno',
      debugShowCheckedModeBanner: false,
      theme: tema,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: api.servidor == null
          ? PantallaConexion(api: api)
          : api.token == null
          ? PantallaIngreso(api: api)
          : PantallaPrincipal(api: api),
    );
  }
}
