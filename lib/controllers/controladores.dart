// Controladores (MVC): punto único de acceso desde las vistas.
//
// Las vistas piden los controladores con Controladores.watch(context) (se
// redibujan cuando el modelo cambia) o Controladores.of(context) (para una
// acción puntual, sin redibujar), y llaman al controlador del tema:
// ctrl.academico, ctrl.asistencia, ctrl.personas, etc.
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

import '../services/face_service.dart';
import '../models/base_datos.dart';
import '../services/almacenamiento_service.dart';
import 'academico_controller.dart';
import 'asistencia_controller.dart';
import 'auth_controller.dart';
import 'campus_controller.dart';
import 'justificacion_controller.dart';
import 'notificacion_controller.dart';
import 'personas_controller.dart';

export 'academico_controller.dart';
export 'asistencia_controller.dart';
export 'auth_controller.dart';
export 'campus_controller.dart';
export 'justificacion_controller.dart';
export 'notificacion_controller.dart';
export 'personas_controller.dart';

class Controladores {
  Controladores._({
    required this.db,
    required this.auth,
    required this.personas,
    required this.academico,
    required this.asistencia,
    required this.justificacion,
    required this.campus,
    required this.notificacion,
  });

  /// Crea los controladores sobre el modelo [db].
  factory Controladores(BaseDatos db) {
    final academico = AcademicoController(db);
    final asistencia = AsistenciaController(db, academico);
    return Controladores._(
      db: db,
      auth: AuthController(db),
      personas: PersonasController(db, academico),
      academico: academico,
      asistencia: asistencia,
      justificacion: JustificacionController(db, academico, asistencia),
      campus: CampusController(db, rostros: FaceService.instancia),
      notificacion: NotificacionController(db),
    );
  }

  /// Modelo, servicio de almacenamiento y controladores listos para usar
  /// (falta llamar a `db.cargar()`).
  /// [sqlite] es la base de datos de la app; sin ella (pruebas) se usa una
  /// base en memoria.
  factory Controladores.crear(
    SharedPreferences prefs, {
    bool demo = false,
    Database? sqlite,
  }) => Controladores(
    BaseDatos(Almacenamiento(prefs, sqlite: sqlite), demo: demo),
  );

  /// Modelo: datos de la app. Avisa a las vistas cuando cambian.
  final BaseDatos db;
  final AuthController auth;
  final PersonasController personas;
  final AcademicoController academico;
  final AsistenciaController asistencia;
  final JustificacionController justificacion;
  final CampusController campus;
  final NotificacionController notificacion;

  /// Para usar dentro de build: la vista se redibuja cuando cambian los datos.
  static Controladores watch(BuildContext context) {
    context.watch<BaseDatos>();
    return context.read<Controladores>();
  }

  /// Para acciones (botones, diálogos): no redibuja la vista.
  static Controladores of(BuildContext context) =>
      context.read<Controladores>();
}

/// Pone el modelo y los controladores a disposición de las vistas.
class ProveedorControladores extends StatelessWidget {
  const ProveedorControladores({
    super.key,
    required this.controladores,
    required this.child,
  });

  final Controladores controladores;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BaseDatos>.value(value: controladores.db),
        Provider<Controladores>.value(value: controladores),
      ],
      child: child,
    );
  }
}
