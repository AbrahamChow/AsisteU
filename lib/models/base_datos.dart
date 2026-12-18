// Modelo (MVC): estado de la aplicación y su persistencia.
//
// BaseDatos guarda en memoria todas las entidades, las lee y escribe con el
// servicio de almacenamiento (SQLite) y avisa a las vistas (ChangeNotifier) cuando
// cambian. No contiene reglas de negocio: esas están en los controladores.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../services/almacenamiento_service.dart';
import 'models.dart';
import 'semilla.dart';

/// Primer elemento de [items] que cumple [test], o null.
T? primero<T>(Iterable<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

class BaseDatos extends ChangeNotifier {
  /// Con [demo] = true se cargan datos de demostración (solo para pruebas);
  /// por defecto el sistema arranca vacío, con la cuenta del administrador.
  BaseDatos(this._almacen, {this.demo = false});

  final Almacenamiento _almacen;
  final bool demo;

  /// Dónde se guardan los datos (SQLite).
  Almacenamiento get almacen => _almacen;

  static const _version = 13;

  late DateTime periodoInicio;
  List<Sede> sedes = [];
  List<Escuela> escuelas = [];
  List<Usuario> usuarios = [];
  List<Curso> cursos = [];
  List<Seccion> secciones = [];
  List<BloqueHorario> bloques = [];
  Map<String, List<String>> matriculas = {};
  List<Asistencia> asistencias = [];
  List<Justificacion> justificaciones = [];
  List<IngresoCampus> ingresos = [];
  List<Visitante> visitantes = [];
  List<Notificacion> notificaciones = [];
  List<Periodo> periodos = [];
  Usuario? usuarioActual;
  String periodoActual = '2026-II';
  int _secuencia = 0;

  /// Motivo y clave de la última copia de seguridad hecha, si hubo.
  String? ultimoRespaldo;

  /// ¿El usuario actual es de administración (admin o administrativo)?
  bool get esGestor =>
      usuarioActual?.rol == Rol.admin ||
      usuarioActual?.rol == Rol.administrativo;

  /// Avisa a las vistas de un cambio que no se guarda (p. ej. la sesión).
  void notificar() => notifyListeners();

  void iniciarSesion(Usuario usuario) {
    usuarioActual = usuario;
    _almacen.guardarSesion(usuario.id);
    notifyListeners();
  }

  void cerrarSesion() {
    usuarioActual = null;
    _almacen.borrarSesion();
    notifyListeners();
  }

  /// Guarda una copia intacta de [crudo] y recuerda su clave.
  Future<void> _respaldar(String crudo, String motivo) async {
    final clave = await _almacen.respaldar(crudo);
    ultimoRespaldo = '$clave ($motivo)';
    debugPrint('AsisteU: copia de seguridad ($motivo) guardada en $clave.');
  }

  /// Copia de seguridad de los datos guardados tal como están ahora.
  Future<void> respaldarDatosActuales(String motivo) async {
    final actual = _almacen.leerDatos();
    if (actual != null) await _respaldar(actual, motivo);
  }

  Future<void> cargar() async {
    final crudo = _almacen.leerDatos();
    if (crudo != null) {
      try {
        final data = jsonDecode(crudo) as Map<String, dynamic>;
        final version = data['version'];
        if (version == _version) {
          _desdeJson(data);
          // Datos de la versión anterior de la app: pasan a SQLite.
          if (_almacen.pendienteDeMigrar) await guardar();
        } else if (version is int && version >= 7 && version < _version) {
          _desdeJson(data);
          if (version < 8) _migrarCredencialesV8();
          if (version < 9) _migrarCatalogosV9();
          if (version < 10) _migrarPeriodosV10();
          if (version < 11 && !demo) _quitarDatosDemoV11();
          if (version < 12) _credencialesAdminV12();
          if (version < 13) _carrerasIngenieriaV13();
          await guardar();
        } else {
          // Versión desconocida (p. ej. datos de una versión más nueva):
          // se respaldan antes de empezar de cero para no perderlos.
          await _respaldar(crudo, 'version $version no compatible');
          _sembrar();
          await guardar();
        }
      } catch (error) {
        // Datos dañados o ilegibles: se guarda una copia intacta antes de
        // reiniciar, así la información se puede recuperar.
        await _respaldar(crudo, '$error');
        _sembrar();
        await guardar();
      }
    } else {
      _sembrar();
      await guardar();
    }
    final idSesion = _almacen.leerSesion();
    if (idSesion != null) {
      final usuario = usuarioPorId(idSesion);
      if (usuario != null && usuario.acceso) {
        usuarioActual = usuario;
      } else {
        await _almacen.borrarSesion();
      }
    }
  }

  /// Se agregan Ingeniería Civil e Ingeniería Ambiental (si faltan) en la
  /// misma filial que Sistemas, para organizar los horarios por carrera.
  void _carrerasIngenieriaV13() {
    String simple(String texto) => texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .trim();
    final existentes = escuelas.map((e) => simple(e.nombre)).toSet();
    final sistemas = primero(
      escuelas,
      (e) => simple(e.nombre).contains('sistemas'),
    );
    final sedeId =
        sistemas?.sedeId ??
        (escuelas.isNotEmpty
            ? escuelas.first.sedeId
            : (sedes.isNotEmpty ? sedes.first.id : ''));
    for (final nombre in const ['Ingeniería Civil', 'Ingeniería Ambiental']) {
      if (existentes.contains(simple(nombre))) continue;
      escuelas = [
        ...escuelas,
        Escuela(id: nuevoId('esc'), nombre: nombre, sedeId: sedeId),
      ];
    }
  }

  /// El administrador pasa a entrar con usuario "admin" y contraseña "admin".
  void _credencialesAdminV12() {
    usuarios = [
      for (final u in usuarios)
        u.rol == Rol.admin && u.codigo.toLowerCase() == 'admin'
            ? u.copyWith(codigo: 'admin', password: 'admin')
            : u,
    ];
  }

  void _migrarCredencialesV8() {
    final existentes = usuarios;
    var administrador = primero(
      existentes,
      (u) => u.rol == Rol.admin && u.codigo.toLowerCase() == 'admin',
    );
    if (administrador == null) {
      administrador = Usuario(
        id: nuevoId('u'),
        dni: '00000000',
        nombres: 'Administrador del sistema',
        correo: 'admin@utea.edu.pe',
        codigo: 'admin',
        rol: Rol.admin,
        password: 'admin',
        escuela: existentes.isEmpty
            ? 'Ingeniería de Sistemas e Informática'
            : existentes.first.escuela,
      );
      usuarios = [administrador, ...existentes];
    }
    final idAdmin = administrador.id;
    usuarios = [
      for (final usuario in usuarios)
        usuario.id == idAdmin
            ? usuario.copyWith(acceso: true)
            : usuario.copyWith(acceso: false),
    ];
  }

  void _migrarCatalogosV9() {
    final nombres = <String>{
      for (final usuario in usuarios)
        if (usuario.escuela.trim().isNotEmpty) usuario.escuela.trim(),
      for (final curso in cursos)
        if (curso.escuela.trim().isNotEmpty) curso.escuela.trim(),
    };
    if (sedes.isEmpty) {
      sedes = [
        Sede(
          id: nuevoId('sede'),
          nombre: 'Sede Central',
          direccion: 'Sede principal',
        ),
      ];
    }
    if (escuelas.isEmpty) {
      if (nombres.isEmpty) nombres.add('Ingeniería de Sistemas e Informática');
      final sedeId = sedes.first.id;
      escuelas = [
        for (final nombre in nombres)
          Escuela(id: nuevoId('esc'), nombre: nombre, sedeId: sedeId),
      ];
    }
    if (periodoActual.isEmpty) {
      periodoActual = secciones.isEmpty ? '2026-II' : secciones.first.periodo;
    }
  }

  void _migrarPeriodosV10() {
    final codigos = <String>{
      periodoActual,
      for (final seccion in secciones) seccion.periodo,
    }..removeWhere((c) => c.trim().isEmpty);
    periodos = [
      for (final codigo in codigos)
        codigo == periodoActual
            ? Periodo(
                codigo: codigo,
                inicio: periodoInicio,
                fin: periodoInicio.add(const Duration(days: 7 * 17 - 1)),
              )
            : periodoEstimado(codigo),
    ];
  }

  /// Retira los registros de demostración (identificados por sus IDs fijos)
  /// conservando todo lo que la institución haya registrado.
  void _quitarDatosDemoV11() {
    final usuariosDemo = idsUsuariosDemo;
    final seccionesDemo = idsSeccionesDemo;
    final bloquesDemo = {
      for (final b in bloques)
        if (seccionesDemo.contains(b.seccionId)) b.id,
    };
    final idDemo = RegExp(r'^(asis|jus|ing|vis|not)-\d+$');

    usuarios.removeWhere((u) => usuariosDemo.contains(u.id));
    secciones.removeWhere((s) => seccionesDemo.contains(s.id));
    bloques.removeWhere((b) => bloquesDemo.contains(b.id));
    matriculas = {
      for (final e in matriculas.entries)
        if (!usuariosDemo.contains(e.key))
          e.key: e.value.where((id) => !seccionesDemo.contains(id)).toList(),
    };
    asistencias.removeWhere(
      (a) =>
          idDemo.hasMatch(a.id) ||
          usuariosDemo.contains(a.usuarioId) ||
          bloquesDemo.contains(a.bloqueId),
    );
    justificaciones.removeWhere(
      (j) =>
          idDemo.hasMatch(j.id) ||
          usuariosDemo.contains(j.usuarioId) ||
          bloquesDemo.contains(j.bloqueId),
    );
    ingresos.removeWhere(
      (i) => idDemo.hasMatch(i.id) || usuariosDemo.contains(i.usuarioId),
    );
    visitantes.removeWhere(
      (v) => idDemo.hasMatch(v.id) || usuariosDemo.contains(v.registradoPor),
    );
    notificaciones.removeWhere(
      (n) => idDemo.hasMatch(n.id) || usuariosDemo.contains(n.usuarioId),
    );

    // Cursos, carreras y filiales de demostración: solo si nada propio los usa.
    cursos.removeWhere(
      (c) =>
          idsCursosDemo.contains(c.id) &&
          !secciones.any((s) => s.cursoId == c.id),
    );
    escuelas.removeWhere(
      (e) =>
          idsEscuelasDemo.contains(e.id) &&
          !cursos.any((c) => c.escuela == e.nombre) &&
          !usuarios.any((u) => u.rol != Rol.admin && u.escuela == e.nombre),
    );
    sedes.removeWhere(
      (s) =>
          idsSedesDemo.contains(s.id) &&
          !escuelas.any((e) => e.sedeId == s.id) &&
          !usuarios.any((u) => u.sedeId == s.id),
    );
    periodos.removeWhere(
      (p) =>
          p.codigo != periodoActual &&
          !secciones.any((s) => s.periodo == p.codigo),
    );
  }

  /// Fechas aproximadas para un código tipo "2026-I" / "2026-II".
  Periodo periodoEstimado(String codigo) {
    final partes = codigo.split('-');
    final anio = int.tryParse(partes.first) ?? DateTime.now().year;
    final segundo = partes.length > 1 && partes[1].toUpperCase() == 'II';
    final inicio = segundo ? DateTime(anio, 8, 18) : DateTime(anio, 3, 23);
    return Periodo(
      codigo: codigo,
      inicio: inicio,
      fin: inicio.add(const Duration(days: 7 * 17 - 1)),
    );
  }

  Future<void> restablecerDemo() async {
    await _almacen.borrarSesion();
    _sembrar();
    usuarioActual = null;
    await guardar();
    notifyListeners();
  }

  void _sembrar() {
    final datos = demo ? construirDatosDemo() : construirDatosIniciales();
    periodoInicio = datos.periodoInicio;
    periodoActual = datos.secciones.isEmpty
        ? datos.codigoPeriodo
        : datos.secciones.first.periodo;
    sedes = [...datos.sedes];
    escuelas = [...datos.escuelas];
    usuarios = [...datos.usuarios];
    cursos = [...datos.cursos];
    secciones = [...datos.secciones];
    bloques = [...datos.bloques];
    matriculas = {
      for (final e in datos.matriculas.entries) e.key: [...e.value],
    };
    asistencias = [...datos.asistencias];
    justificaciones = [...datos.justificaciones];
    ingresos = [...datos.ingresos];
    visitantes = [...datos.visitantes];
    notificaciones = [...datos.notificaciones];
    periodos = [
      Periodo(
        codigo: periodoActual,
        inicio: periodoInicio,
        fin: periodoInicio.add(const Duration(days: 7 * 17 - 1)),
      ),
    ];
    usuarioActual = null;
  }

  Future<void> guardar() async {
    final data = <String, dynamic>{
      'version': _version,
      'periodoInicio': periodoInicio.toIso8601String(),
      'periodoActual': periodoActual,
      'sedes': sedes.map((e) => e.toJson()).toList(),
      'escuelas': escuelas.map((e) => e.toJson()).toList(),
      'usuarios': usuarios.map((e) => e.toJson()).toList(),
      'cursos': cursos.map((e) => e.toJson()).toList(),
      'secciones': secciones.map((e) => e.toJson()).toList(),
      'bloques': bloques.map((e) => e.toJson()).toList(),
      'matriculas': matriculas,
      'asistencias': asistencias.map((e) => e.toJson()).toList(),
      'justificaciones': justificaciones.map((e) => e.toJson()).toList(),
      'ingresos': ingresos.map((e) => e.toJson()).toList(),
      'visitantes': visitantes.map((e) => e.toJson()).toList(),
      'notificaciones': notificaciones.map((e) => e.toJson()).toList(),
      'periodos': periodos.map((e) => e.toJson()).toList(),
    };
    await _almacen.guardarMapa(data);
    notifyListeners();
  }

  void _desdeJson(Map<String, dynamic> data) {
    periodoInicio = DateTime.parse(data['periodoInicio'] as String);
    periodoActual = (data['periodoActual'] as String?) ?? '';
    sedes = ((data['sedes'] as List<dynamic>?) ?? const [])
        .map((e) => Sede.fromJson(e as Map<String, dynamic>))
        .toList();
    escuelas = ((data['escuelas'] as List<dynamic>?) ?? const [])
        .map((e) => Escuela.fromJson(e as Map<String, dynamic>))
        .toList();
    usuarios = (data['usuarios'] as List<dynamic>)
        .map((e) => Usuario.fromJson(e as Map<String, dynamic>))
        .toList();
    cursos = (data['cursos'] as List<dynamic>)
        .map((e) => Curso.fromJson(e as Map<String, dynamic>))
        .toList();
    secciones = (data['secciones'] as List<dynamic>)
        .map((e) => Seccion.fromJson(e as Map<String, dynamic>))
        .toList();
    bloques = (data['bloques'] as List<dynamic>)
        .map((e) => BloqueHorario.fromJson(e as Map<String, dynamic>))
        .toList();
    matriculas = (data['matriculas'] as Map<String, dynamic>).map(
      (clave, valor) =>
          MapEntry(clave, (valor as List<dynamic>).cast<String>()),
    );
    asistencias = (data['asistencias'] as List<dynamic>)
        .map((e) => Asistencia.fromJson(e as Map<String, dynamic>))
        .toList();
    justificaciones = (data['justificaciones'] as List<dynamic>)
        .map((e) => Justificacion.fromJson(e as Map<String, dynamic>))
        .toList();
    ingresos = (data['ingresos'] as List<dynamic>)
        .map((e) => IngresoCampus.fromJson(e as Map<String, dynamic>))
        .toList();
    visitantes = (data['visitantes'] as List<dynamic>)
        .map((e) => Visitante.fromJson(e as Map<String, dynamic>))
        .toList();
    notificaciones = (data['notificaciones'] as List<dynamic>)
        .map((e) => Notificacion.fromJson(e as Map<String, dynamic>))
        .toList();
    periodos = ((data['periodos'] as List<dynamic>?) ?? const [])
        .map((e) => Periodo.fromJson(e as Map<String, dynamic>))
        .toList();
    if (periodoActual.isEmpty) {
      periodoActual = secciones.isEmpty ? '2026-II' : secciones.first.periodo;
    }
    if (periodos.isEmpty) _migrarPeriodosV10();
  }

  String nuevoId(String prefijo) {
    _secuencia++;
    return '$prefijo-${DateTime.now().microsecondsSinceEpoch}-$_secuencia';
  }

  Periodo? periodoPorCodigo(String codigo) =>
      primero(periodos, (p) => p.codigo == codigo);

  Usuario? usuarioPorId(String id) => primero(usuarios, (u) => u.id == id);

  Curso? cursoPorId(String id) => primero(cursos, (c) => c.id == id);

  Seccion? seccionPorId(String id) => primero(secciones, (s) => s.id == id);

  BloqueHorario? bloquePorId(String id) => primero(bloques, (b) => b.id == id);

  Curso? cursoDeSeccion(Seccion seccion) => cursoPorId(seccion.cursoId);

  Usuario? docenteDeSeccion(Seccion seccion) => usuarioPorId(seccion.docenteId);

  Seccion? seccionDeBloque(BloqueHorario bloque) =>
      seccionPorId(bloque.seccionId);

  String nombreCursoDe(BloqueHorario bloque) {
    final seccion = seccionDeBloque(bloque);
    if (seccion == null) return 'Curso';
    return cursoDeSeccion(seccion)?.nombre ?? 'Curso';
  }

  String nombreSede(String sedeId) =>
      primero(sedes, (s) => s.id == sedeId)?.nombre ?? '';
}
