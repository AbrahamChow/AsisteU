// Modelo: Visitante externo registrado en puerta o en el terminal de visitas.

/// Documentos aceptados para identificar a un visitante.
const tiposDocumento = ['DNI', 'Carné de extranjería', 'Pasaporte'];

class Visitante {
  final String id;
  final String tipoDocumento;

  /// Número del documento (se guarda como "dni" por compatibilidad).
  final String dni;
  final String nombres;
  final String apellidos;
  final String motivo;
  final String areaDestino;

  /// Nombre del archivo de la foto tomada al registrarse, si hay.
  final String? fotoArchivo;
  final bool fotoCapturada;
  final DateTime fechaHoraEntrada;
  final DateTime? fechaHoraSalida;

  /// Id del usuario que lo registró, o [autorregistro] si lo hizo él mismo.
  final String registradoPor;

  static const autorregistro = 'autorregistro';

  const Visitante({
    required this.id,
    this.tipoDocumento = 'DNI',
    required this.dni,
    required this.nombres,
    this.apellidos = '',
    required this.motivo,
    required this.areaDestino,
    this.fotoArchivo,
    required this.fotoCapturada,
    required this.fechaHoraEntrada,
    this.fechaHoraSalida,
    required this.registradoPor,
  });

  Visitante copyWith({DateTime? fechaHoraSalida}) => Visitante(
    id: id,
    tipoDocumento: tipoDocumento,
    dni: dni,
    nombres: nombres,
    apellidos: apellidos,
    motivo: motivo,
    areaDestino: areaDestino,
    fotoArchivo: fotoArchivo,
    fotoCapturada: fotoCapturada,
    fechaHoraEntrada: fechaHoraEntrada,
    fechaHoraSalida: fechaHoraSalida ?? this.fechaHoraSalida,
    registradoPor: registradoPor,
  );

  bool get dentro => fechaHoraSalida == null;

  String get nombreCompleto =>
      apellidos.isEmpty ? nombres : '$nombres $apellidos';

  /// "DNI 12345678", "Pasaporte AB1234"...
  String get documento => '$tipoDocumento $dni';

  bool get autoregistrado => registradoPor == autorregistro;

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipoDocumento': tipoDocumento,
    'dni': dni,
    'nombres': nombres,
    'apellidos': apellidos,
    'motivo': motivo,
    'areaDestino': areaDestino,
    'fotoArchivo': fotoArchivo,
    'fotoCapturada': fotoCapturada,
    'fechaHoraEntrada': fechaHoraEntrada.toIso8601String(),
    'fechaHoraSalida': fechaHoraSalida?.toIso8601String(),
    'registradoPor': registradoPor,
  };

  factory Visitante.fromJson(Map<String, dynamic> json) => Visitante(
    id: json['id'] as String,
    tipoDocumento: json['tipoDocumento'] as String? ?? 'DNI',
    dni: json['dni'] as String,
    nombres: json['nombres'] as String,
    apellidos: json['apellidos'] as String? ?? '',
    motivo: json['motivo'] as String,
    areaDestino: json['areaDestino'] as String,
    fotoArchivo: json['fotoArchivo'] as String?,
    fotoCapturada: json['fotoCapturada'] as bool? ?? false,
    fechaHoraEntrada: DateTime.parse(json['fechaHoraEntrada'] as String),
    fechaHoraSalida: json['fechaHoraSalida'] == null
        ? null
        : DateTime.parse(json['fechaHoraSalida'] as String),
    registradoPor: json['registradoPor'] as String,
  );
}
