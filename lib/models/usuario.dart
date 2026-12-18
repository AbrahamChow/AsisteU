// Modelo: Persona registrada: alumno, docente o personal.
import 'enums.dart';

class Usuario {
  final String id;
  final String dni;
  final String nombres;
  final String correo;
  final String codigo;
  final Rol rol;
  final String password;
  final String escuela;
  final bool acceso;
  final String telefono;
  final String sedeId;

  const Usuario({
    required this.id,
    required this.dni,
    required this.nombres,
    required this.correo,
    required this.codigo,
    required this.rol,
    required this.password,
    required this.escuela,
    this.acceso = true,
    this.telefono = '',
    this.sedeId = '',
  });

  bool get esPersonal => rol != Rol.alumno;

  Usuario copyWith({
    String? id,
    String? dni,
    String? nombres,
    String? correo,
    String? codigo,
    Rol? rol,
    String? password,
    String? escuela,
    bool? acceso,
    String? telefono,
    String? sedeId,
  }) => Usuario(
    id: id ?? this.id,
    dni: dni ?? this.dni,
    nombres: nombres ?? this.nombres,
    correo: correo ?? this.correo,
    codigo: codigo ?? this.codigo,
    rol: rol ?? this.rol,
    password: password ?? this.password,
    escuela: escuela ?? this.escuela,
    acceso: acceso ?? this.acceso,
    telefono: telefono ?? this.telefono,
    sedeId: sedeId ?? this.sedeId,
  );

  String get iniciales {
    final partes = nombres
        .replaceAll('Ing.', '')
        .replaceAll('Dra.', '')
        .replaceAll('Mg.', '')
        .replaceAll('Dr.', '')
        .trim()
        .split(RegExp(r'\s+'));
    if (partes.isEmpty || partes.first.isEmpty) return '?';
    if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
    return '${partes.first[0]}${partes.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'dni': dni,
    'nombres': nombres,
    'correo': correo,
    'codigo': codigo,
    'rol': rol.name,
    'password': password,
    'escuela': escuela,
    'acceso': acceso,
    'telefono': telefono,
    'sedeId': sedeId,
  };

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
    id: json['id'] as String,
    dni: json['dni'] as String,
    nombres: json['nombres'] as String,
    correo: json['correo'] as String,
    codigo: json['codigo'] as String,
    rol: RolExt.parse(json['rol'] as String),
    password: json['password'] as String,
    escuela: json['escuela'] as String,
    acceso: json['acceso'] as bool? ?? true,
    telefono: json['telefono'] as String? ?? '',
    sedeId: json['sedeId'] as String? ?? '',
  );
}
