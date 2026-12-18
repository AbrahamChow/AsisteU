// Modelo: Sede: filial de la universidad.

class Sede {
  final String id;
  final String nombre;
  final String direccion;
  final bool activa;

  const Sede({
    required this.id,
    required this.nombre,
    required this.direccion,
    this.activa = true,
  });

  Sede copyWith({String? nombre, String? direccion, bool? activa}) => Sede(
    id: id,
    nombre: nombre ?? this.nombre,
    direccion: direccion ?? this.direccion,
    activa: activa ?? this.activa,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'direccion': direccion,
    'activa': activa,
  };

  factory Sede.fromJson(Map<String, dynamic> json) => Sede(
    id: json['id'] as String,
    nombre: json['nombre'] as String,
    direccion: json['direccion'] as String,
    activa: json['activa'] as bool? ?? true,
  );
}
