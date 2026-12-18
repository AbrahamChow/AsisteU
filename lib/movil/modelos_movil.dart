// App del alumno (Android): datos que envía la PC, ya interpretados.

double _numero(Object? valor) => valor is num ? valor.toDouble() : 0;
int _entero(Object? valor) => valor is num ? valor.toInt() : 0;
String _texto(Object? valor) => valor == null ? '' : '$valor';
List<Map<String, dynamic>> _lista(Object? valor) => [
  if (valor is List)
    for (final e in valor)
      if (e is Map<String, dynamic>) e,
];

class ResumenAlumno {
  const ResumenAlumno({
    required this.nombre,
    required this.codigo,
    required this.carrera,
    required this.periodo,
    required this.total,
    required this.cursos,
    required this.horario,
    required this.justificaciones,
    required this.ausencias,
  });

  final String nombre;
  final String codigo;
  final String carrera;
  final String periodo;
  final AsistenciaCurso total;
  final List<AsistenciaCurso> cursos;
  final List<ClaseHorario> horario;
  final List<JustificacionAlumno> justificaciones;
  final List<AusenciaPendiente> ausencias;

  List<AsistenciaCurso> get enRiesgo =>
      cursos.where((c) => c.enRiesgo).toList();

  factory ResumenAlumno.fromJson(Map<String, dynamic> json) {
    final alumno = (json['alumno'] as Map<String, dynamic>?) ?? const {};
    return ResumenAlumno(
      nombre: _texto(alumno['nombre']),
      codigo: _texto(alumno['codigo']),
      carrera: _texto(alumno['carrera']),
      periodo: _texto(json['periodo']),
      total: AsistenciaCurso.fromJson({
        ...((json['total'] as Map<String, dynamic>?) ?? const {}),
        'curso': 'Todos los cursos',
      }),
      cursos: _lista(json['cursos']).map(AsistenciaCurso.fromJson).toList(),
      horario: _lista(json['horario']).map(ClaseHorario.fromJson).toList(),
      justificaciones: _lista(json['justificaciones'])
          .map(JustificacionAlumno.fromJson)
          .toList(),
      ausencias: _lista(json['ausencias'])
          .map(AusenciaPendiente.fromJson)
          .toList(),
    );
  }
}

class AsistenciaCurso {
  const AsistenciaCurso({
    required this.curso,
    required this.seccion,
    required this.sesiones,
    required this.asistidas,
    required this.justificadas,
    required this.inasistencias,
    required this.porcentajeInasistencia,
    required this.enRiesgo,
  });

  final String curso;
  final String seccion;
  final int sesiones;
  final int asistidas;
  final int justificadas;
  final int inasistencias;
  final double porcentajeInasistencia;
  final bool enRiesgo;

  /// Porcentaje de asistencia (asistidas + justificadas).
  double get porcentajeAsistencia => sesiones == 0
      ? 100
      : ((asistidas + justificadas) * 100 / sesiones).clamp(0, 100);

  factory AsistenciaCurso.fromJson(Map<String, dynamic> json) {
    final sesiones = _entero(json['sesiones']);
    final inasistencia = _numero(json['porcentajeInasistencia']);
    return AsistenciaCurso(
      curso: _texto(json['curso']),
      seccion: _texto(json['seccion']),
      sesiones: sesiones,
      asistidas: _entero(json['asistidas']),
      justificadas: _entero(json['justificadas']),
      inasistencias: _entero(json['inasistencias']),
      porcentajeInasistencia: inasistencia,
      enRiesgo:
          json['enRiesgo'] == true || (sesiones > 0 && inasistencia >= 30),
    );
  }
}

class ClaseHorario {
  const ClaseHorario({
    required this.curso,
    required this.seccion,
    required this.dia,
    required this.inicio,
    required this.fin,
    required this.aula,
    required this.porConfirmar,
    required this.docente,
    required this.hoy,
  });

  final String curso;
  final String seccion;

  /// 1 = lunes … 7 = domingo.
  final int dia;
  final String inicio;
  final String fin;
  final String aula;
  final bool porConfirmar;
  final String docente;
  final bool hoy;

  factory ClaseHorario.fromJson(Map<String, dynamic> json) => ClaseHorario(
    curso: _texto(json['curso']),
    seccion: _texto(json['seccion']),
    dia: _entero(json['dia']),
    inicio: _texto(json['inicio']),
    fin: _texto(json['fin']),
    aula: _texto(json['aula']),
    porConfirmar: json['porConfirmar'] == true,
    docente: _texto(json['docente']),
    hoy: json['hoy'] == true,
  );
}

enum EstadoSolicitud { pendiente, aprobada, rechazada }

class JustificacionAlumno {
  const JustificacionAlumno({
    required this.curso,
    required this.fecha,
    required this.motivo,
    required this.estado,
    required this.respuesta,
    required this.conFoto,
  });

  final String curso;
  final DateTime fecha;
  final String motivo;
  final EstadoSolicitud estado;
  final String? respuesta;
  final bool conFoto;

  factory JustificacionAlumno.fromJson(Map<String, dynamic> json) =>
      JustificacionAlumno(
        curso: _texto(json['curso']),
        fecha: DateTime.tryParse(_texto(json['fecha'])) ?? DateTime.now(),
        motivo: _texto(json['motivo']),
        estado: EstadoSolicitud.values.firstWhere(
          (e) => e.name == json['estado'],
          orElse: () => EstadoSolicitud.pendiente,
        ),
        respuesta: json['respuesta'] as String?,
        conFoto: json['conFoto'] == true,
      );
}

class AusenciaPendiente {
  const AusenciaPendiente({
    required this.id,
    required this.curso,
    required this.seccion,
    required this.fecha,
    required this.inicio,
    required this.fin,
  });

  final String id;
  final String curso;
  final String seccion;
  final DateTime fecha;
  final String inicio;
  final String fin;

  factory AusenciaPendiente.fromJson(Map<String, dynamic> json) =>
      AusenciaPendiente(
        id: _texto(json['id']),
        curso: _texto(json['curso']),
        seccion: _texto(json['seccion']),
        fecha: DateTime.tryParse(_texto(json['fecha'])) ?? DateTime.now(),
        inicio: _texto(json['inicio']),
        fin: _texto(json['fin']),
      );
}
