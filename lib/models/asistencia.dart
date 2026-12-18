// Modelo: Marca de asistencia a una clase.
import 'enums.dart';

class Asistencia {
  final String id;
  final String usuarioId;
  final String bloqueId;
  final DateTime fecha;
  final DateTime horaRegistro;
  final MetodoMarcado metodo;

  const Asistencia({
    required this.id,
    required this.usuarioId,
    required this.bloqueId,
    required this.fecha,
    required this.horaRegistro,
    required this.metodo,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'usuarioId': usuarioId,
    'bloqueId': bloqueId,
    'fecha': fecha.toIso8601String(),
    'horaRegistro': horaRegistro.toIso8601String(),
    'metodo': metodo.name,
  };

  factory Asistencia.fromJson(Map<String, dynamic> json) => Asistencia(
    id: json['id'] as String,
    usuarioId: json['usuarioId'] as String,
    bloqueId: json['bloqueId'] as String,
    fecha: DateTime.parse(json['fecha'] as String),
    horaRegistro: DateTime.parse(json['horaRegistro'] as String),
    metodo: MetodoMarcadoExt.parse(json['metodo'] as String),
  );
}
