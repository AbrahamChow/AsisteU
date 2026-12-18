import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';

const List<String> diasLargos = [
  '',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

const List<String> diasCortos = [
  '',
  'Lun',
  'Mar',
  'Mié',
  'Jue',
  'Vie',
  'Sáb',
  'Dom',
];

String capitalizar(String texto) =>
    texto.isEmpty ? texto : '${texto[0].toUpperCase()}${texto.substring(1)}';

String fechaLarga(DateTime fecha) =>
    capitalizar(DateFormat("EEEE d 'de' MMMM 'de' yyyy", 'es').format(fecha));

String fechaCorta(DateTime fecha) =>
    DateFormat('dd/MM/yyyy', 'es').format(fecha);

String horaCorta(DateTime fecha) =>
    '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';

String fechaHoraCorta(DateTime fecha) =>
    '${fechaCorta(fecha)} · ${horaCorta(fecha)}';

String saludoDelDia() {
  final hora = DateTime.now().hour;
  if (hora < 12) return 'Buenos días';
  if (hora < 19) return 'Buenas tardes';
  return 'Buenas noches';
}

String rangoBloque(BloqueHorario bloque) =>
    '${bloque.horaInicio} – ${bloque.horaFin}';

String ubicacionAula(BloqueHorario bloque) {
  final partes = <String>['Aula ${bloque.aula}'];
  if (bloque.pabellon.isNotEmpty) partes.add('Pabellón ${bloque.pabellon}');
  if (bloque.piso.isNotEmpty) partes.add('Piso ${bloque.piso}');
  return partes.join(' · ');
}

Color colorInasistencia(double porcentaje) {
  if (porcentaje >= 30) return const Color(0xFFC62828);
  if (porcentaje >= 20) return const Color(0xFFEF6C00);
  return const Color(0xFF2E7D32);
}

Color colorEstadoJustificacion(EstadoJustificacion estado) => switch (estado) {
  EstadoJustificacion.pendiente => const Color(0xFFEF6C00),
  EstadoJustificacion.aprobada => const Color(0xFF2E7D32),
  EstadoJustificacion.rechazada => const Color(0xFFC62828),
};

IconData iconoTipoNotificacion(TipoNotificacion tipo) => switch (tipo) {
  TipoNotificacion.asistencia => Icons.fingerprint,
  TipoNotificacion.justificacion => Icons.fact_check_outlined,
  TipoNotificacion.alerta => Icons.warning_amber_rounded,
  TipoNotificacion.sistema => Icons.info_outline,
};

String descripcionRol(Rol rol) => switch (rol) {
  Rol.admin => 'Control total del sistema: crea usuarios, asigna roles y supervisa la gestión.',
  Rol.alumno =>
    'Marca tu asistencia, consulta tu horario y justifica tus ausencias.',
  Rol.docente => 'Marca tu asistencia y da seguimiento a tus secciones.',
  Rol.administrativo => 'Gestiona justificaciones, horarios y reportes.',
  Rol.director => 'Consulta indicadores institucionales de asistencia.',
  Rol.seguridad => 'Registra ingresos al campus y visitantes externos.',
};

/// Un solo "@", algo antes y un dominio con punto después.
bool correoValido(String correo) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(correo.trim());
