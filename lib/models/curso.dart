// Modelo: Curso del plan de estudios.

class Curso {
  final String id;
  final String nombre;
  final String escuela;
  final String ciclo;

  const Curso({
    required this.id,
    required this.nombre,
    required this.escuela,
    required this.ciclo,
  });

  Curso copyWith({String? nombre, String? escuela, String? ciclo}) => Curso(
    id: id,
    nombre: nombre ?? this.nombre,
    escuela: escuela ?? this.escuela,
    ciclo: ciclo ?? this.ciclo,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'escuela': escuela,
    'ciclo': ciclo,
  };

  factory Curso.fromJson(Map<String, dynamic> json) => Curso(
    id: json['id'] as String,
    nombre: json['nombre'] as String,
    escuela: json['escuela'] as String,
    ciclo: json['ciclo'] as String,
  );
}
