// Controlador (MVC): asistencia a clases.
import 'dart:math';

import '../core/fechas.dart';
import '../models/base_datos.dart';
import '../models/models.dart';
import 'academico_controller.dart';

/// Controlador de asistencia: marcado, sesiones dictadas,
/// estadísticas y reportes.
class AsistenciaController {
  AsistenciaController(this.db, this.academico);

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;
  final AcademicoController academico;

  List<Asistencia> get asistencias => db.asistencias;

  /// Minutos antes del inicio de la clase desde los que una llegada a la
  /// universidad (kiosco facial) o un marcado cuenta como asistencia.
  static const int minutosAnticipacion = 20;

  List<Asistencia> get asistenciasOrdenadas {
    final copia = [...asistencias];
    copia.sort((a, b) => b.horaRegistro.compareTo(a.horaRegistro));
    return copia;
  }

  DateTime aperturaDe(BloqueProgramado sesion) =>
      sesion.inicio.subtract(const Duration(minutes: minutosAnticipacion));

  bool ventanaAbierta(BloqueProgramado sesion, DateTime ahora) {
    return !ahora.isBefore(aperturaDe(sesion)) && !ahora.isAfter(sesion.fin);
  }

  /// Sesión cuya ventana de marcado está abierta ahora (en curso o que empieza
  /// dentro de los próximos [minutosAnticipacion] minutos).
  BloqueProgramado? sesionParaMarcar(Usuario usuario, DateTime ahora) {
    for (final sesion in academico.bloquesProgramadosDelDia(usuario, ahora)) {
      if (ventanaAbierta(sesion, ahora)) return sesion;
    }
    return null;
  }

  bool yaMarco(String usuarioId, String bloqueId, DateTime fecha) {
    final clave = claveFecha(fecha);
    return db.asistencias.any(
      (a) =>
          a.usuarioId == usuarioId &&
          a.bloqueId == bloqueId &&
          claveFecha(a.fecha) == clave,
    );
  }

  Asistencia? asistenciaDe(String usuarioId, String bloqueId, DateTime fecha) {
    final clave = claveFecha(fecha);
    return primero(
      db.asistencias,
      (a) =>
          a.usuarioId == usuarioId &&
          a.bloqueId == bloqueId &&
          claveFecha(a.fecha) == clave,
    );
  }

  Future<ResultadoOperacion> marcarAsistencia(
    Usuario usuario,
    BloqueProgramado sesion,
    MetodoMarcado metodo, {
    bool forzarVentana = false,
    DateTime? momento,
  }) async {
    final ahora = momento ?? DateTime.now();
    final fecha = DateTime(ahora.year, ahora.month, ahora.day);
    if (sesion.bloque.diaSemana != fecha.weekday) {
      return const ResultadoOperacion(
        false,
        'El bloque seleccionado no corresponde al día de hoy.',
      );
    }
    if (!academico.bloquesDe(usuario).any((b) => b.id == sesion.bloque.id)) {
      return const ResultadoOperacion(
        false,
        'No estás matriculado o asignado a esta sesión.',
      );
    }
    if (yaMarco(usuario.id, sesion.bloque.id, fecha)) {
      return const ResultadoOperacion(
        false,
        'Ya registraste tu asistencia para esta sesión.',
      );
    }
    if (!ventanaAbierta(sesion, ahora) && !forzarVentana) {
      return const ResultadoOperacion(
        false,
        'La ventana horaria de marcado está cerrada. Puedes registrar una justificación.',
      );
    }
    db.asistencias.add(
      Asistencia(
        id: db.nuevoId('asis'),
        usuarioId: usuario.id,
        bloqueId: sesion.bloque.id,
        fecha: fecha,
        horaRegistro: ahora,
        metodo: metodo,
      ),
    );
    final curso = db.nombreCursoDe(sesion.bloque);
    db.notificaciones.add(
      Notificacion(
        id: db.nuevoId('not'),
        usuarioId: usuario.id,
        titulo: 'Asistencia registrada',
        mensaje:
            'Se registró tu asistencia en $curso · Aula ${sesion.bloque.aula} a las ${hhmm(ahora)} mediante ${metodo.etiqueta}.',
        fechaHora: ahora,
        tipo: TipoNotificacion.asistencia,
      ),
    );
    await db.guardar();
    return ResultadoOperacion(
      true,
      'Asistencia registrada en $curso · Aula ${sesion.bloque.aula} a las ${hhmm(ahora)}.',
    );
  }

  List<DateTime> sesionesRealizadas(BloqueHorario bloque, {DateTime? hasta}) {
    final seccion = db.seccionDeBloque(bloque);
    final periodo = seccion == null
        ? null
        : db.periodoPorCodigo(seccion.periodo);
    final desde = periodo?.inicio ?? db.periodoInicio;
    var limite = hasta ?? DateTime.now();
    if (periodo != null) {
      final finPeriodo = periodo.fin.add(const Duration(days: 1));
      if (finPeriodo.isBefore(limite)) limite = finPeriodo;
    }
    final resultado = <DateTime>[];
    for (
      var fecha = DateTime(desde.year, desde.month, desde.day);
      !fecha.isAfter(limite);
      fecha = fecha.add(const Duration(days: 1))
    ) {
      if (fecha.weekday != bloque.diaSemana) continue;
      final fin = fechaConHora(fecha, bloque.horaFin);
      if (!fin.isAfter(limite)) {
        resultado.add(DateTime(fecha.year, fecha.month, fecha.day));
      }
    }
    return resultado;
  }

  EstadisticaCurso estadisticaCurso(Usuario usuario, Seccion seccion) {
    var sesiones = 0;
    var asistidas = 0;
    var justificadas = 0;
    final bloquesSeccion = db.bloques.where((b) => b.seccionId == seccion.id);
    for (final bloque in bloquesSeccion) {
      for (final fecha in sesionesRealizadas(bloque)) {
        sesiones++;
        final clave = claveFecha(fecha);
        final asistio = db.asistencias.any(
          (a) =>
              a.usuarioId == usuario.id &&
              a.bloqueId == bloque.id &&
              claveFecha(a.fecha) == clave,
        );
        if (asistio) {
          asistidas++;
          continue;
        }
        final justificada = db.justificaciones.any(
          (j) =>
              j.usuarioId == usuario.id &&
              j.bloqueId == bloque.id &&
              claveFecha(j.fecha) == clave &&
              j.estado == EstadoJustificacion.aprobada,
        );
        if (justificada) justificadas++;
      }
    }
    final curso = db.cursoDeSeccion(seccion);
    return EstadisticaCurso(
      seccionId: seccion.id,
      cursoNombre: curso?.nombre ?? 'Curso',
      seccionNombre: seccion.nombre,
      sesiones: sesiones,
      asistidas: asistidas,
      justificadas: justificadas,
      inasistencias: max(0, sesiones - asistidas - justificadas),
    );
  }

  List<EstadisticaCurso> estadisticasDe(Usuario usuario) {
    final lista = academico
        .seccionesDe(usuario)
        .map((s) => estadisticaCurso(usuario, s))
        .toList();
    lista.sort((a, b) => a.cursoNombre.compareTo(b.cursoNombre));
    return lista;
  }

  ResumenAsistencia resumenDe(Usuario usuario, {String? cursoId}) {
    var sesiones = 0;
    var asistidas = 0;
    var justificadas = 0;
    var inasistencias = 0;
    for (final seccion in academico.seccionesDe(usuario)) {
      if (cursoId != null && seccion.cursoId != cursoId) continue;
      final estadistica = estadisticaCurso(usuario, seccion);
      sesiones += estadistica.sesiones;
      asistidas += estadistica.asistidas;
      justificadas += estadistica.justificadas;
      inasistencias += estadistica.inasistencias;
    }
    return ResumenAsistencia(
      sesiones: sesiones,
      asistidas: asistidas,
      justificadas: justificadas,
      inasistencias: inasistencias,
    );
  }

  /// Sesiones ya dictadas de una sección, de la más reciente a la más antigua.
  /// Clases dictadas de la sección, más las de hoy aunque sigan en curso
  /// (para ver quién ya marcó sin esperar a que termine la clase).
  List<SesionDictada> sesionesDeSeccion(String seccionId) {
    final hoy = DateTime.now();
    final fechaHoy = DateTime(hoy.year, hoy.month, hoy.day);
    final seccion = db.seccionPorId(seccionId);
    final periodo = seccion == null
        ? null
        : db.periodoPorCodigo(seccion.periodo);
    final lista = <SesionDictada>[
      for (final bloque in db.bloques.where(
        (b) => b.seccionId == seccionId,
      )) ...[
        for (final fecha in sesionesRealizadas(bloque))
          SesionDictada(bloque, fecha),
        if (bloque.diaSemana == fechaHoy.weekday &&
            (periodo == null || periodo.contiene(fechaHoy)) &&
            !fechaConHora(fechaHoy, bloque.horaFin).isBefore(hoy))
          SesionDictada(bloque, fechaHoy),
      ],
    ];
    lista.sort((a, b) {
      final porFecha = b.fecha.compareTo(a.fecha);
      return porFecha != 0
          ? porFecha
          : b.bloque.horaInicio.compareTo(a.bloque.horaInicio);
    });
    return lista;
  }

  /// Cursos registrados en el semestre vigente, con sus clases para revisar
  /// quién marcó asistencia en cada una.
  List<AsistenciaCurso> asistenciaPorCurso() {
    final lista = [
      for (final seccion in academico.seccionesDelPeriodo)
        AsistenciaCurso(
          seccion: seccion,
          curso: db.cursoDeSeccion(seccion),
          docente: seccion.docenteId.isEmpty
              ? null
              : db.usuarioPorId(seccion.docenteId),
          sesiones: sesionesDeSeccion(seccion.id),
        ),
    ];
    lista.sort(
      (a, b) => (a.curso?.nombre ?? '').compareTo(b.curso?.nombre ?? ''),
    );
    return lista;
  }

  /// Borra una asistencia registrada (por ejemplo, una marcada por error).
  /// Solo administración puede hacerlo.
  Future<String?> eliminarAsistencia(String asistenciaId) async {
    if (!db.esGestor) return 'Solo administración puede eliminar asistencias.';
    final antes = db.asistencias.length;
    db.asistencias.removeWhere((a) => a.id == asistenciaId);
    if (db.asistencias.length == antes) return 'La asistencia ya no existe.';
    await db.guardar();
    return null;
  }

  /// Quién asistió, quién justificó y quién faltó en una sesión concreta.
  List<RegistroSesion> asistenciaDeSesion(SesionDictada sesion) {
    final clave = claveFecha(sesion.fecha);
    final lista = <RegistroSesion>[];
    for (final alumno in academico.alumnosDeSeccion(sesion.bloque.seccionId)) {
      final marca = primero(
        db.asistencias,
        (a) =>
            a.usuarioId == alumno.id &&
            a.bloqueId == sesion.bloque.id &&
            claveFecha(a.fecha) == clave,
      );
      if (marca != null) {
        lista.add(RegistroSesion(alumno, EstadoAsistencia.asistio, marca));
        continue;
      }
      final justificada = db.justificaciones.any(
        (j) =>
            j.usuarioId == alumno.id &&
            j.bloqueId == sesion.bloque.id &&
            claveFecha(j.fecha) == clave &&
            j.estado == EstadoJustificacion.aprobada,
      );
      lista.add(
        RegistroSesion(
          alumno,
          justificada ? EstadoAsistencia.justificado : EstadoAsistencia.falto,
          null,
        ),
      );
    }
    return lista;
  }

  List<ReporteAlumno> reporteSeccion(String seccionId) {
    final seccion = db.seccionPorId(seccionId);
    if (seccion == null) return [];
    final lista = academico
        .alumnosDeSeccion(seccionId)
        .map(
          (alumno) => ReporteAlumno(alumno, estadisticaCurso(alumno, seccion)),
        )
        .toList();
    lista.sort(
      (a, b) => b.estadistica.porcentajeInasistencia.compareTo(
        a.estadistica.porcentajeInasistencia,
      ),
    );
    return lista;
  }

  ResumenInstitucional resumenInstitucional({String? cursoId}) {
    final alumnos = db.usuarios.where((u) => u.rol == Rol.alumno).toList();
    final seccionesFiltradas = academico.seccionesDelPeriodo
        .where((s) => cursoId == null || s.cursoId == cursoId)
        .toList();
    final acumulados = <String, _AcumuladoCurso>{};
    var sesiones = 0;
    var asistidas = 0;
    var justificadas = 0;
    var inasistencias = 0;
    final riesgos = <CasoRiesgo>[];

    for (final alumno in alumnos) {
      var alumnoSesiones = 0;
      var alumnoAsistidas = 0;
      var alumnoJustificadas = 0;
      var alumnoInasistencias = 0;
      for (final seccion in seccionesFiltradas) {
        if (!(db.matriculas[alumno.id] ?? const <String>[]).contains(
          seccion.id,
        )) {
          continue;
        }
        final estadistica = estadisticaCurso(alumno, seccion);
        alumnoSesiones += estadistica.sesiones;
        alumnoAsistidas += estadistica.asistidas;
        alumnoJustificadas += estadistica.justificadas;
        alumnoInasistencias += estadistica.inasistencias;
        final acumulado = acumulados.putIfAbsent(
          seccion.id,
          () => _AcumuladoCurso(seccion),
        );
        acumulado.alumnos++;
        acumulado.sesiones += estadistica.sesiones;
        acumulado.asistidas += estadistica.asistidas;
        acumulado.justificadas += estadistica.justificadas;
        acumulado.inasistencias += estadistica.inasistencias;
      }
      sesiones += alumnoSesiones;
      asistidas += alumnoAsistidas;
      justificadas += alumnoJustificadas;
      inasistencias += alumnoInasistencias;
      if (alumnoSesiones > 0) {
        final resumen = ResumenAsistencia(
          sesiones: alumnoSesiones,
          asistidas: alumnoAsistidas,
          justificadas: alumnoJustificadas,
          inasistencias: alumnoInasistencias,
        );
        if (resumen.porcentajeInasistencia >= 30) {
          riesgos.add(CasoRiesgo(alumno, resumen));
        }
      }
    }

    riesgos.sort(
      (a, b) => b.resumen.porcentajeInasistencia.compareTo(
        a.resumen.porcentajeInasistencia,
      ),
    );
    final porCurso = acumulados.values
        .map(
          (a) => ResumenCursoInstitucional(
            cursoId: a.seccion.cursoId,
            cursoNombre: db.cursoDeSeccion(a.seccion)?.nombre ?? 'Curso',
            seccionNombre: a.seccion.nombre,
            alumnos: a.alumnos,
            sesiones: a.sesiones,
            asistidas: a.asistidas,
            justificadas: a.justificadas,
            inasistencias: a.inasistencias,
          ),
        )
        .toList();
    porCurso.sort(
      (a, b) => b.porcentajeInasistencia.compareTo(a.porcentajeInasistencia),
    );

    return ResumenInstitucional(
      alumnos: alumnos.length,
      sesiones: sesiones,
      asistidas: asistidas,
      justificadas: justificadas,
      inasistencias: inasistencias,
      porCurso: porCurso,
      enRiesgo: riesgos,
    );
  }

  /// Deja el sistema como recién empezado para una exposición: borra la
  /// actividad (asistencias, justificaciones, ingresos, visitantes y
  /// notificaciones) pero conserva personas, cursos, horarios y matrículas.
  /// Antes guarda una copia de seguridad de todos los datos.
  /// Es solo para la demostración: se usa desde el menú de inicio, sin sesión.
  Future<String?> restablecerParaExponer() async {
    await db.respaldarDatosActuales('antes de restablecer');
    db.asistencias = [];
    db.justificaciones = [];
    db.ingresos = [];
    db.visitantes = [];
    db.notificaciones = [];
    await db.guardar();
    return null;
  }
}

class _AcumuladoCurso {
  final Seccion seccion;
  int alumnos = 0;
  int sesiones = 0;
  int asistidas = 0;
  int justificadas = 0;
  int inasistencias = 0;

  _AcumuladoCurso(this.seccion);
}
