import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:asisteu/controllers/controladores.dart';
import 'package:asisteu/models/models.dart';
import 'package:asisteu/services/almacenamiento_service.dart';

Future<Controladores> _admin() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final ctrl = Controladores.crear(prefs, demo: true);
  await ctrl.db.cargar();
  expect(ctrl.auth.login('admin', 'admin'), isTrue);
  return ctrl;
}

/// Curso con una sección de lunes 10:00–11:30 y un alumno matriculado.
Future<({Usuario alumno, Seccion seccion, DateTime lunes})> _programar(
  Controladores ctrl,
) async {
  final alta = await ctrl.personas.guardarPersona(
    dni: '72222222',
    nombres: 'Alumno Protecciones',
    correo: '',
    codigo: 'A-PROT',
    rol: Rol.alumno,
    escuela: 'Ingeniería Ambiental',
  );
  final curso = await ctrl.academico.guardarCurso(
    nombre: 'Química Prueba',
    escuela: 'Ingeniería Ambiental',
    ciclo: 'I',
  );
  final error = await ctrl.academico.guardarSeccion(
    cursoId: curso.id!,
    periodo: ctrl.academico.periodoActual,
    nombre: 'Z',
    docenteId: '',
    horario: [
      BloqueBorrador(diaSemana: 1, horaInicio: '10:00', horaFin: '11:30'),
    ],
    alumnoIds: [alta.id!],
  );
  expect(error, isNull);
  final seccion = ctrl.academico.secciones.firstWhere(
    (s) => s.cursoId == curso.id && s.nombre == 'Z',
  );
  var lunes = ctrl.academico.periodoVigente.inicio.add(const Duration(days: 7));
  while (lunes.weekday != DateTime.monday) {
    lunes = lunes.add(const Duration(days: 1));
  }
  return (
    alumno: ctrl.personas.usuarioPorId(alta.id!)!,
    seccion: seccion,
    lunes: lunes,
  );
}

void main() {
  setUpAll(() async => initializeDateFormatting('es'));

  test('Datos dañados se respaldan antes de reiniciar', () async {
    SharedPreferences.setMockInitialValues({'asisteu_db': '{dañado'});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();

    final respaldos = ctrl.db.almacen.clavesRespaldo();
    expect(respaldos, hasLength(1));
    expect(respaldos.single, startsWith(Almacenamiento.prefijoRespaldo));
    expect(ctrl.db.almacen.leerRespaldo(respaldos.single), '{dañado');
    expect(ctrl.db.ultimoRespaldo, isNotNull);
  });

  test('Datos de una versión más nueva se respaldan', () async {
    const nuevo = '{"version": 999, "usuarios": []}';
    SharedPreferences.setMockInitialValues({'asisteu_db': nuevo});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();
    final respaldo = ctrl.db.almacen.clavesRespaldo().first;
    expect(ctrl.db.almacen.leerRespaldo(respaldo), nuevo);
  });

  test('Un bloque nuevo no puede cruzarse con otro de la sección', () async {
    final ctrl = await _admin();
    final p = await _programar(ctrl);
    Future<ResultadoOperacion> agregar(String inicio, String fin) =>
        ctrl.academico.agregarBloque(
          seccionId: p.seccion.id,
          diaSemana: 1,
          horaInicio: inicio,
          horaFin: fin,
          aula: '101',
          pabellon: '',
          piso: '',
          aulaPorConfirmar: false,
        );

    expect((await agregar('11:00', '12:00')).exito, isFalse);
    expect((await agregar('11:30', '13:00')).exito, isTrue);
  });

  test('Un bloque con asistencias no se elimina', () async {
    final ctrl = await _admin();
    final p = await _programar(ctrl);
    final bloque = ctrl.academico.bloquesDeSeccion(p.seccion.id).single;
    final momento = DateTime(p.lunes.year, p.lunes.month, p.lunes.day, 10, 5);
    final sesion = ctrl.asistencia.sesionParaMarcar(p.alumno, momento)!;
    final marca = await ctrl.asistencia.marcarAsistencia(
      p.alumno,
      sesion,
      MetodoMarcado.facial,
      momento: momento,
    );
    expect(marca.exito, isTrue, reason: marca.mensaje);

    final r = await ctrl.academico.eliminarBloque(bloque.id);
    expect(r.exito, isFalse);
    expect(ctrl.academico.bloquePorId(bloque.id), isNotNull);
  });

  test('Restablecer para exponer borra actividad y conserva cursos', () async {
    final ctrl = await _admin();
    final p = await _programar(ctrl);
    final momento = DateTime(p.lunes.year, p.lunes.month, p.lunes.day, 10, 5);
    await ctrl.asistencia.marcarAsistencia(
      p.alumno,
      ctrl.asistencia.sesionParaMarcar(p.alumno, momento)!,
      MetodoMarcado.facial,
      momento: momento,
    );
    final personas = ctrl.personas.usuarios.length;
    final cursos = ctrl.academico.cursos.length;
    final secciones = ctrl.academico.secciones.length;
    final bloques = ctrl.academico.bloques.length;

    expect(await ctrl.asistencia.restablecerParaExponer(), isNull);
    expect(ctrl.asistencia.asistencias, isEmpty);
    expect(ctrl.justificacion.justificaciones, isEmpty);
    expect(ctrl.campus.ingresos, isEmpty);
    expect(ctrl.campus.visitantes, isEmpty);
    expect(ctrl.notificacion.notificaciones, isEmpty);
    expect(ctrl.personas.usuarios.length, personas);
    expect(ctrl.academico.cursos.length, cursos);
    expect(ctrl.academico.secciones.length, secciones);
    expect(ctrl.academico.bloques.length, bloques);
    expect(ctrl.academico.matriculasDeAlumno(p.alumno.id), isNotEmpty);
    expect(ctrl.db.ultimoRespaldo, contains('antes de restablecer'));

    // El alumno puede volver a marcar en la misma clase.
    final otra = await ctrl.asistencia.marcarAsistencia(
      p.alumno,
      ctrl.asistencia.sesionParaMarcar(p.alumno, momento)!,
      MetodoMarcado.facial,
      momento: momento,
    );
    expect(otra.exito, isTrue, reason: otra.mensaje);
  });

  test('Solo administración modifica horarios y justificaciones', () async {
    final ctrl = await _admin();
    final p = await _programar(ctrl);
    final bloque = ctrl.academico.bloquesDeSeccion(p.seccion.id).single;
    ctrl.auth.logout();

    expect((await ctrl.academico.eliminarBloque(bloque.id)).exito, isFalse);
    expect((await ctrl.academico.actualizarBloque(bloque)).exito, isFalse);
    expect(
      (await ctrl.justificacion.resolverJustificacion(
        'x',
        p.alumno,
        aprobar: true,
      )).exito,
      isFalse,
    );
    expect(ctrl.academico.bloquePorId(bloque.id), isNotNull);
  });

  test(
    'Datos guardados con la contraseña antigua pasan a admin / admin',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final previo = Controladores.crear(prefs);
      await previo.db.cargar();
      // Simula datos de la versión anterior, con Admin / Admin123.
      final datos =
          jsonDecode(previo.db.almacen.leerDatos()!) as Map<String, dynamic>;
      datos['version'] = 11;
      for (final u in datos['usuarios'] as List) {
        if (u['rol'] == 'admin') {
          u['codigo'] = 'Admin';
          u['password'] = 'Admin123';
        }
      }
      await prefs.setString('asisteu_db', jsonEncode(datos));

      final ctrl = Controladores.crear(prefs);
      await ctrl.db.cargar();
      expect(ctrl.auth.login('Admin', 'Admin123'), isFalse);
      expect(ctrl.auth.login('admin', 'admin'), isTrue);
    },
  );

  test('El visitante se registra solo y registra su salida', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();

    // Documento mal escrito.
    final malo = await ctrl.campus.registrarVisitante(
      dni: '123',
      nombres: 'Rosa',
      apellidos: 'Quispe Huamán',
      motivo: 'Trámite',
    );
    expect(malo.exito, isFalse);

    final bien = await ctrl.campus.registrarVisitante(
      dni: '45678912',
      nombres: 'Rosa',
      apellidos: 'Quispe Huamán',
      motivo: 'Trámite',
    );
    expect(bien.exito, isTrue);
    final visitante = ctrl.campus.visitantes.single;
    expect(visitante.autoregistrado, isTrue);
    expect(visitante.nombreCompleto, 'Rosa Quispe Huamán');
    expect(visitante.dentro, isTrue);

    // No puede volver a ingresar sin haber salido.
    final repetido = await ctrl.campus.registrarVisitante(
      dni: '45678912',
      nombres: 'Rosa',
      apellidos: 'Quispe Huamán',
      motivo: 'Reunión',
    );
    expect(repetido.exito, isFalse);

    // Pasaporte: letras y números.
    final extranjero = await ctrl.campus.registrarVisitante(
      tipoDocumento: 'Pasaporte',
      dni: 'ab12345',
      nombres: 'John',
      apellidos: 'Smith',
      motivo: 'Evento',
    );
    expect(extranjero.exito, isTrue);
    expect(ctrl.campus.visitantes.last.dni, 'AB12345');

    final salida = await ctrl.campus.registrarSalidaPorDocumento('45678912');
    expect(salida.exito, isTrue);
    expect(ctrl.campus.visitantes.first.dentro, isFalse);
    final otraVez = await ctrl.campus.registrarSalidaPorDocumento('45678912');
    expect(otraVez.exito, isFalse);

    // Los datos se conservan al volver a abrir la app.
    final reabierto = Controladores.crear(prefs);
    await reabierto.db.cargar();
    expect(reabierto.campus.visitantes.first.apellidos, 'Quispe Huamán');
    expect(reabierto.campus.visitantes.last.tipoDocumento, 'Pasaporte');
  });

  test('El rostro del visitante se guarda en un grupo aparte', () {
    final clave = CampusController.claveRostro(' ab12345 ');
    expect(clave, 'VISITAAB12345');
    expect(CampusController.documentoDeClave(clave), 'AB12345');
    // Las claves de alumnos y personal no son de visitantes.
    expect(CampusController.documentoDeClave('45678912'), isNull);
    expect(CampusController.documentoDeClave('VISITA'), isNull);
    expect(CampusController.documentoDeClave(null), isNull);
  });

  test('Los datos anteriores reciben Ingeniería Civil y Ambiental', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final previo = Controladores.crear(prefs);
    await previo.db.cargar();
    // Simula datos de la versión 12 con una sola carrera, sin tildes.
    final datos =
        jsonDecode(previo.db.almacen.leerDatos()!) as Map<String, dynamic>;
    datos['version'] = 12;
    final sistemas = <String, dynamic>{
      'id': 'esc-propia',
      'nombre': 'Ingenieria de Sistemas e Informatica',
      'sedeId': 'sede-propia',
      'activa': true,
    };
    datos['escuelas'] = [sistemas];
    await prefs.setString('asisteu_db', jsonEncode(datos));

    final ctrl = Controladores.crear(prefs);
    await ctrl.db.cargar();
    final nombres = ctrl.academico.escuelas.map((e) => e.nombre).toList();
    expect(nombres, hasLength(3));
    expect(nombres, contains('Ingeniería Civil'));
    expect(nombres, contains('Ingeniería Ambiental'));
    // Quedan en la misma filial que Sistemas.
    expect(ctrl.academico.escuelas.map((e) => e.sedeId).toSet(), {
      sistemas['sedeId'],
    });
  });

  test('Los datos de la versión anterior pasan a SQLite', () async {
    // Datos como los guardaba la versión anterior, en SharedPreferences.
    SharedPreferences.setMockInitialValues({});
    final antes = await SharedPreferences.getInstance();
    final origen = Controladores.crear(antes, demo: true);
    await origen.db.cargar();
    final json = origen.db.almacen.leerDatos()!;
    SharedPreferences.setMockInitialValues({'asisteu_db': json});
    final prefs = await SharedPreferences.getInstance();

    final sqlite = sqlite3.openInMemory();
    addTearDown(sqlite.close);
    final ctrl = Controladores.crear(prefs, sqlite: sqlite);
    await ctrl.db.cargar();
    expect(prefs.getString('asisteu_db'), isNull);
    expect(ctrl.db.almacen.clavesRespaldo(), hasLength(1));
    final alumnos = sqlite
        .select(
          "SELECT COUNT(*) n FROM usuarios "
          "WHERE json_extract(datos, '\$.rol') = 'alumno'",
        )
        .first['n'];
    expect(alumnos, origen.personas.alumnos.length);

    // Al volver a abrir, todo sale de SQLite.
    final reabierto = Controladores.crear(prefs, sqlite: sqlite);
    await reabierto.db.cargar();
    expect(
      reabierto.personas.usuarios.map((u) => u.id),
      origen.personas.usuarios.map((u) => u.id),
    );
    expect(reabierto.academico.cursos.length, origen.academico.cursos.length);
  });

  test('Al guardar solo se escribe lo que cambió', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final sqlite = sqlite3.openInMemory();
    addTearDown(sqlite.close);
    final ctrl = Controladores.crear(prefs, demo: true, sqlite: sqlite);
    await ctrl.db.cargar();
    int cambios() =>
        sqlite.select('SELECT total_changes() n').first['n'] as int;

    final antes = cambios();
    await ctrl.db.guardar();
    expect(cambios() - antes, 0, reason: 'nada cambió');

    final r = await ctrl.campus.registrarVisitante(
      dni: '41239876',
      nombres: 'Rosa',
      apellidos: 'Quispe Huamán',
      motivo: 'Trámite',
    );
    expect(r.exito, isTrue);
    expect(cambios() - antes, 1, reason: 'solo la fila del visitante');
  });

  test('La base SQLite en archivo conserva los datos', () async {
    final carpeta = Directory.systemTemp.createTempSync('asisteu_prueba_');
    addTearDown(() => carpeta.deleteSync(recursive: true));
    final ruta = '${carpeta.path}${Platform.pathSeparator}asisteu.db';
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final primera = Almacenamiento.abrirArchivo(ruta);
    final ctrl = Controladores.crear(prefs, demo: true, sqlite: primera);
    await ctrl.db.cargar();
    await ctrl.campus.registrarVisitante(
      dni: '41239876',
      nombres: 'Rosa',
      apellidos: 'Quispe Huamán',
      motivo: 'Trámite',
    );
    primera.close();

    final segunda = Almacenamiento.abrirArchivo(ruta);
    addTearDown(segunda.close);
    final reabierto = Controladores.crear(prefs, demo: true, sqlite: segunda);
    await reabierto.db.cargar();
    expect(
      reabierto.campus.visitantes.last.nombreCompleto,
      'Rosa Quispe Huamán',
    );
    expect(reabierto.personas.usuarios.length, ctrl.personas.usuarios.length);
  });
}
