// Modelo: Ingreso de una persona al campus.
import 'enums.dart';

class IngresoCampus {
  final String id;
  final String usuarioId;
  final DateTime fechaHora;
  final MetodoMarcado metodo;

  const IngresoCampus({
    required this.id,
    required this.usuarioId,
    required this.fechaHora,
    required this.metodo,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'usuarioId': usuarioId,
    'fechaHora': fechaHora.toIso8601String(),
    'metodo': metodo.name,
  };

  factory IngresoCampus.fromJson(Map<String, dynamic> json) => IngresoCampus(
    id: json['id'] as String,
    usuarioId: json['usuarioId'] as String,
    fechaHora: DateTime.parse(json['fechaHora'] as String),
    metodo: MetodoMarcadoExt.parse(json['metodo'] as String),
  );
}
