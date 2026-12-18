// Modelo: Bloque semanal de clase de una sección.

class BloqueHorario {
  final String id;
  final String seccionId;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String aula;
  final String pabellon;
  final String piso;
  final bool aulaPorConfirmar;

  const BloqueHorario({
    required this.id,
    required this.seccionId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    required this.aula,
    required this.pabellon,
    required this.piso,
    this.aulaPorConfirmar = false,
  });

  BloqueHorario copyWith({
    String? aula,
    String? pabellon,
    String? piso,
    bool? aulaPorConfirmar,
  }) => BloqueHorario(
    id: id,
    seccionId: seccionId,
    diaSemana: diaSemana,
    horaInicio: horaInicio,
    horaFin: horaFin,
    aula: aula ?? this.aula,
    pabellon: pabellon ?? this.pabellon,
    piso: piso ?? this.piso,
    aulaPorConfirmar: aulaPorConfirmar ?? this.aulaPorConfirmar,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'seccionId': seccionId,
    'diaSemana': diaSemana,
    'horaInicio': horaInicio,
    'horaFin': horaFin,
    'aula': aula,
    'pabellon': pabellon,
    'piso': piso,
    'aulaPorConfirmar': aulaPorConfirmar,
  };

  factory BloqueHorario.fromJson(Map<String, dynamic> json) => BloqueHorario(
    id: json['id'] as String,
    seccionId: json['seccionId'] as String,
    diaSemana: json['diaSemana'] as int,
    horaInicio: json['horaInicio'] as String,
    horaFin: json['horaFin'] as String,
    aula: json['aula'] as String,
    pabellon: json['pabellon'] as String,
    piso: json['piso'] as String,
    aulaPorConfirmar: json['aulaPorConfirmar'] as bool? ?? false,
  );
}

/// Bloque horario en edición (antes de guardarse en una sección).
class BloqueBorrador {
  final String? id;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String aula;
  final String pabellon;
  final String piso;

  const BloqueBorrador({
    this.id,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    this.aula = '',
    this.pabellon = '',
    this.piso = '',
  });

  factory BloqueBorrador.desde(BloqueHorario b) => BloqueBorrador(
    id: b.id,
    diaSemana: b.diaSemana,
    horaInicio: b.horaInicio,
    horaFin: b.horaFin,
    aula: b.aula,
    pabellon: b.pabellon,
    piso: b.piso,
  );
}
