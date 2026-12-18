// Controlador (MVC): personas y cuentas de usuario.
import '../core/helpers.dart';
import '../models/base_datos.dart';
import '../models/models.dart';
import 'academico_controller.dart';

/// Controlador de personas: alumnos, docentes y personal, sus
/// datos, accesos y contraseñas.
class PersonasController {
  PersonasController(this.db, this.academico);

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;
  final AcademicoController academico;

  List<Usuario> get usuarios => db.usuarios;
  Usuario? usuarioPorId(String id) => db.usuarioPorId(id);

  List<Usuario> get docentes =>
      db.usuarios.where((u) => u.rol == Rol.docente).toList()
        ..sort((a, b) => a.nombres.compareTo(b.nombres));

  List<Usuario> get alumnos =>
      db.usuarios.where((u) => u.rol == Rol.alumno).toList()
        ..sort((a, b) => a.nombres.compareTo(b.nombres));

  List<Usuario> get personal =>
      db.usuarios.where((u) => u.rol != Rol.alumno).toList()
        ..sort((a, b) => a.nombres.compareTo(b.nombres));

  /// Crea o actualiza a una persona (alumno o personal) con sus datos.
  /// Si se indica [password] se habilita su acceso al sistema.
  Future<({String? error, String? id})> guardarPersona({
    String? id,
    required String dni,
    required String nombres,
    required String correo,
    required String codigo,
    required Rol rol,
    required String escuela,
    String telefono = '',
    String sedeId = '',
    String? password,
  }) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return (
        error: 'Solo el administrador del sistema puede registrar personas.',
        id: null,
      );
    }
    final dniLimpio = dni.trim();
    final nombresLimpios = nombres.trim();
    final correoLimpio = correo.trim().toLowerCase();
    final codigoLimpio = codigo.trim();
    if (dniLimpio.isEmpty || nombresLimpios.isEmpty || codigoLimpio.isEmpty) {
      return (error: 'Completa DNI, nombres y código.', id: null);
    }
    if (!RegExp(r'^\d{8}$').hasMatch(dniLimpio)) {
      return (error: 'El DNI debe tener 8 dígitos.', id: null);
    }
    if (correoLimpio.isNotEmpty && !correoValido(correoLimpio)) {
      return (error: 'Ingresa un correo válido.', id: null);
    }
    final clave = password?.trim() ?? '';
    if (clave.isNotEmpty && clave.length < 6) {
      return (
        error: 'La contraseña debe tener al menos 6 caracteres.',
        id: null,
      );
    }
    final sedeCarrera = academico.sedeDeCarrera(escuela);
    if (sedeId.isNotEmpty && sedeCarrera.isNotEmpty && sedeId != sedeCarrera) {
      return (error: 'La carrera elegida pertenece a otra filial.', id: null);
    }
    final conflicto = primero(
      db.usuarios,
      (u) =>
          u.id != id &&
          (u.dni == dniLimpio ||
              u.codigo.toLowerCase() == codigoLimpio.toLowerCase() ||
              (correoLimpio.isNotEmpty &&
                  u.correo.toLowerCase() == correoLimpio)),
    );
    if (conflicto != null) {
      return (
        error: 'El DNI, código o correo ya pertenece a ${conflicto.nombres}.',
        id: null,
      );
    }
    final correoFinal = correoLimpio.isEmpty
        ? '${codigoLimpio.toLowerCase()}@sin-correo.local'
        : correoLimpio;
    if (id == null) {
      final nuevo = Usuario(
        id: db.nuevoId('u'),
        dni: dniLimpio,
        nombres: nombresLimpios,
        correo: correoFinal,
        codigo: codigoLimpio,
        rol: rol,
        password: clave.isEmpty ? dniLimpio : clave,
        escuela: escuela.trim(),
        acceso: clave.isNotEmpty,
        telefono: telefono.trim(),
        sedeId: sedeId,
      );
      db.usuarios.add(nuevo);
      await db.guardar();
      return (error: null, id: nuevo.id);
    }
    final indice = db.usuarios.indexWhere((u) => u.id == id);
    if (indice < 0) return (error: 'Persona no encontrada.', id: null);
    final anterior = db.usuarios[indice];
    if (db.usuarioActual?.id == id && anterior.rol != rol) {
      return (error: 'No puedes cambiar tu propio rol.', id: null);
    }
    final actualizado = anterior.copyWith(
      dni: dniLimpio,
      nombres: nombresLimpios,
      correo: correoFinal,
      codigo: codigoLimpio,
      rol: rol,
      escuela: escuela.trim(),
      telefono: telefono.trim(),
      sedeId: sedeId,
      password: clave.isEmpty ? null : clave,
      acceso: clave.isEmpty ? null : true,
    );
    db.usuarios[indice] = actualizado;
    if (anterior.rol == Rol.docente && rol != Rol.docente) {
      db.secciones = [
        for (final s in db.secciones)
          s.docenteId == id ? s.copyWith(docenteId: '') : s,
      ];
    }
    if (anterior.rol == Rol.alumno && rol != Rol.alumno) {
      db.matriculas.remove(id);
    }
    if (db.usuarioActual?.id == id) db.usuarioActual = actualizado;
    await db.guardar();
    return (error: null, id: id);
  }

  Future<String?> eliminarPersona(String id) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede eliminar personas.';
    }
    if (db.usuarioActual?.id == id) {
      return 'No puedes eliminar tu propia cuenta.';
    }
    final persona = db.usuarioPorId(id);
    if (persona == null) return 'Persona no encontrada.';
    if (db.asistencias.any((a) => a.usuarioId == id)) {
      return '${persona.nombres} tiene asistencias registradas. '
          'Quita su acceso en lugar de eliminarlo para conservar el historial.';
    }
    db.usuarios.removeWhere((u) => u.id == id);
    db.matriculas.remove(id);
    db.secciones = [
      for (final s in db.secciones)
        s.docenteId == id ? s.copyWith(docenteId: '') : s,
    ];
    await db.guardar();
    return null;
  }

  Future<String?> crearUsuario({
    required String dni,
    required String nombres,
    required String correo,
    required String codigo,
    required Rol rol,
    required String password,
    required String escuela,
  }) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede crear usuarios.';
    }
    final dniLimpio = dni.trim();
    final nombresLimpios = nombres.trim();
    final correoLimpio = correo.trim().toLowerCase();
    final codigoLimpio = codigo.trim();
    final escuelaLimpia = escuela.trim();
    if (dniLimpio.isEmpty ||
        nombresLimpios.isEmpty ||
        correoLimpio.isEmpty ||
        codigoLimpio.isEmpty) {
      return 'Completa todos los campos obligatorios.';
    }
    if (!correoValido(correoLimpio)) {
      return 'Ingresa un correo válido.';
    }
    if (password.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    final conflicto = primero(
      db.usuarios,
      (u) =>
          u.dni.toLowerCase() == dniLimpio.toLowerCase() ||
          u.codigo.toLowerCase() == codigoLimpio.toLowerCase() ||
          u.correo.toLowerCase() == correoLimpio,
    );
    if (conflicto != null) {
      return 'El DNI, código o correo ya pertenece a ${conflicto.nombres}.';
    }
    db.usuarios.add(
      Usuario(
        id: db.nuevoId('u'),
        dni: dniLimpio,
        nombres: nombresLimpios,
        correo: correoLimpio,
        codigo: codigoLimpio,
        rol: rol,
        password: password,
        escuela: escuelaLimpia.isEmpty
            ? (db.usuarios.isEmpty ? 'General' : db.usuarios.first.escuela)
            : escuelaLimpia,
        acceso: true,
      ),
    );
    await db.guardar();
    return null;
  }

  Future<String?> habilitarAcceso(String usuarioId, String password) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede habilitar accesos.';
    }
    if (password.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    final indice = db.usuarios.indexWhere((u) => u.id == usuarioId);
    if (indice < 0) return 'Usuario no encontrado.';
    db.usuarios[indice] = db.usuarios[indice].copyWith(
      acceso: true,
      password: password,
    );
    await db.guardar();
    return null;
  }

  Future<String?> cambiarPassword(String usuarioId, String password) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede cambiar contraseñas.';
    }
    if (password.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    final indice = db.usuarios.indexWhere((u) => u.id == usuarioId);
    if (indice < 0) return 'Usuario no encontrado.';
    db.usuarios[indice] = db.usuarios[indice].copyWith(password: password);
    await db.guardar();
    return null;
  }

  Future<void> quitarAcceso(String usuarioId) async {
    if (db.usuarioActual?.rol != Rol.admin) return;
    if (db.usuarioActual?.id == usuarioId) return;
    final indice = db.usuarios.indexWhere((u) => u.id == usuarioId);
    if (indice < 0) return;
    db.usuarios[indice] = db.usuarios[indice].copyWith(acceso: false);
    await db.guardar();
  }

  Future<String?> actualizarUsuario({
    required String id,
    required String dni,
    required String nombres,
    required String correo,
    required String codigo,
    required Rol rol,
    required String escuela,
  }) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede editar usuarios.';
    }
    final indice = db.usuarios.indexWhere((u) => u.id == id);
    if (indice < 0) return 'Usuario no encontrado.';
    if (db.usuarioActual?.id == id && db.usuarios[indice].rol != rol) {
      return 'No puedes cambiar tu propio rol.';
    }
    final dniLimpio = dni.trim();
    final nombresLimpios = nombres.trim();
    final correoLimpio = correo.trim().toLowerCase();
    final codigoLimpio = codigo.trim();
    final escuelaLimpia = escuela.trim();
    if (dniLimpio.isEmpty ||
        nombresLimpios.isEmpty ||
        correoLimpio.isEmpty ||
        codigoLimpio.isEmpty) {
      return 'Completa todos los campos obligatorios.';
    }
    if (!correoValido(correoLimpio)) {
      return 'Ingresa un correo válido.';
    }
    final conflicto = primero(
      db.usuarios,
      (u) =>
          u.id != id &&
          (u.dni.toLowerCase() == dniLimpio.toLowerCase() ||
              u.codigo.toLowerCase() == codigoLimpio.toLowerCase() ||
              u.correo.toLowerCase() == correoLimpio),
    );
    if (conflicto != null) {
      return 'El DNI, código o correo ya pertenece a ${conflicto.nombres}.';
    }
    final actualizado = db.usuarios[indice].copyWith(
      dni: dniLimpio,
      nombres: nombresLimpios,
      correo: correoLimpio,
      codigo: codigoLimpio,
      rol: rol,
      escuela: escuelaLimpia.isEmpty
          ? db.usuarios[indice].escuela
          : escuelaLimpia,
    );
    db.usuarios[indice] = actualizado;
    if (db.usuarioActual?.id == actualizado.id) {
      db.usuarioActual = actualizado;
    }
    await db.guardar();
    return null;
  }
}
