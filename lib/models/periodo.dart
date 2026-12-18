// Modelo: Semestre académico.

/// Semestre académico (p. ej. 2026-II). Cada curso se programa por semestre:
/// las secciones, horarios, docente y matrículas pertenecen a un periodo.
class Periodo {
  final String codigo;
  final DateTime inicio;
  final DateTime fin;

  const Periodo({
    required this.codigo,
    required this.inicio,
    required this.fin,
  });

  bool contiene(DateTime fecha) {
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    return !dia.isBefore(inicio) && !dia.isAfter(fin);
  }

  Map<String, dynamic> toJson() => {
    'codigo': codigo,
    'inicio': inicio.toIso8601String(),
    'fin': fin.toIso8601String(),
  };

  factory Periodo.fromJson(Map<String, dynamic> json) => Periodo(
    codigo: json['codigo'] as String,
    inicio: DateTime.parse(json['inicio'] as String),
    fin: DateTime.parse(json['fin'] as String),
  );
}
