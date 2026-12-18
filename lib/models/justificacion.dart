// Modelo: Solicitud para justificar una inasistencia.
import 'enums.dart';

class Justificacion {
  final String id;
  final String usuarioId;
  final String bloqueId;
  final DateTime fecha;
  final String motivo;
  final EstadoJustificacion estado;
  final DateTime fechaSolicitud;
  final String? motivoDecision;
  final String? resueltoPor;

  /// Archivo de la foto del certificado adjunto, si el alumno envió una.
  final String? adjunto;

  const Justificacion({
    required this.id,
    required this.usuarioId,
    required this.bloqueId,
    required this.fecha,
    required this.motivo,
    required this.estado,
    required this.fechaSolicitud,
    this.motivoDecision,
    this.resueltoPor,
    this.adjunto,
  });

  Justificacion copyWith({
    EstadoJustificacion? estado,
    String? motivoDecision,
    String? resueltoPor,
  }) => Justificacion(
    id: id,
    usuarioId: usuarioId,
    bloqueId: bloqueId,
    fecha: fecha,
    motivo: motivo,
    estado: estado ?? this.estado,
    fechaSolicitud: fechaSolicitud,
    motivoDecision: motivoDecision ?? this.motivoDecision,
    resueltoPor: resueltoPor ?? this.resueltoPor,
    adjunto: adjunto,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'usuarioId': usuarioId,
    'bloqueId': bloqueId,
    'fecha': fecha.toIso8601String(),
    'motivo': motivo,
    'estado': estado.name,
    'fechaSolicitud': fechaSolicitud.toIso8601String(),
    'motivoDecision': motivoDecision,
    'resueltoPor': resueltoPor,
    'adjunto': adjunto,
  };

  factory Justificacion.fromJson(Map<String, dynamic> json) => Justificacion(
    id: json['id'] as String,
    usuarioId: json['usuarioId'] as String,
    bloqueId: json['bloqueId'] as String,
    fecha: DateTime.parse(json['fecha'] as String),
    motivo: json['motivo'] as String,
    estado: EstadoJustificacionExt.parse(json['estado'] as String),
    fechaSolicitud: DateTime.parse(json['fechaSolicitud'] as String),
    motivoDecision: json['motivoDecision'] as String?,
    resueltoPor: json['resueltoPor'] as String?,
    adjunto: json['adjunto'] as String?,
  );
}
