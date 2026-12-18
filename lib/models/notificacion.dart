// Modelo: Aviso para un usuario.
import 'enums.dart';

class Notificacion {
  final String id;
  final String usuarioId;
  final String titulo;
  final String mensaje;
  final DateTime fechaHora;
  final TipoNotificacion tipo;
  final bool leida;

  const Notificacion({
    required this.id,
    required this.usuarioId,
    required this.titulo,
    required this.mensaje,
    required this.fechaHora,
    required this.tipo,
    this.leida = false,
  });

  Notificacion copyWith({bool? leida}) => Notificacion(
    id: id,
    usuarioId: usuarioId,
    titulo: titulo,
    mensaje: mensaje,
    fechaHora: fechaHora,
    tipo: tipo,
    leida: leida ?? this.leida,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'usuarioId': usuarioId,
    'titulo': titulo,
    'mensaje': mensaje,
    'fechaHora': fechaHora.toIso8601String(),
    'tipo': tipo.name,
    'leida': leida,
  };

  factory Notificacion.fromJson(Map<String, dynamic> json) => Notificacion(
    id: json['id'] as String,
    usuarioId: json['usuarioId'] as String,
    titulo: json['titulo'] as String,
    mensaje: json['mensaje'] as String,
    fechaHora: DateTime.parse(json['fechaHora'] as String),
    tipo: TipoNotificacionExt.parse(json['tipo'] as String),
    leida: json['leida'] as bool? ?? false,
  );
}
