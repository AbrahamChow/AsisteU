// Modelo: resultados y resúmenes que devuelven los controladores.
import 'asistencia.dart';
import 'bloque_horario.dart';
import 'curso.dart';
import 'enums.dart';
import 'seccion.dart';
import 'usuario.dart';

class BloqueProgramado {
  final BloqueHorario bloque;
  final DateTime inicio;
  final DateTime fin;

  const BloqueProgramado(this.bloque, this.inicio, this.fin);
}

class ResultadoOperacion {
  final bool exito;
  final String mensaje;

  const ResultadoOperacion(this.exito, this.mensaje);
}

class EstadisticaCurso {
  final String seccionId;
  final String cursoNombre;
  final String seccionNombre;
  final int sesiones;
  final int asistidas;
  final int justificadas;
  final int inasistencias;

  const EstadisticaCurso({
    required this.seccionId,
    required this.cursoNombre,
    required this.seccionNombre,
    required this.sesiones,
    required this.asistidas,
    required this.justificadas,
    required this.inasistencias,
  });

  double get porcentajeAsistencia =>
      sesiones == 0 ? 100 : (asistidas + justificadas) * 100 / sesiones;

  double get porcentajeInasistencia =>
      sesiones == 0 ? 0 : inasistencias * 100 / sesiones;
}

class ResumenAsistencia {
  final int sesiones;
  final int asistidas;
  final int justificadas;
  final int inasistencias;

  const ResumenAsistencia({
    required this.sesiones,
    required this.asistidas,
    required this.justificadas,
    required this.inasistencias,
  });

  double get porcentajeAsistencia =>
      sesiones == 0 ? 100 : (asistidas + justificadas) * 100 / sesiones;

  double get porcentajeInasistencia =>
      sesiones == 0 ? 0 : inasistencias * 100 / sesiones;
}

class ReporteAlumno {
  final Usuario alumno;
  final EstadisticaCurso estadistica;

  const ReporteAlumno(this.alumno, this.estadistica);
}

class CasoRiesgo {
  final Usuario alumno;
  final ResumenAsistencia resumen;

  const CasoRiesgo(this.alumno, this.resumen);
}

class ResumenCursoInstitucional {
  final String cursoId;
  final String cursoNombre;
  final String seccionNombre;
  final int alumnos;
  final int sesiones;
  final int asistidas;
  final int justificadas;
  final int inasistencias;

  const ResumenCursoInstitucional({
    required this.cursoId,
    required this.cursoNombre,
    required this.seccionNombre,
    required this.alumnos,
    required this.sesiones,
    required this.asistidas,
    required this.justificadas,
    required this.inasistencias,
  });

  double get porcentajeInasistencia =>
      sesiones == 0 ? 0 : inasistencias * 100 / sesiones;

  double get porcentajeAsistencia =>
      sesiones == 0 ? 100 : (asistidas + justificadas) * 100 / sesiones;
}

class ResumenInstitucional {
  final int alumnos;
  final int sesiones;
  final int asistidas;
  final int justificadas;
  final int inasistencias;
  final List<ResumenCursoInstitucional> porCurso;
  final List<CasoRiesgo> enRiesgo;

  const ResumenInstitucional({
    required this.alumnos,
    required this.sesiones,
    required this.asistidas,
    required this.justificadas,
    required this.inasistencias,
    required this.porCurso,
    required this.enRiesgo,
  });

  double get porcentajeInasistencia =>
      sesiones == 0 ? 0 : inasistencias * 100 / sesiones;

  double get porcentajeAsistencia =>
      sesiones == 0 ? 100 : (asistidas + justificadas) * 100 / sesiones;
}

class AusenciaJustificable {
  final BloqueHorario bloque;
  final Seccion seccion;
  final Curso curso;
  final DateTime fecha;

  const AusenciaJustificable({
    required this.bloque,
    required this.seccion,
    required this.curso,
    required this.fecha,
  });
}

class RegistroSesion {
  final Usuario alumno;
  final EstadoAsistencia estado;
  final Asistencia? asistencia;

  const RegistroSesion(this.alumno, this.estado, this.asistencia);
}

class SesionDictada {
  final BloqueHorario bloque;
  final DateTime fecha;

  const SesionDictada(this.bloque, this.fecha);
}

/// Un curso registrado (sección del semestre) con sus clases, de la más
/// reciente a la más antigua, incluida la de hoy aunque siga en curso.
class AsistenciaCurso {
  final Seccion seccion;
  final Curso? curso;
  final Usuario? docente;
  final List<SesionDictada> sesiones;

  const AsistenciaCurso({
    required this.seccion,
    required this.curso,
    required this.docente,
    required this.sesiones,
  });
}
