// Modelo: Sección de un curso en un semestre.

class Seccion {
  final String id;
  final String cursoId;
  final String docenteId;
  final String nombre;
  final String periodo;

  const Seccion({
    required this.id,
    required this.cursoId,
    required this.docenteId,
    required this.nombre,
    required this.periodo,
  });

  Seccion copyWith({
    String? cursoId,
    String? docenteId,
    String? nombre,
    String? periodo,
  }) => Seccion(
    id: id,
    cursoId: cursoId ?? this.cursoId,
    docenteId: docenteId ?? this.docenteId,
    nombre: nombre ?? this.nombre,
    periodo: periodo ?? this.periodo,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'cursoId': cursoId,
    'docenteId': docenteId,
    'nombre': nombre,
    'periodo': periodo,
  };

  factory Seccion.fromJson(Map<String, dynamic> json) => Seccion(
    id: json['id'] as String,
    cursoId: json['cursoId'] as String,
    docenteId: json['docenteId'] as String,
    nombre: json['nombre'] as String,
    periodo: json['periodo'] as String,
  );
}
