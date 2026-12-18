// Modelo: Escuela profesional (carrera), ligada a una sede.

class Escuela {
  final String id;
  final String nombre;
  final String sedeId;
  final bool activa;

  const Escuela({
    required this.id,
    required this.nombre,
    required this.sedeId,
    this.activa = true,
  });

  Escuela copyWith({String? nombre, String? sedeId, bool? activa}) => Escuela(
    id: id,
    nombre: nombre ?? this.nombre,
    sedeId: sedeId ?? this.sedeId,
    activa: activa ?? this.activa,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'sedeId': sedeId,
    'activa': activa,
  };

  factory Escuela.fromJson(Map<String, dynamic> json) => Escuela(
    id: json['id'] as String,
    nombre: json['nombre'] as String,
    sedeId: json['sedeId'] as String,
    activa: json['activa'] as bool? ?? true,
  );
}
