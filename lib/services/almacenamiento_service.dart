// Servicio: guarda y lee los datos de la app en una base SQLite del equipo.
//
// Cada tipo de dato (usuarios, cursos, asistencias…) tiene su tabla, con una
// fila por registro: el id, su posición en la lista y el registro en JSON.
// Al guardar solo se escriben las filas que cambiaron, dentro de una
// transacción: si algo falla o se corta la luz, queda el estado anterior
// completo.
//
// La sesión abierta sigue en SharedPreferences (es una preferencia, no un
// dato). Los datos que la app guardaba antes en SharedPreferences se pasan a
// SQLite la primera vez y se conserva una copia de seguridad.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

class Almacenamiento {
  /// [sqlite] es la base donde se guardan los datos. Sin ella se usa una base
  /// en memoria, compartida por quienes usan las mismas [prefs] (pruebas).
  Almacenamiento(this._prefs, {Database? sqlite})
    : _db = sqlite ?? (_enMemoria[_prefs] ??= sqlite3.openInMemory()) {
    _prepararEsquema();
  }

  /// Abre (o crea) la base de datos en [ruta].
  static Database abrirArchivo(String ruta) {
    final db = sqlite3.open(ruta);
    // WAL: escrituras rápidas y seguras ante cortes; NORMAL basta con WAL.
    db.execute('PRAGMA journal_mode = WAL;');
    db.execute('PRAGMA synchronous = NORMAL;');
    return db;
  }

  static final _enMemoria = Expando<Database>('asisteu_sqlite');

  final SharedPreferences _prefs;
  final Database _db;

  /// Clave donde la versión anterior guardaba todos los datos.
  static const _claveDbAntigua = 'asisteu_db';
  static const _claveSesion = 'asisteu_sesion';

  /// Prefijo de las copias de seguridad. Cada copia conserva el JSON original
  /// sin tocar (por ejemplo, si los datos no se pudieron cargar).
  static const prefijoRespaldo = 'asisteu_db_respaldo_';

  /// Listas de registros y la tabla de cada una.
  static const colecciones = [
    'sedes',
    'escuelas',
    'usuarios',
    'cursos',
    'secciones',
    'bloques',
    'asistencias',
    'justificaciones',
    'ingresos',
    'visitantes',
    'notificaciones',
    'periodos',
  ];

  /// Tabla de matrículas: clave de la matrícula y su lista de ids.
  static const _matriculas = 'matriculas';

  /// Valores sueltos (versión de los datos, periodo actual…).
  static const _meta = 'meta';

  /// Últimas filas escritas, por tabla e id: permiten escribir solo lo que
  /// cambió. null mientras no se haya leído o escrito la base.
  Map<String, Map<String, (int, String)>>? _escrito;

  /// Últimos valores sueltos escritos (clave → JSON).
  Map<String, String>? _metaEscrito;

  void _prepararEsquema() {
    final version = _db.select('PRAGMA user_version').first.values.first;
    if (version == 1) return;
    _db.execute('BEGIN');
    try {
      for (final tabla in [...colecciones, _matriculas]) {
        _db.execute(
          'CREATE TABLE IF NOT EXISTS $tabla ('
          'id TEXT PRIMARY KEY, '
          'orden INTEGER NOT NULL, '
          'datos TEXT NOT NULL)',
        );
      }
      _db.execute(
        'CREATE TABLE IF NOT EXISTS $_meta ('
        'clave TEXT PRIMARY KEY, valor TEXT NOT NULL)',
      );
      _db.execute(
        'CREATE TABLE IF NOT EXISTS respaldos ('
        'clave TEXT PRIMARY KEY, creado TEXT NOT NULL, datos TEXT NOT NULL)',
      );
      // Consultas frecuentes de reportes: asistencias por persona y fecha.
      _db.execute(
        'CREATE INDEX IF NOT EXISTS asistencias_usuario ON asistencias '
        "(json_extract(datos, '\$.usuarioId'))",
      );
      _db.execute('PRAGMA user_version = 1');
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Hay datos de la versión anterior (SharedPreferences) por pasar a SQLite.
  bool get pendienteDeMigrar => _prefs.getString(_claveDbAntigua) != null;

  /// JSON con todos los datos, o null si nunca se guardó nada.
  String? leerDatos() {
    final antiguo = _prefs.getString(_claveDbAntigua);
    if (antiguo != null) return antiguo;
    final mapa = _leerMapa();
    return mapa == null ? null : jsonEncode(mapa);
  }

  Map<String, dynamic>? _leerMapa() {
    final metaCruda = _leerMeta();
    if (!metaCruda.containsKey('version')) return null;
    _metaEscrito = metaCruda;
    final meta = {
      for (final MapEntry(:key, :value) in metaCruda.entries)
        key: jsonDecode(value),
    };
    final escrito = <String, Map<String, (int, String)>>{};
    final mapa = <String, dynamic>{...meta};
    for (final tabla in colecciones) {
      final filas = _filas(tabla);
      escrito[tabla] = filas;
      mapa[tabla] = [for (final (_, datos) in filas.values) jsonDecode(datos)];
    }
    final matriculas = _filas(_matriculas);
    escrito[_matriculas] = matriculas;
    mapa[_matriculas] = {
      for (final MapEntry(key: id, value: (_, datos)) in matriculas.entries)
        id: jsonDecode(datos),
    };
    _escrito = escrito;
    return mapa;
  }

  Map<String, String> _leerMeta() => {
    for (final fila in _db.select('SELECT clave, valor FROM $_meta'))
      fila['clave'] as String: fila['valor'] as String,
  };

  /// Filas de [tabla] en su orden: id → (orden, JSON).
  Map<String, (int, String)> _filas(String tabla) => {
    for (final fila in _db.select(
      'SELECT id, orden, datos FROM $tabla ORDER BY orden',
    ))
      fila['id'] as String: (fila['orden'] as int, fila['datos'] as String),
  };

  /// Guarda todos los datos de [mapa]; solo escribe las filas que cambiaron.
  Future<void> guardarMapa(Map<String, dynamic> mapa) async {
    final escrito = _escrito ?? _leerEscrito();
    final metaAntes = _metaEscrito ?? _leerMeta();
    final metaNueva = {
      for (final MapEntry(:key, :value) in mapa.entries)
        if (!colecciones.contains(key) && key != _matriculas)
          key: jsonEncode(value),
    };
    final nuevo = <String, Map<String, (int, String)>>{};
    for (final tabla in colecciones) {
      final filas = <String, (int, String)>{};
      final lista = (mapa[tabla] as List?) ?? const [];
      for (var i = 0; i < lista.length; i++) {
        final registro = lista[i] as Map<String, dynamic>;
        var id = '${registro['id'] ?? registro['codigo'] ?? i}';
        // Un id repetido no debe pisar al otro registro.
        if (filas.containsKey(id)) id = '$id#$i';
        filas[id] = (i, jsonEncode(registro));
      }
      nuevo[tabla] = filas;
    }
    final matriculas = (mapa[_matriculas] as Map?) ?? const {};
    var i = 0;
    nuevo[_matriculas] = {
      for (final MapEntry(:key, :value) in matriculas.entries)
        '$key': (i++, jsonEncode(value)),
    };

    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final MapEntry(key: tabla, value: filas) in nuevo.entries) {
        final antes = escrito[tabla] ?? const {};
        final guardar = _db.prepare(
          'INSERT INTO $tabla (id, orden, datos) VALUES (?, ?, ?) '
          'ON CONFLICT(id) DO UPDATE SET '
          'orden = excluded.orden, datos = excluded.datos',
        );
        final borrar = _db.prepare('DELETE FROM $tabla WHERE id = ?');
        try {
          for (final MapEntry(key: id, value: fila) in filas.entries) {
            if (antes[id] != fila) guardar.execute([id, fila.$1, fila.$2]);
          }
          for (final id in antes.keys) {
            if (!filas.containsKey(id)) borrar.execute([id]);
          }
        } finally {
          guardar.close();
          borrar.close();
        }
      }
      final meta = _db.prepare(
        'INSERT INTO $_meta (clave, valor) VALUES (?, ?) '
        'ON CONFLICT(clave) DO UPDATE SET valor = excluded.valor',
      );
      try {
        for (final MapEntry(:key, :value) in metaNueva.entries) {
          if (metaAntes[key] != value) meta.execute([key, value]);
        }
      } finally {
        meta.close();
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      // Se vuelve a leer de la base en el próximo guardado.
      _escrito = null;
      _metaEscrito = null;
      rethrow;
    }
    _escrito = nuevo;
    _metaEscrito = metaNueva;
    await _terminarMigracion();
  }

  Map<String, Map<String, (int, String)>> _leerEscrito() => {
    for (final tabla in [...colecciones, _matriculas]) tabla: _filas(tabla),
  };

  /// Los datos de la versión anterior ya están en SQLite: se guardan como
  /// copia de seguridad y se quitan de SharedPreferences.
  Future<void> _terminarMigracion() async {
    final antiguo = _prefs.getString(_claveDbAntigua);
    if (antiguo == null) return;
    final yaRespaldado = _db.select(
      'SELECT 1 FROM respaldos WHERE datos = ? LIMIT 1',
      [antiguo],
    );
    if (yaRespaldado.isEmpty) await respaldar(antiguo);
    await _prefs.remove(_claveDbAntigua);
  }

  /// Id del usuario con sesión abierta, si hay.
  String? leerSesion() => _prefs.getString(_claveSesion);

  Future<void> guardarSesion(String usuarioId) =>
      _prefs.setString(_claveSesion, usuarioId);

  Future<void> borrarSesion() => _prefs.remove(_claveSesion);

  /// Guarda [crudo] como copia de seguridad y devuelve la clave usada.
  Future<String> respaldar(String crudo) async {
    final ahora = DateTime.now();
    var clave =
        '$prefijoRespaldo${ahora.toIso8601String().replaceAll(':', '-').replaceAll('.', '-')}';
    // Dos copias en el mismo instante no se pisan.
    var n = 1;
    while (_db.select('SELECT 1 FROM respaldos WHERE clave = ?', [
      clave,
    ]).isNotEmpty) {
      clave = '${clave.split('#').first}#${n++}';
    }
    _db.execute(
      'INSERT INTO respaldos (clave, creado, datos) VALUES (?, ?, ?)',
      [clave, ahora.toIso8601String(), crudo],
    );
    return clave;
  }

  /// Claves de las copias de seguridad, de la más antigua a la más nueva.
  List<String> clavesRespaldo() => [
    for (final fila in _db.select(
      'SELECT clave FROM respaldos ORDER BY creado, clave',
    ))
      fila['clave'] as String,
  ];

  /// Contenido de una copia de seguridad.
  String? leerRespaldo(String clave) {
    final filas = _db.select('SELECT datos FROM respaldos WHERE clave = ?', [
      clave,
    ]);
    return filas.isEmpty ? null : filas.first['datos'] as String;
  }
}
