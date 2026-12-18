// Controlador (MVC): gestión académica.
import '../core/fechas.dart';
import '../models/base_datos.dart';
import '../models/models.dart';

/// Controlador académico: semestres, sedes, escuelas, cursos,
/// secciones, horarios y matrículas.
class AcademicoController {
  AcademicoController(this.db);

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;

  List<Sede> get sedes => db.sedes;
  List<Escuela> get escuelas => db.escuelas;
  List<Curso> get cursos => db.cursos;
  List<Seccion> get secciones => db.secciones;
  List<BloqueHorario> get bloques => db.bloques;
  List<Periodo> get periodos => db.periodos;
  Map<String, List<String>> get matriculas => db.matriculas;
  String get periodoActual => db.periodoActual;
  Periodo? periodoPorCodigo(String codigo) => db.periodoPorCodigo(codigo);
  Curso? cursoPorId(String id) => db.cursoPorId(id);
  Seccion? seccionPorId(String id) => db.seccionPorId(id);
  BloqueHorario? bloquePorId(String id) => db.bloquePorId(id);
  Curso? cursoDeSeccion(Seccion seccion) => db.cursoDeSeccion(seccion);
  Usuario? docenteDeSeccion(Seccion seccion) => db.docenteDeSeccion(seccion);
  Seccion? seccionDeBloque(BloqueHorario bloque) => db.seccionDeBloque(bloque);
  String nombreCursoDe(BloqueHorario bloque) => db.nombreCursoDe(bloque);

  /// Carrera del curso al que pertenece el bloque ('' si no se sabe).
  String carreraDeBloque(BloqueHorario bloque) {
    final seccion = db.seccionPorId(bloque.seccionId);
    if (seccion == null) return '';
    return db.cursoPorId(seccion.cursoId)?.escuela ?? '';
  }

  String nombreSede(String sedeId) => db.nombreSede(sedeId);

  String get periodoEtiqueta => db.periodoActual;

  List<String> get periodosDisponibles {
    final codigos = <String>{
      db.periodoActual,
      for (final periodo in db.periodos) periodo.codigo,
      for (final seccion in db.secciones) seccion.periodo,
    }..removeWhere((periodo) => periodo.trim().isEmpty);
    final lista = codigos.toList()..sort(compararPeriodos);
    return lista;
  }

  /// Semestres registrados, del más reciente al más antiguo.
  List<Periodo> get periodosOrdenados {
    final lista = [...periodos]
      ..sort((a, b) => compararPeriodos(b.codigo, a.codigo));
    return lista;
  }

  Periodo get periodoVigente =>
      db.periodoPorCodigo(db.periodoActual) ??
      db.periodoEstimado(db.periodoActual);

  /// Sugerencia del siguiente semestre a partir del más reciente registrado.
  String get siguientePeriodoSugerido {
    final lista = periodosDisponibles;
    final ultimo = lista.isEmpty ? '${DateTime.now().year}-I' : lista.last;
    final partes = ultimo.split('-');
    final anio = int.tryParse(partes.first) ?? DateTime.now().year;
    final segundo = partes.length > 1 && partes[1].toUpperCase() == 'II';
    return segundo ? '${anio + 1}-I' : '$anio-II';
  }

  Periodo periodoSugerido(String codigo) => db.periodoEstimado(codigo);

  List<Seccion> get seccionesDelPeriodo =>
      db.secciones.where((s) => s.periodo == db.periodoActual).toList();

  List<BloqueHorario> get bloquesDelPeriodo {
    final ids = seccionesDelPeriodo.map((s) => s.id).toSet();
    return db.bloques.where((b) => ids.contains(b.seccionId)).toList();
  }

  Future<void> cambiarPeriodo(String periodo) async {
    final limpio = periodo.trim();
    if (limpio.isEmpty || limpio == db.periodoActual) return;
    if (db.periodoPorCodigo(limpio) == null) {
      db.periodos.add(db.periodoEstimado(limpio));
    }
    db.periodoActual = limpio;
    await db.guardar();
  }

  /// Crea o edita un semestre. Si [activar] es true, pasa a ser el semestre
  /// vigente: el kiosco y los paneles trabajan con sus cursos y horarios.
  Future<String?> guardarPeriodo({
    String? codigoAnterior,
    required String codigo,
    required DateTime inicio,
    required DateTime fin,
    bool activar = false,
  }) async {
    if (!db.esGestor) {
      return 'Solo administración puede gestionar semestres.';
    }
    final limpio = codigo.trim().toUpperCase();
    if (!RegExp(r'^\d{4}-(I|II|III|0)$').hasMatch(limpio)) {
      return 'Usa el formato AAAA-I o AAAA-II (p. ej. 2027-I).';
    }
    final dInicio = DateTime(inicio.year, inicio.month, inicio.day);
    final dFin = DateTime(fin.year, fin.month, fin.day);
    if (!dFin.isAfter(dInicio)) {
      return 'La fecha de fin debe ser posterior a la de inicio.';
    }
    final duplicado = db.periodos.any(
      (p) => p.codigo == limpio && p.codigo != codigoAnterior,
    );
    if (duplicado) return 'El semestre $limpio ya existe.';
    final nuevo = Periodo(codigo: limpio, inicio: dInicio, fin: dFin);
    if (codigoAnterior == null) {
      db.periodos.add(nuevo);
    } else {
      final indice = db.periodos.indexWhere((p) => p.codigo == codigoAnterior);
      if (indice < 0) return 'Semestre no encontrado.';
      db.periodos[indice] = nuevo;
      if (codigoAnterior != limpio) {
        db.secciones = [
          for (final s in db.secciones)
            s.periodo == codigoAnterior ? s.copyWith(periodo: limpio) : s,
        ];
        if (db.periodoActual == codigoAnterior) db.periodoActual = limpio;
      }
    }
    if (activar) db.periodoActual = limpio;
    if (db.periodoActual == limpio) db.periodoInicio = dInicio;
    await db.guardar();
    return null;
  }

  Future<String?> eliminarPeriodo(String codigo) async {
    if (!db.esGestor) return 'Solo administración puede gestionar semestres.';
    if (codigo == db.periodoActual) {
      return 'No puedes eliminar el semestre vigente. Activa otro primero.';
    }
    final usadas = db.secciones.where((s) => s.periodo == codigo).length;
    if (usadas > 0) {
      return 'El semestre tiene $usadas curso(s) programado(s); su historial se conserva.';
    }
    db.periodos.removeWhere((p) => p.codigo == codigo);
    await db.guardar();
    return null;
  }

  List<Seccion> seccionesDeCurso(String cursoId, {String? periodo}) {
    final codigo = periodo ?? db.periodoActual;
    final lista =
        db.secciones
            .where((s) => s.cursoId == cursoId && s.periodo == codigo)
            .toList()
          ..sort((a, b) => a.nombre.compareTo(b.nombre));
    return lista;
  }

  List<BloqueHorario> bloquesDeSeccion(String seccionId) {
    final lista = db.bloques.where((b) => b.seccionId == seccionId).toList()
      ..sort((a, b) {
        final porDia = a.diaSemana.compareTo(b.diaSemana);
        return porDia != 0 ? porDia : a.horaInicio.compareTo(b.horaInicio);
      });
    return lista;
  }

  List<Seccion> seccionesDeDocente(String docenteId, {String? periodo}) {
    final codigo = periodo ?? db.periodoActual;
    return db.secciones
        .where((s) => s.docenteId == docenteId && s.periodo == codigo)
        .toList();
  }

  List<Seccion> matriculasDeAlumno(String alumnoId, {String? periodo}) {
    final codigo = periodo ?? db.periodoActual;
    final ids = db.matriculas[alumnoId] ?? const <String>[];
    return db.secciones
        .where((s) => ids.contains(s.id) && s.periodo == codigo)
        .toList();
  }

  /// Periodos en los que el curso tuvo programación (historial).
  List<String> periodosDeCurso(String cursoId) {
    final codigos = {
      for (final s in db.secciones)
        if (s.cursoId == cursoId) s.periodo,
    }.toList()..sort((a, b) => compararPeriodos(b, a));
    return codigos;
  }

  String? _validarBloques(List<BloqueBorrador> lista) {
    for (var i = 0; i < lista.length; i++) {
      final b = lista[i];
      if (b.diaSemana < 1 || b.diaSemana > 7) return 'Día inválido.';
      if (minutosDeHora(b.horaFin) <= minutosDeHora(b.horaInicio)) {
        return 'En cada bloque la hora de fin debe ser mayor que la de inicio.';
      }
      for (var j = i + 1; j < lista.length; j++) {
        final o = lista[j];
        if (o.diaSemana == b.diaSemana &&
            _seCruzan(b.horaInicio, b.horaFin, o.horaInicio, o.horaFin)) {
          return 'Hay dos bloques que se cruzan el mismo día.';
        }
      }
    }
    return null;
  }

  bool _seCruzan(String i1, String f1, String i2, String f2) =>
      minutosDeHora(i1) < minutosDeHora(f2) &&
      minutosDeHora(i2) < minutosDeHora(f1);

  /// Crea o actualiza la programación de un curso en un semestre:
  /// sección, docente, horario (bloques) y alumnos matriculados.
  Future<String?> guardarSeccion({
    String? id,
    required String cursoId,
    required String periodo,
    required String nombre,
    required String docenteId,
    required List<BloqueBorrador> horario,
    required List<String> alumnoIds,
  }) async {
    if (!db.esGestor) {
      return 'Solo administración puede programar cursos.';
    }
    final nombreLimpio = nombre.trim().toUpperCase();
    if (nombreLimpio.isEmpty) return 'Indica el nombre de la sección (A, B…).';
    if (db.cursoPorId(cursoId) == null) return 'Curso no encontrado.';
    if (docenteId.isNotEmpty &&
        db.usuarioPorId(docenteId)?.rol != Rol.docente) {
      return 'Selecciona un docente válido.';
    }
    final sedeCurso = sedeDeCarrera(db.cursoPorId(cursoId)!.escuela);
    bool deOtraFilial(String usuarioId) {
      final u = db.usuarioPorId(usuarioId);
      if (u == null || sedeCurso.isEmpty) return false;
      final suya = sedeDePersona(u);
      return suya.isNotEmpty && suya != sedeCurso;
    }

    if (docenteId.isNotEmpty && deOtraFilial(docenteId)) {
      return 'El docente es de otra filial que el curso.';
    }
    if (alumnoIds.any(deOtraFilial)) {
      return 'Hay alumnos de otra filial. Solo puedes matricular alumnos de la filial del curso.';
    }
    if (horario.isEmpty) {
      return 'Agrega al menos un bloque de horario para el curso.';
    }
    final errorBloques = _validarBloques(horario);
    if (errorBloques != null) return errorBloques;
    final duplicada = db.secciones.any(
      (s) =>
          s.id != id &&
          s.cursoId == cursoId &&
          s.periodo == periodo &&
          s.nombre.toUpperCase() == nombreLimpio,
    );
    if (duplicada) {
      return 'La sección $nombreLimpio ya existe para este curso en $periodo.';
    }
    if (docenteId.isNotEmpty) {
      for (final otra in db.secciones.where(
        (s) => s.id != id && s.periodo == periodo && s.docenteId == docenteId,
      )) {
        for (final b in db.bloques.where((b) => b.seccionId == otra.id)) {
          for (final n in horario) {
            if (n.diaSemana == b.diaSemana &&
                _seCruzan(n.horaInicio, n.horaFin, b.horaInicio, b.horaFin)) {
              final docente =
                  db.usuarioPorId(docenteId)?.nombres ?? 'El docente';
              return '$docente ya dicta ${db.nombreCursoDe(b)} el '
                  '${_diaNombre(b.diaSemana)} de ${b.horaInicio} a ${b.horaFin}.';
            }
          }
        }
      }
    }

    final seccionId = id ?? db.nuevoId('s');
    final seccion = Seccion(
      id: seccionId,
      cursoId: cursoId,
      docenteId: docenteId,
      nombre: nombreLimpio,
      periodo: periodo,
    );
    final indice = db.secciones.indexWhere((s) => s.id == seccionId);
    if (indice < 0) {
      db.secciones.add(seccion);
    } else {
      db.secciones[indice] = seccion;
    }

    final conservados = {
      for (final b in horario)
        if (b.id != null) b.id!,
    };
    db.bloques.removeWhere(
      (b) => b.seccionId == seccionId && !conservados.contains(b.id),
    );
    for (final b in horario) {
      final existente = b.id == null
          ? -1
          : db.bloques.indexWhere((x) => x.id == b.id);
      final nuevo = BloqueHorario(
        id: existente >= 0 ? b.id! : db.nuevoId('blq'),
        seccionId: seccionId,
        diaSemana: b.diaSemana,
        horaInicio: b.horaInicio,
        horaFin: b.horaFin,
        aula: b.aula.trim().isEmpty ? 'Por asignar' : b.aula.trim(),
        pabellon: b.pabellon.trim(),
        piso: b.piso.trim(),
        aulaPorConfirmar: b.aula.trim().isEmpty,
      );
      if (existente >= 0) {
        db.bloques[existente] = nuevo;
      } else {
        db.bloques.add(nuevo);
      }
    }

    final seleccion = alumnoIds.toSet();
    for (final alumno in db.usuarios.where((u) => u.rol == Rol.alumno)) {
      final actuales = [...(db.matriculas[alumno.id] ?? const <String>[])];
      final tiene = actuales.contains(seccionId);
      if (seleccion.contains(alumno.id) && !tiene) {
        actuales.add(seccionId);
      } else if (!seleccion.contains(alumno.id) && tiene) {
        actuales.remove(seccionId);
      } else {
        continue;
      }
      db.matriculas[alumno.id] = actuales;
    }

    await db.guardar();
    return null;
  }

  Future<String?> eliminarSeccion(String seccionId) async {
    if (!db.esGestor) return 'Solo administración puede programar cursos.';
    final seccion = db.seccionPorId(seccionId);
    if (seccion == null) return 'La sección ya no existe.';
    final idsBloques = db.bloques
        .where((b) => b.seccionId == seccionId)
        .map((b) => b.id)
        .toSet();
    final conAsistencia = db.asistencias.any(
      (a) => idsBloques.contains(a.bloqueId),
    );
    if (conAsistencia) {
      return 'La sección ya tiene asistencias registradas; se conserva como historial.';
    }
    db.secciones.removeWhere((s) => s.id == seccionId);
    db.bloques.removeWhere((b) => b.seccionId == seccionId);
    db.matriculas = {
      for (final entrada in db.matriculas.entries)
        entrada.key: entrada.value.where((id) => id != seccionId).toList(),
    };
    await db.guardar();
    return null;
  }

  /// Asigna al docente las secciones indicadas del semestre vigente.
  /// Las secciones que tenía y no están en la lista quedan sin docente.
  Future<String?> asignarCursosDocente(
    String docenteId,
    List<String> seccionIds,
  ) async {
    if (!db.esGestor) return 'Solo administración puede asignar docentes.';
    final docente = db.usuarioPorId(docenteId);
    if (docente != null &&
        seccionIds
            .map(db.seccionPorId)
            .any((s) => s != null && _otraFilial(docente, s))) {
      return 'El docente solo puede dictar cursos de su filial.';
    }
    final seleccion = seccionIds.toSet();
    db.secciones = [
      for (final s in db.secciones)
        if (s.periodo != db.periodoActual)
          s
        else if (seleccion.contains(s.id))
          s.copyWith(docenteId: docenteId)
        else if (s.docenteId == docenteId)
          s.copyWith(docenteId: '')
        else
          s,
    ];
    await db.guardar();
    return null;
  }

  /// Matricula al alumno en las secciones indicadas del semestre vigente,
  /// conservando sus matrículas de semestres anteriores.
  Future<String?> matricularAlumno(
    String alumnoId,
    List<String> seccionIds,
  ) async {
    if (!db.esGestor) return 'Solo administración puede matricular alumnos.';
    final alumno = db.usuarioPorId(alumnoId);
    if (alumno != null &&
        seccionIds
            .map(db.seccionPorId)
            .any((s) => s != null && _otraFilial(alumno, s))) {
      return 'El alumno solo puede llevar cursos de su filial.';
    }
    final delPeriodo = seccionesDelPeriodo.map((s) => s.id).toSet();
    final anteriores = (db.matriculas[alumnoId] ?? const <String>[]).where(
      (id) => !delPeriodo.contains(id),
    );
    db.matriculas[alumnoId] = [
      ...anteriores,
      ...seccionIds.where(delPeriodo.contains),
    ];
    await db.guardar();
    return null;
  }

  Future<String?> guardarSede({
    String? id,
    required String nombre,
    required String direccion,
    bool activa = true,
  }) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede gestionar sedes.';
    }
    final nombreLimpio = nombre.trim();
    final direccionLimpia = direccion.trim();
    if (nombreLimpio.isEmpty || direccionLimpia.isEmpty) {
      return 'Completa todos los campos obligatorios.';
    }
    final duplicado = db.sedes.any(
      (s) => s.id != id && s.nombre.toLowerCase() == nombreLimpio.toLowerCase(),
    );
    if (duplicado) return 'Ya existe una sede con ese nombre.';
    if (id == null) {
      db.sedes.add(
        Sede(
          id: db.nuevoId('sede'),
          nombre: nombreLimpio,
          direccion: direccionLimpia,
          activa: activa,
        ),
      );
    } else {
      final indice = db.sedes.indexWhere((s) => s.id == id);
      if (indice < 0) return 'Sede no encontrada.';
      db.sedes[indice] = db.sedes[indice].copyWith(
        nombre: nombreLimpio,
        direccion: direccionLimpia,
        activa: activa,
      );
    }
    await db.guardar();
    return null;
  }

  Future<String?> eliminarSede(String id) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede gestionar sedes.';
    }
    final sede = primero(db.sedes, (s) => s.id == id);
    if (sede == null) return 'Sede no encontrada.';
    final vinculadas = db.escuelas.where((e) => e.sedeId == id).length;
    if (vinculadas > 0) {
      return 'No puedes eliminar la sede: tiene $vinculadas escuela(s) asociada(s).';
    }
    db.sedes.removeWhere((s) => s.id == id);
    await db.guardar();
    return null;
  }

  Future<String?> guardarEscuela({
    String? id,
    required String nombre,
    required String sedeId,
    bool activa = true,
  }) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede gestionar escuelas.';
    }
    final nombreLimpio = nombre.trim();
    if (nombreLimpio.isEmpty) return 'Ingresa el nombre de la escuela.';
    if (!db.sedes.any((s) => s.id == sedeId)) {
      return 'Selecciona una sede válida.';
    }
    final duplicado = db.escuelas.any(
      (e) => e.id != id && e.nombre.toLowerCase() == nombreLimpio.toLowerCase(),
    );
    if (duplicado) return 'Ya existe una escuela con ese nombre.';
    if (id == null) {
      db.escuelas.add(
        Escuela(
          id: db.nuevoId('esc'),
          nombre: nombreLimpio,
          sedeId: sedeId,
          activa: activa,
        ),
      );
    } else {
      final indice = db.escuelas.indexWhere((e) => e.id == id);
      if (indice < 0) return 'Escuela no encontrada.';
      final anterior = db.escuelas[indice];
      db.escuelas[indice] = anterior.copyWith(
        nombre: nombreLimpio,
        sedeId: sedeId,
        activa: activa,
      );
      if (anterior.nombre != nombreLimpio) {
        db.usuarios = [
          for (final usuario in db.usuarios)
            usuario.escuela == anterior.nombre
                ? usuario.copyWith(escuela: nombreLimpio)
                : usuario,
        ];
        db.cursos = [
          for (final curso in db.cursos)
            curso.escuela == anterior.nombre
                ? curso.copyWith(escuela: nombreLimpio)
                : curso,
        ];
        if (db.usuarioActual != null) {
          db.usuarioActual = db.usuarioPorId(db.usuarioActual!.id);
        }
      }
    }
    await db.guardar();
    return null;
  }

  Future<String?> eliminarEscuela(String id) async {
    if (db.usuarioActual?.rol != Rol.admin) {
      return 'Solo el administrador del sistema puede gestionar escuelas.';
    }
    final escuela = primero(db.escuelas, (e) => e.id == id);
    if (escuela == null) return 'Escuela no encontrada.';
    final usuariosVinculados = db.usuarios
        .where((u) => u.escuela == escuela.nombre)
        .length;
    final cursosVinculados = db.cursos
        .where((c) => c.escuela == escuela.nombre)
        .length;
    if (usuariosVinculados > 0 || cursosVinculados > 0) {
      return 'No puedes eliminar la escuela: tiene $usuariosVinculados usuario(s) '
          'y $cursosVinculados curso(s) asociados.';
    }
    db.escuelas.removeWhere((e) => e.id == id);
    await db.guardar();
    return null;
  }

  Future<({String? error, String? id})> guardarCurso({
    String? id,
    required String nombre,
    required String escuela,
    required String ciclo,
  }) async {
    if (!db.esGestor) {
      return (error: 'Solo administración puede gestionar cursos.', id: null);
    }
    final nombreLimpio = nombre.trim();
    final escuelaLimpia = escuela.trim();
    final cicloLimpio = ciclo.trim();
    if (nombreLimpio.isEmpty || escuelaLimpia.isEmpty || cicloLimpio.isEmpty) {
      return (error: 'Completa nombre, carrera y ciclo del curso.', id: null);
    }
    if (!db.escuelas.any((e) => e.nombre == escuelaLimpia)) {
      return (error: 'Selecciona una carrera válida.', id: null);
    }
    final duplicado = db.cursos.any(
      (c) =>
          c.id != id &&
          c.nombre.toLowerCase() == nombreLimpio.toLowerCase() &&
          c.escuela == escuelaLimpia,
    );
    if (duplicado) {
      return (
        error: 'Ya existe ese curso en la carrera seleccionada.',
        id: null,
      );
    }
    final cursoId = id ?? db.nuevoId('c');
    if (id == null) {
      db.cursos.add(
        Curso(
          id: cursoId,
          nombre: nombreLimpio,
          escuela: escuelaLimpia,
          ciclo: cicloLimpio,
        ),
      );
    } else {
      final indice = db.cursos.indexWhere((c) => c.id == id);
      if (indice < 0) return (error: 'Curso no encontrado.', id: null);
      db.cursos[indice] = db.cursos[indice].copyWith(
        nombre: nombreLimpio,
        escuela: escuelaLimpia,
        ciclo: cicloLimpio,
      );
    }
    await db.guardar();
    return (error: null, id: cursoId);
  }

  Future<String?> eliminarCurso(String id) async {
    if (!db.esGestor) {
      return 'Solo administración puede gestionar cursos.';
    }
    final curso = primero(db.cursos, (c) => c.id == id);
    if (curso == null) return 'Curso no encontrado.';
    final seccionesVinculadas = db.secciones
        .where((s) => s.cursoId == id)
        .length;
    if (seccionesVinculadas > 0) {
      return 'No puedes eliminar el curso: tiene $seccionesVinculadas '
          'programación(es) en semestres. Elimina primero su programación.';
    }
    db.cursos.removeWhere((c) => c.id == id);
    await db.guardar();
    return null;
  }

  /// Filial de la carrera indicada por su nombre ('' si no se conoce).
  String sedeDeCarrera(String carrera) =>
      primero(db.escuelas, (e) => e.nombre == carrera.trim())?.sedeId ?? '';

  /// Filial del curso de la sección, heredada de su carrera.
  String sedeDeSeccion(Seccion seccion) =>
      sedeDeCarrera(db.cursoPorId(seccion.cursoId)?.escuela ?? '');

  /// Filial efectiva de una persona: la suya o, si no tiene, la de su carrera.
  String sedeDePersona(Usuario u) =>
      u.sedeId.isNotEmpty ? u.sedeId : sedeDeCarrera(u.escuela);

  /// ¿La sección es de otra filial que la persona? (sin datos, no se bloquea).
  bool _otraFilial(Usuario persona, Seccion seccion) {
    final suya = sedeDePersona(persona);
    final delCurso = sedeDeSeccion(seccion);
    return suya.isNotEmpty && delCurso.isNotEmpty && suya != delCurso;
  }

  /// Secciones del semestre vigente que corresponden al usuario.
  List<Seccion> seccionesDe(Usuario usuario) {
    final delPeriodo = seccionesDelPeriodo;
    if (usuario.rol == Rol.alumno) {
      final ids = db.matriculas[usuario.id] ?? const <String>[];
      return delPeriodo.where((s) => ids.contains(s.id)).toList();
    }
    if (usuario.rol == Rol.docente) {
      return delPeriodo.where((s) => s.docenteId == usuario.id).toList();
    }
    return delPeriodo;
  }

  List<BloqueHorario> bloquesDe(Usuario usuario) {
    if (usuario.rol == Rol.seguridad ||
        usuario.rol == Rol.administrativo ||
        usuario.rol == Rol.director) {
      return bloquesDelPeriodo;
    }
    final ids = seccionesDe(usuario).map((s) => s.id).toSet();
    final lista = db.bloques.where((b) => ids.contains(b.seccionId)).toList();
    lista.sort((a, b) {
      final porDia = a.diaSemana.compareTo(b.diaSemana);
      if (porDia != 0) return porDia;
      return a.horaInicio.compareTo(b.horaInicio);
    });
    return lista;
  }

  List<BloqueProgramado> bloquesProgramadosDelDia(
    Usuario usuario,
    DateTime dia,
  ) {
    final resultado = <BloqueProgramado>[];
    if (!periodoVigente.contiene(dia)) return resultado;
    for (final bloque in bloquesDe(usuario)) {
      if (bloque.diaSemana != dia.weekday) continue;
      resultado.add(
        BloqueProgramado(
          bloque,
          fechaConHora(dia, bloque.horaInicio),
          fechaConHora(dia, bloque.horaFin),
        ),
      );
    }
    resultado.sort((a, b) => a.inicio.compareTo(b.inicio));
    return resultado;
  }

  BloqueProgramado? bloqueEnCurso(Usuario usuario, DateTime ahora) {
    for (final programado in bloquesProgramadosDelDia(usuario, ahora)) {
      if (!ahora.isBefore(programado.inicio) &&
          !ahora.isAfter(programado.fin)) {
        return programado;
      }
    }
    return null;
  }

  BloqueProgramado? proximoBloque(Usuario usuario, DateTime ahora) {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    for (var i = 0; i < 8; i++) {
      final dia = hoy.add(Duration(days: i));
      final lista = bloquesProgramadosDelDia(
        usuario,
        dia,
      ).where((p) => p.fin.isAfter(ahora)).toList();
      if (lista.isNotEmpty) return lista.first;
    }
    return null;
  }

  List<Usuario> alumnosDeSeccion(String seccionId) {
    final lista = db.usuarios
        .where(
          (u) =>
              u.rol == Rol.alumno &&
              (db.matriculas[u.id] ?? const <String>[]).contains(seccionId),
        )
        .toList();
    lista.sort((a, b) => a.nombres.compareTo(b.nombres));
    return lista;
  }

  String _diaNombre(int dia) => const [
    '',
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ][dia];

  int get bloquesPorConfirmar =>
      db.bloques.where((b) => b.aulaPorConfirmar).length;

  Future<ResultadoOperacion> actualizarBloque(BloqueHorario bloque) async {
    if (!db.esGestor) {
      return const ResultadoOperacion(
        false,
        'Solo administración puede modificar horarios.',
      );
    }
    final indice = db.bloques.indexWhere((b) => b.id == bloque.id);
    if (indice < 0) {
      return const ResultadoOperacion(false, 'El bloque ya no existe.');
    }
    db.bloques[indice] = bloque;
    await db.guardar();
    return const ResultadoOperacion(true, 'Bloque horario actualizado.');
  }

  /// Mensaje si el nuevo bloque se cruza con otro de la misma sección o con
  /// otra clase del mismo docente en el semestre; null si no hay cruce.
  String? _cruceDeBloque(
    Seccion seccion,
    int diaSemana,
    String horaInicio,
    String horaFin,
  ) {
    for (final b in db.bloques.where((b) => b.seccionId == seccion.id)) {
      if (b.diaSemana == diaSemana &&
          _seCruzan(horaInicio, horaFin, b.horaInicio, b.horaFin)) {
        return 'La sección ya tiene clase el ${_diaNombre(diaSemana)} '
            'de ${b.horaInicio} a ${b.horaFin}.';
      }
    }
    if (seccion.docenteId.isEmpty) return null;
    for (final otra in db.secciones.where(
      (s) =>
          s.id != seccion.id &&
          s.periodo == seccion.periodo &&
          s.docenteId == seccion.docenteId,
    )) {
      for (final b in db.bloques.where((b) => b.seccionId == otra.id)) {
        if (b.diaSemana == diaSemana &&
            _seCruzan(horaInicio, horaFin, b.horaInicio, b.horaFin)) {
          final docente =
              db.usuarioPorId(seccion.docenteId)?.nombres ?? 'El docente';
          return '$docente ya dicta ${db.nombreCursoDe(b)} el '
              '${_diaNombre(diaSemana)} de ${b.horaInicio} a ${b.horaFin}.';
        }
      }
    }
    return null;
  }

  Future<ResultadoOperacion> agregarBloque({
    required String seccionId,
    required int diaSemana,
    required String horaInicio,
    required String horaFin,
    required String aula,
    required String pabellon,
    required String piso,
    required bool aulaPorConfirmar,
  }) async {
    if (!db.esGestor) {
      return const ResultadoOperacion(
        false,
        'Solo administración puede modificar horarios.',
      );
    }
    if (diaSemana < 1 || diaSemana > 7) {
      return const ResultadoOperacion(false, 'Día inválido.');
    }
    if (minutosDeHora(horaFin) <= minutosDeHora(horaInicio)) {
      return const ResultadoOperacion(
        false,
        'La hora de fin debe ser mayor que la hora de inicio.',
      );
    }
    final seccion = db.seccionPorId(seccionId);
    if (seccion == null) {
      return const ResultadoOperacion(
        false,
        'La sección seleccionada no existe.',
      );
    }
    final cruce = _cruceDeBloque(seccion, diaSemana, horaInicio, horaFin);
    if (cruce != null) return ResultadoOperacion(false, cruce);
    db.bloques.add(
      BloqueHorario(
        id: db.nuevoId('blq'),
        seccionId: seccionId,
        diaSemana: diaSemana,
        horaInicio: horaInicio,
        horaFin: horaFin,
        aula: aula.trim(),
        pabellon: pabellon.trim(),
        piso: piso.trim(),
        aulaPorConfirmar: aulaPorConfirmar,
      ),
    );
    await db.guardar();
    return const ResultadoOperacion(true, 'Bloque horario agregado.');
  }

  Future<ResultadoOperacion> eliminarBloque(String bloqueId) async {
    if (!db.esGestor) {
      return const ResultadoOperacion(
        false,
        'Solo administración puede modificar horarios.',
      );
    }
    final indice = db.bloques.indexWhere((b) => b.id == bloqueId);
    if (indice < 0) {
      return const ResultadoOperacion(false, 'El bloque ya no existe.');
    }
    // Las estadísticas se calculan desde los bloques: si se borrara uno con
    // asistencias, esas asistencias desaparecerían de los reportes.
    final conAsistencia =
        db.asistencias.any((a) => a.bloqueId == bloqueId) ||
        db.justificaciones.any((j) => j.bloqueId == bloqueId);
    if (conAsistencia) {
      return const ResultadoOperacion(
        false,
        'El bloque ya tiene asistencias o justificaciones registradas; '
        'se conserva como historial. Puedes cambiar su aula.',
      );
    }
    db.bloques.removeAt(indice);
    await db.guardar();
    return const ResultadoOperacion(true, 'Bloque horario eliminado.');
  }
}
