import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asisteu/controllers/controladores.dart';
import 'package:asisteu/models/models.dart';
import 'package:asisteu/main.dart';
import 'package:asisteu/views/rostro_dialog.dart';

Future<Controladores> _admin() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final ctrl = Controladores.crear(prefs, demo: true);
  await ctrl.db.cargar();
  expect(ctrl.auth.login('admin', 'admin'), isTrue);
  return ctrl;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    RostrosEnrolados.autoIniciar = false;
  });

  test('La asistencia se acepta desde 20 minutos antes del inicio', () async {
    final ctrl = await _admin();
    final alta = await ctrl.personas.guardarPersona(
      dni: '71111111',
      nombres: 'Alumno Ventana Prueba',
      correo: '',
      codigo: 'A-VENT',
      rol: Rol.alumno,
      escuela: 'Ingeniería Ambiental',
    );
    expect(alta.error, isNull);
    final curso = await ctrl.academico.guardarCurso(
      nombre: 'Ecología General',
      escuela: 'Ingeniería Ambiental',
      ciclo: 'I',
    );
    expect(curso.error, isNull);

    final dia = ctrl.academico.periodoVigente.inicio.add(
      const Duration(days: 14),
    );
    final error = await ctrl.academico.guardarSeccion(
      cursoId: curso.id!,
      periodo: ctrl.academico.periodoActual,
      nombre: 'A',
      docenteId: '',
      horario: [
        BloqueBorrador(
          diaSemana: dia.weekday,
          horaInicio: '10:00',
          horaFin: '11:30',
        ),
      ],
      alumnoIds: [alta.id!],
    );
    expect(error, isNull);

    final alumno = ctrl.personas.usuarioPorId(alta.id!)!;
    DateTime a(int h, int m) => DateTime(dia.year, dia.month, dia.day, h, m);
    expect(ctrl.asistencia.sesionParaMarcar(alumno, a(9, 39)), isNull);
    expect(ctrl.asistencia.sesionParaMarcar(alumno, a(9, 40)), isNotNull);
    expect(ctrl.asistencia.sesionParaMarcar(alumno, a(11, 30)), isNotNull);
    expect(ctrl.asistencia.sesionParaMarcar(alumno, a(11, 31)), isNull);

    final sesion = ctrl.asistencia.sesionParaMarcar(alumno, a(9, 45))!;
    final r = await ctrl.asistencia.marcarAsistencia(
      alumno,
      sesion,
      MetodoMarcado.facial,
      momento: a(9, 45),
    );
    expect(r.exito, isTrue, reason: r.mensaje);

    // Una sola vez por clase: el segundo intento se rechaza y no se duplica.
    final otra = await ctrl.asistencia.marcarAsistencia(
      alumno,
      sesion,
      MetodoMarcado.facial,
      momento: a(10, 5),
    );
    expect(otra.exito, isFalse);
    bool esDelAlumno(Asistencia x) =>
        x.usuarioId == alumno.id && x.bloqueId == sesion.bloque.id;
    expect(ctrl.asistencia.asistencias.where(esDelAlumno).length, 1);

    // El curso registrado aparece en el panel y su clase muestra quién marcó.
    expect(
      ctrl.asistencia.asistenciaPorCurso().map((c) => c.curso?.nombre),
      contains('Ecología General'),
    );
    final registros = ctrl.asistencia.asistenciaDeSesion(
      SesionDictada(sesion.bloque, DateTime(dia.year, dia.month, dia.day)),
    );
    expect(
      registros.where((r) => r.estado == EstadoAsistencia.asistio).length,
      1,
    );

    // Se puede eliminar la asistencia y volver a marcar.
    final marca = ctrl.asistencia.asistencias.firstWhere(esDelAlumno);
    expect(await ctrl.asistencia.eliminarAsistencia(marca.id), isNull);
    expect(ctrl.asistencia.asistencias.where(esDelAlumno), isEmpty);
    final denuevo = await ctrl.asistencia.marcarAsistencia(
      alumno,
      sesion,
      MetodoMarcado.facial,
      momento: a(10, 10),
    );
    expect(denuevo.exito, isTrue, reason: denuevo.mensaje);
  });

  test(
    'Un semestre nuevo deja los cursos en blanco y conserva el historial',
    () async {
      final ctrl = await _admin();
      final anterior = ctrl.academico.periodoActual;
      expect(ctrl.academico.seccionesDeCurso('c1'), isNotEmpty);

      final error = await ctrl.academico.guardarPeriodo(
        codigo: '2027-I',
        inicio: DateTime(2027, 3, 22),
        fin: DateTime(2027, 7, 16),
        activar: true,
      );
      expect(error, isNull);
      expect(ctrl.academico.periodoActual, '2027-I');
      expect(ctrl.academico.seccionesDelPeriodo, isEmpty);
      expect(ctrl.academico.seccionesDeCurso('c1'), isEmpty);
      expect(
        ctrl.academico.seccionesDeCurso('c1', periodo: anterior),
        isNotEmpty,
      );
      expect(
        ctrl.academico.cursos.length,
        5,
        reason: 'el catálogo de cursos se mantiene',
      );
      final alumno = ctrl.auth.buscarUsuario('70123451')!;
      expect(ctrl.academico.seccionesDe(alumno), isEmpty);
      expect(ctrl.academico.periodosDeCurso('c1'), [anterior]);

      await ctrl.academico.cambiarPeriodo(anterior);
      expect(ctrl.academico.seccionesDe(alumno), isNotEmpty);
    },
  );

  test('Alumnos, docentes y cursos pertenecen a una sola filial', () async {
    final ctrl = await _admin();
    final horario = [
      const BloqueBorrador(diaSemana: 1, horaInicio: '08:00', horaFin: '09:30'),
      const BloqueBorrador(
        diaSemana: 3,
        horaInicio: '14:00',
        horaFin: '15:30',
        aula: 'B-102',
      ),
    ];

    // La carrera define la filial: no se acepta una carrera de otra filial.
    final mezclado = await ctrl.personas.guardarPersona(
      dni: '72222222',
      nombres: 'Alumno Mezclado',
      correo: '',
      codigo: 'A-MEZ',
      rol: Rol.alumno,
      escuela: 'Ingeniería Ambiental',
      sedeId: 'sede-central',
    );
    expect(mezclado.error, contains('otra filial'));

    final norte = await ctrl.personas.guardarPersona(
      dni: '73333333',
      nombres: 'Alumno Norte',
      correo: '',
      codigo: 'A-NOR',
      rol: Rol.alumno,
      escuela: 'Ingeniería Ambiental',
      sedeId: 'sede-norte',
    );
    expect(norte.error, isNull);

    // Curso de Sede Central (su carrera es de Sede Central).
    final curso = await ctrl.academico.guardarCurso(
      nombre: 'Curso Central',
      escuela: 'Ingeniería de Sistemas e Informática',
      ciclo: 'I',
    );
    expect(curso.error, isNull);
    final errorAlumno = await ctrl.academico.guardarSeccion(
      cursoId: curso.id!,
      periodo: ctrl.academico.periodoActual,
      nombre: 'A',
      docenteId: '',
      horario: horario,
      alumnoIds: [norte.id!],
    );
    expect(errorAlumno, contains('otra filial'));

    // Sin el alumno de otra filial, el curso se guarda con días y aulas distintas.
    expect(
      await ctrl.academico.guardarSeccion(
        cursoId: curso.id!,
        periodo: ctrl.academico.periodoActual,
        nombre: 'A',
        docenteId: '',
        horario: horario,
        alumnoIds: const [],
      ),
      isNull,
    );
    final seccion = ctrl.academico.seccionesDelPeriodo.firstWhere(
      (s) => s.cursoId == curso.id,
    );
    final bloques = ctrl.academico.bloquesDeSeccion(seccion.id);
    expect(bloques.map((b) => b.diaSemana), containsAll([1, 3]));

    // Tampoco se le puede matricular desde su ficha.
    expect(
      await ctrl.academico.matricularAlumno(norte.id!, [seccion.id]),
      contains('su filial'),
    );
  });

  test('El docente no puede tener dos cursos a la misma hora', () async {
    final ctrl = await _admin();
    final error = await ctrl.academico.guardarSeccion(
      cursoId: 'c3',
      periodo: ctrl.academico.periodoActual,
      nombre: 'B',
      docenteId: 'u-d1',
      horario: const [
        BloqueBorrador(diaSemana: 1, horaInicio: '07:30', horaFin: '09:00'),
      ],
      alumnoIds: const [],
    );
    expect(error, contains('ya dicta'));
  });

  test('El reporte por sesión separa asistentes y faltantes', () async {
    final ctrl = await _admin();
    final sesiones = ctrl.asistencia.sesionesDeSeccion('s1');
    expect(sesiones, isNotEmpty);
    for (final sesion in sesiones.take(4)) {
      final registros = ctrl.asistencia.asistenciaDeSesion(sesion);
      expect(registros.length, ctrl.academico.alumnosDeSeccion('s1').length);
      for (final r in registros) {
        final marco = ctrl.asistencia.yaMarco(
          r.alumno.id,
          sesion.bloque.id,
          sesion.fecha,
        );
        expect(r.estado == EstadoAsistencia.asistio, marco);
      }
    }
  });

  test('Datos de una versión anterior migran a semestres', () async {
    final ctrl = await _admin();
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(ctrl.db.almacen.leerDatos()!) as Map<String, dynamic>;
    data
      ..remove('periodos')
      ..['version'] = 9;
    await prefs.setString('asisteu_db', jsonEncode(data));

    final recargado = Controladores.crear(prefs, demo: true);
    await recargado.db.cargar();
    expect(
      recargado.academico.periodos.map((p) => p.codigo),
      contains(ctrl.academico.periodoActual),
    );
    expect(
      recargado.academico.seccionesDelPeriodo.length,
      ctrl.academico.seccionesDelPeriodo.length,
    );
  });

  test(
    'Una instalación nueva arranca vacía, solo con el administrador',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final ctrl = Controladores.crear(prefs);
      await ctrl.db.cargar();
      expect(ctrl.personas.usuarios.map((u) => u.codigo), ['admin']);
      expect(ctrl.academico.sedes, isEmpty);
      expect(ctrl.academico.escuelas, isEmpty);
      expect(ctrl.academico.cursos, isEmpty);
      expect(ctrl.asistencia.asistencias, isEmpty);
      expect(ctrl.academico.periodos.map((p) => p.codigo), [
        ctrl.academico.periodoActual,
      ]);
      expect(ctrl.auth.login('admin', 'admin'), isTrue);
      expect(
        await ctrl.academico.guardarSede(
          nombre: 'Sede Central',
          direccion: 'Av. 1',
        ),
        isNull,
      );
    },
  );

  test(
    'Los datos de demostración guardados se retiran y se conserva lo propio',
    () async {
      final demo = await _admin();
      final propio = await demo.personas.guardarPersona(
        dni: '72222222',
        nombres: 'Alumno Real',
        correo: '',
        codigo: 'R-001',
        rol: Rol.alumno,
        escuela: 'Ingeniería Ambiental',
      );
      final prefs = await SharedPreferences.getInstance();
      final data =
          jsonDecode(demo.db.almacen.leerDatos()!) as Map<String, dynamic>;
      data['version'] = 10;
      await prefs.setString('asisteu_db', jsonEncode(data));

      final real = Controladores.crear(prefs);
      await real.db.cargar();
      expect(
        real.personas.usuarios.map((u) => u.id),
        unorderedEquals(['u-admin', propio.id]),
      );
      expect(real.academico.cursos, isEmpty);
      expect(real.academico.secciones, isEmpty);
      expect(real.asistencia.asistencias, isEmpty);
      expect(real.campus.visitantes, isEmpty);
      // Ambiental se conserva porque la usa un registro propio; Civil la
      // agrega la migración de carreras de ingeniería.
      expect(
        real.academico.escuelas.map((e) => e.nombre),
        unorderedEquals(['Ingeniería Ambiental', 'Ingeniería Civil']),
      );
      expect(real.academico.sedes.length, 1);
    },
  );

  testWidgets('El administrador abre Gestión académica y ve sus pestañas', (
    tester,
  ) async {
    final ctrl = await _admin();
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProveedorControladores(
        controladores: ctrl,
        child: const AsisteUApp(modoKiosco: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Gestión académica').first);
    await tester.pumpAndSettle();

    for (final t in ['Personal', 'Alumnos', 'Filiales', 'Carreras', 'Cursos']) {
      expect(find.text(t), findsWidgets);
    }
    expect(
      find.textContaining('Semestre ${ctrl.academico.periodoActual}'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cursos'));
    await tester.pumpAndSettle();
    expect(find.text('Ingeniería de Software I'), findsOneWidget);

    await tester.tap(find.text('Ingeniería de Software I'));
    await tester.pumpAndSettle();
    expect(find.text('Horario'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);

    await tester.tap(find.text('Asistencia'));
    await tester.pumpAndSettle();
    expect(find.textContaining('asistieron'), findsOneWidget);
    expect(find.text('Estado'), findsOneWidget);
  });

  testWidgets('En un sistema vacío se guía con los primeros pasos', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();
    ctrl.auth.login('admin', 'admin');
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProveedorControladores(
        controladores: ctrl,
        child: const AsisteUApp(modoKiosco: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gestión académica').first);
    await tester.pumpAndSettle();

    expect(find.text('Para empezar'), findsOneWidget);
    expect(find.text('Administrador del sistema'), findsWidgets);

    await tester.tap(find.text('Crea una filial'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no hay filiales'), findsOneWidget);
  });
}
