// Modelo: enumeraciones del dominio y sus etiquetas.
import 'package:flutter/material.dart';

enum Rol { admin, alumno, docente, administrativo, director, seguridad }

extension RolExt on Rol {
  String get etiqueta => switch (this) {
    Rol.admin => 'Administrador del sistema',
    Rol.alumno => 'Alumno',
    Rol.docente => 'Docente',
    Rol.administrativo => 'Personal administrativo',
    Rol.director => 'Director / Coordinador',
    Rol.seguridad => 'Personal de seguridad',
  };

  String get etiquetaCorta => switch (this) {
    Rol.admin => 'Admin',
    Rol.alumno => 'Alumno',
    Rol.docente => 'Docente',
    Rol.administrativo => 'Administrativo',
    Rol.director => 'Dirección',
    Rol.seguridad => 'Seguridad',
  };

  IconData get icono => switch (this) {
    Rol.admin => Icons.admin_panel_settings_outlined,
    Rol.alumno => Icons.school_outlined,
    Rol.docente => Icons.co_present_outlined,
    Rol.administrativo => Icons.badge_outlined,
    Rol.director => Icons.account_balance_outlined,
    Rol.seguridad => Icons.shield_outlined,
  };

  static Rol parse(String valor) =>
      Rol.values.firstWhere((r) => r.name == valor, orElse: () => Rol.alumno);
}

enum MetodoMarcado { biometria, qr, facial }

extension MetodoMarcadoExt on MetodoMarcado {
  String get etiqueta => switch (this) {
    MetodoMarcado.biometria => 'Biometría',
    MetodoMarcado.qr => 'Código QR',
    MetodoMarcado.facial => 'Reconocimiento facial',
  };

  IconData get icono => switch (this) {
    MetodoMarcado.biometria => Icons.fingerprint,
    MetodoMarcado.qr => Icons.qr_code_2_outlined,
    MetodoMarcado.facial => Icons.face_retouching_natural,
  };

  static MetodoMarcado parse(String valor) => MetodoMarcado.values.firstWhere(
    (m) => m.name == valor,
    orElse: () => MetodoMarcado.qr,
  );
}

enum EstadoJustificacion { pendiente, aprobada, rechazada }

extension EstadoJustificacionExt on EstadoJustificacion {
  String get etiqueta => switch (this) {
    EstadoJustificacion.pendiente => 'Pendiente',
    EstadoJustificacion.aprobada => 'Aprobada',
    EstadoJustificacion.rechazada => 'Rechazada',
  };

  static EstadoJustificacion parse(String valor) =>
      EstadoJustificacion.values.firstWhere(
        (e) => e.name == valor,
        orElse: () => EstadoJustificacion.pendiente,
      );
}

enum TipoNotificacion { asistencia, justificacion, alerta, sistema }

extension TipoNotificacionExt on TipoNotificacion {
  static TipoNotificacion parse(String valor) =>
      TipoNotificacion.values.firstWhere(
        (t) => t.name == valor,
        orElse: () => TipoNotificacion.sistema,
      );
}

enum EstadoAsistencia { asistio, justificado, falto }

extension EstadoAsistenciaExt on EstadoAsistencia {
  String get etiqueta => switch (this) {
    EstadoAsistencia.asistio => 'Asistió',
    EstadoAsistencia.justificado => 'Justificado',
    EstadoAsistencia.falto => 'Faltó',
  };

  Color get color => switch (this) {
    EstadoAsistencia.asistio => const Color(0xFF2E7D32),
    EstadoAsistencia.justificado => const Color(0xFF1565C0),
    EstadoAsistencia.falto => const Color(0xFFC62828),
  };

  IconData get icono => switch (this) {
    EstadoAsistencia.asistio => Icons.check_circle_outline,
    EstadoAsistencia.justificado => Icons.assignment_turned_in_outlined,
    EstadoAsistencia.falto => Icons.cancel_outlined,
  };
}
