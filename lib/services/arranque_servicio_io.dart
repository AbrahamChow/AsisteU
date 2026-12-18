import 'dart:convert';
import 'dart:io';

void _registrar(String mensaje) {
  try {
    final log = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}asisteu_face_start.log',
    );
    if (log.existsSync() && log.lengthSync() > 512 * 1024) {
      log.writeAsStringSync('');
    }
    log.writeAsStringSync(
      '${DateTime.now().toIso8601String()} $mensaje\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {}
}

Future<String?> intentarLanzarServidorFacial(String baseUrl) async {
  _registrar(
    'inicio cwd=${Directory.current.path} exe=${Platform.resolvedExecutable}',
  );
  final script = _buscarSubiendo('tools/face_server.py');
  if (script == null) {
    _registrar('sin script');
    return 'No se encontró tools/face_server.py. Abre la app desde la carpeta del proyecto.';
  }
  final python = _buscarPython(script);
  if (python == null) {
    _registrar('sin python');
    return 'No se encontró Python. Instala las dependencias de tools/requirements.txt.';
  }
  _registrar('script=$script python=$python');
  final puerto = Uri.parse(baseUrl).port;
  _terminarServidoresColgados();
  await Future<void>.delayed(const Duration(milliseconds: 350));
  try {
    final proceso = await Process.start(
      python,
      [script, '--puerto', '$puerto'],
      workingDirectory: Directory(script).parent.parent.path,
      runInShell: false,
      includeParentEnvironment: false,
      environment: {
        // Sin PYTHONHOME ni PYTHONPATH de la PC: usaría otro Python.
        for (final variable in Platform.environment.entries)
          if (!const {
            'PYTHONHOME',
            'PYTHONPATH',
          }.contains(variable.key.toUpperCase()))
            variable.key: variable.value,
        'PYTHONNOUSERSITE': '1',
        'PYTHONUTF8': '1',
        'PYTHONIOENCODING': 'utf-8',
      },
    );
    _registrar('lanzado pid=${proceso.pid}');
    var lineasSalida = 0;
    const decodificador = Utf8Decoder(allowMalformed: true);
    proceso.stdout.transform(decodificador).listen((linea) {
      if (lineasSalida < 4) {
        _registrar('OUT $linea');
        lineasSalida++;
      }
    }, onError: (Object error) => _registrar('OUT-ERR $error'));
    proceso.stderr
        .transform(decodificador)
        .listen(
          (linea) => _registrar('ERR $linea'),
          onError: (Object error) => _registrar('ERR-ERR $error'),
        );
    proceso.exitCode.then((codigo) => _registrar('EXIT $codigo'));
    return null;
  } catch (error) {
    _registrar('error=$error');
    return 'No se pudo iniciar el motor facial: $error';
  }
}

void _terminarServidoresColgados() {
  if (!Platform.isWindows) return;
  const comando = r'''
Get-CimInstance Win32_Process -Filter "Name = 'python.exe' OR Name = 'pythonw.exe'" |
  Where-Object { $_.CommandLine -like '*face_server.py*' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
''';
  try {
    final resultado = Process.runSync('powershell.exe', [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      comando,
    ]);
    _registrar('limpieza servidores previos exit=${resultado.exitCode}');
  } catch (error) {
    _registrar('limpieza servidores error=$error');
  }
}

String? _buscarSubiendo(String relativo) {
  final rutaRelativa = relativo.replaceAll('/', Platform.pathSeparator);
  final bases = <Directory>[
    Directory.current,
    File(Platform.resolvedExecutable).parent,
  ];
  for (final base in bases) {
    var actual = base;
    for (var i = 0; i < 8; i++) {
      final archivo = File(
        '${actual.path}${Platform.pathSeparator}$rutaRelativa',
      );
      if (archivo.existsSync()) return archivo.absolute.path;
      final padre = actual.parent;
      if (padre.path == actual.path) break;
      actual = padre;
    }
  }
  return null;
}

String? _buscarPython(String script) {
  final raiz = File(script).parent.parent;
  final venv = File(
    '${raiz.path}${Platform.pathSeparator}tools${Platform.pathSeparator}.venv'
    '${Platform.pathSeparator}Scripts${Platform.pathSeparator}python.exe',
  );
  if (venv.existsSync()) return venv.path;

  // Python portátil con OpenCV que trae el instalador (tools/python).
  final incluido = File(
    '${raiz.path}${Platform.pathSeparator}tools${Platform.pathSeparator}python'
    '${Platform.pathSeparator}python.exe',
  );
  if (incluido.existsSync()) return incluido.path;

  final variable = Platform.environment['ASISTEU_PYTHON'];
  if (variable != null && File(variable).existsSync()) return variable;

  for (final ejecutable in ['python.exe', 'py.exe']) {
    try {
      final resultado = Process.runSync('where.exe', [ejecutable]);
      if (resultado.exitCode != 0) continue;
      final lineas = '${resultado.stdout}'
          .split(RegExp(r'\r?\n'))
          .map((linea) => linea.trim())
          .where((linea) => linea.isNotEmpty);
      for (final linea in lineas) {
        if (File(linea).existsSync()) return linea;
      }
    } catch (_) {
      continue;
    }
  }
  return null;
}
