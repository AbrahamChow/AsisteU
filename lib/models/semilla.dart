import 'models.dart';

class DatosDemo {
  final DateTime periodoInicio;
  final String codigoPeriodo;
  final List<Sede> sedes;
  final List<Escuela> escuelas;
  final List<Usuario> usuarios;
  final List<Curso> cursos;
  final List<Seccion> secciones;
  final List<BloqueHorario> bloques;
  final Map<String, List<String>> matriculas;
  final List<Asistencia> asistencias;
  final List<Justificacion> justificaciones;
  final List<IngresoCampus> ingresos;
  final List<Visitante> visitantes;
  final List<Notificacion> notificaciones;

  const DatosDemo({
    required this.periodoInicio,
    this.codigoPeriodo = _periodo,
    required this.sedes,
    required this.escuelas,
    required this.usuarios,
    required this.cursos,
    required this.secciones,
    required this.bloques,
    required this.matriculas,
    required this.asistencias,
    required this.justificaciones,
    required this.ingresos,
    required this.visitantes,
    required this.notificaciones,
  });
}

const _escuela = 'Ingeniería de Sistemas e Informática';
const _escuelaAmbiental = 'Ingeniería Ambiental';
const _sedeCentral = 'sede-central';
const _sedeNorte = 'sede-norte';
const _periodo = '2026-II';

int _hash(String texto) {
  var h = 0;
  for (final c in texto.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h;
}

int _minutos(String hora) {
  final partes = hora.split(':');
  return int.parse(partes[0]) * 60 + int.parse(partes[1]);
}

int _clave(DateTime fecha) =>
    fecha.year * 10000 + fecha.month * 100 + fecha.day;

DateTime _fechaHora(DateTime fecha, String hora) {
  final minutos = _minutos(hora);
  return DateTime(
    fecha.year,
    fecha.month,
    fecha.day,
    minutos ~/ 60,
    minutos % 60,
  );
}

/// Identificadores fijos de los registros de demostración, para poder
/// retirarlos de instalaciones que los tengan guardados.
const idsUsuariosDemo = {
  'u-a1',
  'u-a2',
  'u-a3',
  'u-a4',
  'u-a5',
  'u-d1',
  'u-d2',
  'u-d3',
  'u-k1',
  'u-dir1',
  'u-s1',
};
const idsSedesDemo = {_sedeCentral, _sedeNorte};
const idsEscuelasDemo = {'esc-sistemas', 'esc-civil', 'esc-ambiental'};
const idsCursosDemo = {'c1', 'c2', 'c3', 'c4', 'c5'};
const idsSeccionesDemo = {'s1', 's2', 's3', 's4', 's5'};

/// Datos de arranque de una instalación real: solo la cuenta del
/// administrador y el semestre en curso. Todo lo demás lo registra la
/// institución (filiales, carreras, cursos, personal y alumnos).
DatosDemo construirDatosIniciales() {
  final hoy = DateTime.now();
  final segundo = hoy.month >= 8;
  final anio = hoy.month >= 3 ? hoy.year : hoy.year - 1;
  final esII = segundo || hoy.month < 3;
  final inicio = esII ? DateTime(anio, 8, 18) : DateTime(anio, 3, 23);
  return DatosDemo(
    periodoInicio: inicio,
    codigoPeriodo: '$anio-${esII ? 'II' : 'I'}',
    sedes: const [],
    escuelas: const [],
    usuarios: const [
      Usuario(
        id: 'u-admin',
        dni: '00000000',
        nombres: 'Administrador del sistema',
        correo: 'admin@utea.edu.pe',
        codigo: 'admin',
        rol: Rol.admin,
        password: 'admin',
        escuela: '',
      ),
    ],
    cursos: const [],
    secciones: const [],
    bloques: const [],
    matriculas: const {},
    asistencias: const [],
    justificaciones: const [],
    ingresos: const [],
    visitantes: const [],
    notificaciones: const [],
  );
}

/// Datos de demostración (usados por las pruebas automáticas).
DatosDemo construirDatosDemo() {
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final lunesSemana = hoy.subtract(Duration(days: hoy.weekday - 1));
  final periodoInicio = lunesSemana.subtract(const Duration(days: 56));

  const sedes = <Sede>[
    Sede(
      id: _sedeCentral,
      nombre: 'Sede Central',
      direccion: 'Av. Los Ángeles 1234, Ate',
    ),
    Sede(
      id: _sedeNorte,
      nombre: 'Sede Norte',
      direccion: 'Av. Universitaria 5678, Comas',
    ),
  ];

  const escuelas = <Escuela>[
    Escuela(id: 'esc-sistemas', nombre: _escuela, sedeId: _sedeCentral),
    Escuela(id: 'esc-civil', nombre: 'Ingeniería Civil', sedeId: _sedeCentral),
    Escuela(id: 'esc-ambiental', nombre: _escuelaAmbiental, sedeId: _sedeNorte),
  ];

  final usuarios = <Usuario>[
    Usuario(
      id: 'u-admin',
      dni: '00000000',
      nombres: 'Administrador del sistema',
      correo: 'admin@utea.edu.pe',
      codigo: 'admin',
      rol: Rol.admin,
      password: 'admin',
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-a1',
      dni: '70123451',
      nombres: 'Lucía Quispe Huamán',
      correo: 'lucia.quispe@utea.edu.pe',
      codigo: '20231001',
      rol: Rol.alumno,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-a2',
      dni: '70123452',
      nombres: 'Carlos Mamani Ttito',
      correo: 'carlos.mamani@utea.edu.pe',
      codigo: '20231002',
      rol: Rol.alumno,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-a3',
      dni: '70123453',
      nombres: 'Ana Condori Rojas',
      correo: 'ana.condori@utea.edu.pe',
      codigo: '20231003',
      rol: Rol.alumno,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-a4',
      dni: '70123454',
      nombres: 'José Huamán Puma',
      correo: 'jose.huaman@utea.edu.pe',
      codigo: '20231004',
      rol: Rol.alumno,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-a5',
      dni: '70123455',
      nombres: 'Rosa Ttito Ccahuana',
      correo: 'rosa.ttito@utea.edu.pe',
      codigo: '20231005',
      rol: Rol.alumno,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-d1',
      dni: '40123456',
      nombres: 'Ing. Juan Tapia Ore',
      correo: 'juan.tapia@utea.edu.pe',
      codigo: 'DOC-001',
      rol: Rol.docente,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-d2',
      dni: '40234567',
      nombres: 'Dra. Mirelia Esquivel',
      correo: 'mirelia.esquivel@utea.edu.pe',
      codigo: 'DOC-002',
      rol: Rol.docente,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-d3',
      dni: '40345678',
      nombres: 'Mg. Diego Lazo Ñaccha',
      correo: 'diego.lazo@utea.edu.pe',
      codigo: 'DOC-003',
      rol: Rol.docente,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-k1',
      dni: '40456789',
      nombres: 'Miranda Esquivel Mirelia',
      correo: 'secretaria.academica@utea.edu.pe',
      codigo: 'ADM-001',
      rol: Rol.administrativo,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-dir1',
      dni: '40567890',
      nombres: 'Dr. Adrián Huarancca',
      correo: 'direccion.sistemas@utea.edu.pe',
      codigo: 'DIR-001',
      rol: Rol.director,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
    Usuario(
      id: 'u-s1',
      dni: '40678901',
      nombres: 'Abraham Loayza Mendoza',
      correo: 'seguridad.puerta1@utea.edu.pe',
      codigo: 'SEG-001',
      rol: Rol.seguridad,
      password: '123456',
      acceso: false,
      escuela: _escuela,
    ),
  ];

  final cursos = <Curso>[
    const Curso(
      id: 'c1',
      nombre: 'Ingeniería de Software I',
      escuela: _escuela,
      ciclo: 'V',
    ),
    const Curso(
      id: 'c2',
      nombre: 'Base de Datos II',
      escuela: _escuela,
      ciclo: 'V',
    ),
    const Curso(
      id: 'c3',
      nombre: 'Redes de Computadoras',
      escuela: _escuela,
      ciclo: 'VI',
    ),
    const Curso(
      id: 'c4',
      nombre: 'Inteligencia Artificial',
      escuela: _escuela,
      ciclo: 'VII',
    ),
    const Curso(
      id: 'c5',
      nombre: 'Algoritmos y Estructuras de Datos',
      escuela: _escuela,
      ciclo: 'III',
    ),
  ];

  final secciones = <Seccion>[
    const Seccion(
      id: 's1',
      cursoId: 'c1',
      docenteId: 'u-d1',
      nombre: 'A',
      periodo: _periodo,
    ),
    const Seccion(
      id: 's2',
      cursoId: 'c2',
      docenteId: 'u-d1',
      nombre: 'A',
      periodo: _periodo,
    ),
    const Seccion(
      id: 's3',
      cursoId: 'c3',
      docenteId: 'u-d2',
      nombre: 'A',
      periodo: _periodo,
    ),
    const Seccion(
      id: 's4',
      cursoId: 'c4',
      docenteId: 'u-d2',
      nombre: 'A',
      periodo: _periodo,
    ),
    const Seccion(
      id: 's5',
      cursoId: 'c5',
      docenteId: 'u-d3',
      nombre: 'A',
      periodo: _periodo,
    ),
  ];

  final bloques = <BloqueHorario>[
    const BloqueHorario(
      id: 'b1',
      seccionId: 's1',
      diaSemana: 1,
      horaInicio: '07:00',
      horaFin: '08:30',
      aula: 'A-201',
      pabellon: 'A',
      piso: '2',
    ),
    const BloqueHorario(
      id: 'b2',
      seccionId: 's1',
      diaSemana: 3,
      horaInicio: '07:00',
      horaFin: '08:30',
      aula: 'A-201',
      pabellon: 'A',
      piso: '2',
    ),
    const BloqueHorario(
      id: 'b3',
      seccionId: 's2',
      diaSemana: 2,
      horaInicio: '10:30',
      horaFin: '12:00',
      aula: 'B-102',
      pabellon: 'B',
      piso: '1',
    ),
    const BloqueHorario(
      id: 'b4',
      seccionId: 's2',
      diaSemana: 4,
      horaInicio: '10:30',
      horaFin: '12:00',
      aula: 'B-102',
      pabellon: 'B',
      piso: '1',
    ),
    const BloqueHorario(
      id: 'b5',
      seccionId: 's3',
      diaSemana: 1,
      horaInicio: '15:45',
      horaFin: '17:15',
      aula: 'C-301',
      pabellon: 'C',
      piso: '3',
    ),
    const BloqueHorario(
      id: 'b6',
      seccionId: 's3',
      diaSemana: 5,
      horaInicio: '15:45',
      horaFin: '17:15',
      aula: 'C-301',
      pabellon: 'C',
      piso: '3',
    ),
    const BloqueHorario(
      id: 'b7',
      seccionId: 's4',
      diaSemana: 2,
      horaInicio: '08:45',
      horaFin: '10:15',
      aula: 'B-204',
      pabellon: 'B',
      piso: '2',
    ),
    const BloqueHorario(
      id: 'b8',
      seccionId: 's4',
      diaSemana: 4,
      horaInicio: '08:45',
      horaFin: '10:15',
      aula: 'B-204',
      pabellon: 'B',
      piso: '2',
    ),
    const BloqueHorario(
      id: 'b9',
      seccionId: 's5',
      diaSemana: 3,
      horaInicio: '10:30',
      horaFin: '12:00',
      aula: 'A-105',
      pabellon: 'A',
      piso: '1',
    ),
    const BloqueHorario(
      id: 'b10',
      seccionId: 's5',
      diaSemana: 5,
      horaInicio: '10:30',
      horaFin: '12:00',
      aula: 'A-105',
      pabellon: 'A',
      piso: '1',
      aulaPorConfirmar: true,
    ),
  ];

  final alumnosIds = ['u-a1', 'u-a2', 'u-a3', 'u-a4', 'u-a5'];
  final matriculas = <String, List<String>>{
    for (final id in alumnosIds) id: secciones.map((s) => s.id).toList(),
  };

  Usuario usuario(String id) => usuarios.firstWhere((u) => u.id == id);
  Seccion seccion(String id) => secciones.firstWhere((s) => s.id == id);

  final asistencias = <Asistencia>[];
  var secuencia = 0;

  for (final bloque in bloques) {
    final secc = seccion(bloque.seccionId);
    final participantes = <Usuario>[
      ...usuarios.where(
        (u) =>
            u.rol == Rol.alumno &&
            (matriculas[u.id] ?? const []).contains(secc.id),
      ),
      usuario(secc.docenteId),
    ];
    for (
      var fecha = periodoInicio;
      !fecha.isAfter(hoy);
      fecha = fecha.add(const Duration(days: 1))
    ) {
      if (fecha.weekday != bloque.diaSemana) continue;
      final fin = _fechaHora(fecha, bloque.horaFin);
      if (fin.isAfter(ahora)) continue;
      final inicio = _fechaHora(fecha, bloque.horaInicio);
      for (final persona in participantes) {
        final semilla = '${persona.id}-${bloque.id}-${_clave(fecha)}';
        final umbral = persona.rol == Rol.docente ? 96 : 88;
        if (_hash(semilla) % 100 < umbral) {
          secuencia++;
          final marca = inicio.add(
            Duration(minutes: 2 + _hash('$semilla-m') % 9),
          );
          asistencias.add(
            Asistencia(
              id: 'asis-$secuencia',
              usuarioId: persona.id,
              bloqueId: bloque.id,
              fecha: DateTime(fecha.year, fecha.month, fecha.day),
              horaRegistro: marca,
              metodo: _hash('$semilla-h') % 2 == 0
                  ? MetodoMarcado.biometria
                  : MetodoMarcado.qr,
            ),
          );
        }
      }
    }
  }

  final ausenciasAlumno = <({BloqueHorario bloque, DateTime fecha})>[];
  for (final bloque in bloques) {
    for (
      var fecha = periodoInicio;
      !fecha.isAfter(hoy);
      fecha = fecha.add(const Duration(days: 1))
    ) {
      if (fecha.weekday != bloque.diaSemana) continue;
      final fin = _fechaHora(fecha, bloque.horaFin);
      if (fin.isAfter(ahora)) continue;
      final asistio = asistencias.any(
        (a) =>
            a.usuarioId == 'u-a1' &&
            a.bloqueId == bloque.id &&
            _clave(a.fecha) == _clave(fecha),
      );
      if (!asistio) {
        ausenciasAlumno.add((
          bloque: bloque,
          fecha: DateTime(fecha.year, fecha.month, fecha.day),
        ));
      }
    }
  }
  ausenciasAlumno.sort((a, b) => b.fecha.compareTo(a.fecha));

  final justificaciones = <Justificacion>[];
  final decisiones =
      <({String motivo, EstadoJustificacion estado, String detalle})>[
        (
          motivo: 'Cita médica en el Hospital Regional del Cusco. Adjunto constancia de atención.',
          estado: EstadoJustificacion.pendiente,
          detalle: '',
        ),
        (
          motivo: 'Trámite familiar impostergable con documentación sustentatoria presentada.',
          estado: EstadoJustificacion.aprobada,
          detalle: 'Documento validado por Secretaría Académica.',
        ),
        (
          motivo:
              'Participación en evento académico sin documento de sustento.',
          estado: EstadoJustificacion.rechazada,
          detalle: 'No se presentó evidencia dentro del plazo establecido.',
        ),
      ];
  var indexJust = 0;
  for (
    var i = 0;
    i < ausenciasAlumno.length && indexJust < decisiones.length;
    i++
  ) {
    final ausencia = ausenciasAlumno[i];
    if (i > 0 &&
        _clave(ausencia.fecha) == _clave(ausenciasAlumno[i - 1].fecha)) {
      continue;
    }
    final decision = decisiones[indexJust];
    final estado = decision.estado;
    justificaciones.add(
      Justificacion(
        id: 'jus-${indexJust + 1}',
        usuarioId: 'u-a1',
        bloqueId: ausencia.bloque.id,
        fecha: ausencia.fecha,
        motivo: decision.motivo,
        estado: estado,
        fechaSolicitud: ausencia.fecha.add(const Duration(days: 1, hours: 18)),
        motivoDecision: decision.detalle.isEmpty ? null : decision.detalle,
        resueltoPor: estado == EstadoJustificacion.pendiente ? null : 'u-k1',
      ),
    );
    indexJust++;
  }

  final ingresos = <IngresoCampus>[
    IngresoCampus(
      id: 'ing-1',
      usuarioId: 'u-a1',
      fechaHora: ahora.subtract(const Duration(minutes: 95)),
      metodo: MetodoMarcado.qr,
    ),
    IngresoCampus(
      id: 'ing-2',
      usuarioId: 'u-a2',
      fechaHora: ahora.subtract(const Duration(minutes: 70)),
      metodo: MetodoMarcado.biometria,
    ),
    IngresoCampus(
      id: 'ing-3',
      usuarioId: 'u-d1',
      fechaHora: ahora.subtract(const Duration(minutes: 110)),
      metodo: MetodoMarcado.biometria,
    ),
  ];

  final visitantes = <Visitante>[
    Visitante(
      id: 'vis-1',
      dni: '45678912',
      nombres: 'Rosa Fernández Salas',
      motivo: 'Trámite de constancia de estudios',
      areaDestino: 'Secretaría Académica',
      fotoCapturada: true,
      fechaHoraEntrada: ahora.subtract(const Duration(minutes: 35)),
      registradoPor: 'u-s1',
    ),
    Visitante(
      id: 'vis-2',
      dni: '41234567',
      nombres: 'Luis Paredes Ccama',
      motivo: 'Reunión con la Dirección de Escuela',
      areaDestino: 'Dirección de Escuela',
      fotoCapturada: true,
      fechaHoraEntrada: ahora.subtract(const Duration(hours: 2)),
      fechaHoraSalida: ahora.subtract(const Duration(hours: 1, minutes: 20)),
      registradoPor: 'u-s1',
    ),
  ];

  final notificaciones = <Notificacion>[
    Notificacion(
      id: 'not-1',
      usuarioId: 'u-a1',
      titulo: 'Bienvenido a AsisteU',
      mensaje: 'Ya puedes marcar tu asistencia con biometría o código QR y consultar tu horario y aula.',
      fechaHora: ahora.subtract(const Duration(hours: 5)),
      tipo: TipoNotificacion.sistema,
      leida: true,
    ),
    Notificacion(
      id: 'not-2',
      usuarioId: 'u-a1',
      titulo: 'Revisa tu acumulado de inasistencias',
      mensaje: 'Recuerda que superar el 30 % de inasistencias te impide rendir las evaluaciones parciales (Art. 86).',
      fechaHora: ahora.subtract(const Duration(hours: 3)),
      tipo: TipoNotificacion.alerta,
    ),
    Notificacion(
      id: 'not-3',
      usuarioId: 'u-k1',
      titulo: 'Justificaciones pendientes',
      mensaje: 'Existen solicitudes de justificación esperando revisión en Secretaría Académica.',
      fechaHora: ahora.subtract(const Duration(hours: 2)),
      tipo: TipoNotificacion.sistema,
    ),
    Notificacion(
      id: 'not-4',
      usuarioId: 'u-s1',
      titulo: 'Puesto de control operativo',
      mensaje: 'El registro de ingreso al campus y de visitantes está disponible en modo local.',
      fechaHora: ahora.subtract(const Duration(hours: 4)),
      tipo: TipoNotificacion.sistema,
      leida: true,
    ),
  ];

  return DatosDemo(
    periodoInicio: periodoInicio,
    sedes: sedes,
    escuelas: escuelas,
    usuarios: usuarios,
    cursos: cursos,
    secciones: secciones,
    bloques: bloques,
    matriculas: matriculas,
    asistencias: asistencias,
    justificaciones: justificaciones,
    ingresos: ingresos,
    visitantes: visitantes,
    notificaciones: notificaciones,
  );
}
