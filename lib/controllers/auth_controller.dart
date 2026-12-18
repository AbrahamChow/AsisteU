// Controlador (MVC): sesión del usuario.
import '../models/base_datos.dart';
import '../models/models.dart';

/// Controlador de sesión: iniciar y cerrar sesión.
class AuthController {
  AuthController(this.db);

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;

  Usuario? get usuarioActual => db.usuarioActual;

  Usuario? buscarUsuario(String identificador) {
    final texto = identificador.trim().toLowerCase();
    if (texto.isEmpty) return null;
    return primero(
      db.usuarios,
      (u) =>
          u.dni == texto ||
          u.codigo.toLowerCase() == texto ||
          u.correo.toLowerCase() == texto,
    );
  }

  bool login(String identificador, String password) {
    if (password.isEmpty) return false;
    final usuario = buscarUsuario(identificador);
    if (usuario == null || !usuario.acceso || usuario.password != password) {
      return false;
    }
    db.iniciarSesion(usuario);
    return true;
  }

  void logout() => db.cerrarSesion();
}
