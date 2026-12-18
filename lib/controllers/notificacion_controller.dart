// Controlador (MVC): notificaciones.
import '../models/base_datos.dart';
import '../models/models.dart';

/// Controlador de notificaciones.
class NotificacionController {
  NotificacionController(this.db);

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;

  List<Notificacion> get notificaciones => db.notificaciones;

  List<Notificacion> notificacionesDe(String usuarioId) {
    final lista = db.notificaciones
        .where((n) => n.usuarioId == usuarioId)
        .toList();
    lista.sort((a, b) => b.fechaHora.compareTo(a.fechaHora));
    return lista;
  }

  int notificacionesNoLeidas(String usuarioId) => db.notificaciones
      .where((n) => n.usuarioId == usuarioId && !n.leida)
      .length;

  Future<void> marcarNotificacionLeida(String notificacionId) async {
    final indice = db.notificaciones.indexWhere((n) => n.id == notificacionId);
    if (indice < 0 || db.notificaciones[indice].leida) return;
    db.notificaciones[indice] = db.notificaciones[indice].copyWith(leida: true);
    await db.guardar();
  }

  Future<void> marcarTodasLeidas(String usuarioId) async {
    var cambio = false;
    for (var i = 0; i < db.notificaciones.length; i++) {
      if (db.notificaciones[i].usuarioId == usuarioId &&
          !db.notificaciones[i].leida) {
        db.notificaciones[i] = db.notificaciones[i].copyWith(leida: true);
        cambio = true;
      }
    }
    if (!cambio) return;
    await db.guardar();
  }
}
