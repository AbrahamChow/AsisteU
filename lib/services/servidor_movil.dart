// Servicio: atiende a la app Android del alumno por la red local.
//
// La PC del kiosco hace de servidor: la app del celular se conecta por Wi-Fi
// a esta PC (puerto 8780) y consulta la asistencia, el horario y las
// justificaciones del alumno, o envía una justificación nueva. Es otra
// "vista" del MVC: no tiene reglas propias, usa los mismos controladores que
// las pantallas de escritorio.
//
// Solo entran alumnos, con su usuario y contraseña. Cada sesión es un token
// aleatorio que vive en memoria (al cerrar la app de escritorio, el celular
// vuelve a pedir el ingreso).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../controllers/controladores.dart';
import '../core/fechas.dart';
import '../core/helpers.dart';
import '../models/models.dart';

class ServidorMovil {
  ServidorMovil(this.ctrl, {this.puerto = puertoPorDefecto});

  static const puertoPorDefecto = 8780;

  /// El servicio que abrió la app de escritorio, si hay uno.
  static ServidorMovil? actual;

  /// Versión del protocolo que entiende la app del celular.
  static const version = 1;

  /// Tamaño máximo de una solicitud (la foto del certificado va dentro).
  static const _maximoBytes = 8 * 1024 * 1024;

  /// Duración de una sesión del celular.
  static const _duracionSesion = Duration(hours: 12);

  final Controladores ctrl;
  final int puerto;

  HttpServer? _servidor;
  final _sesiones = <String, ({String usuarioId, DateTime vence})>{};
  final _fallos = <String, ({int veces, DateTime hasta})>{};
  final _azar = Random.secure();

  /// Estado para mostrar en la PC: null si está activo, o el problema.
  final error = ValueNotifier<String?>(null);

  bool get activo => _servidor != null;

  /// Puerto en uso (con [puerto] = 0 el sistema elige uno libre).
  int? get puertoReal => _servidor?.port;

  Future<void> iniciar() async {
    if (_servidor != null) return;
    try {
      final servidor = await HttpServer.bind(InternetAddress.anyIPv4, puerto);
      _servidor = servidor;
      error.value = null;
      servidor.listen(
        (solicitud) => unawaited(_atender(solicitud)),
        onError: (Object e) => debugPrint('AsisteU móvil: $e'),
      );
      debugPrint('AsisteU móvil: escuchando en el puerto $puerto.');
    } catch (e) {
      error.value = 'No se pudo abrir el puerto $puerto: $e';
      debugPrint('AsisteU móvil: ${error.value}');
    }
  }

  Future<void> detener() async {
    await _servidor?.close(force: true);
    _servidor = null;
  }

  /// Direcciones IPv4 de esta PC en la red local (para escribir en el celular).
  static Future<List<String>> direcciones() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      final lista = [
        for (final interfaz in interfaces)
          for (final direccion in interfaz.addresses)
            if (!direccion.isLoopback && !direccion.isLinkLocal)
              direccion.address,
      ];
      // Primero las redes domésticas o de hotspot más comunes.
      lista.sort((a, b) {
        int peso(String ip) => ip.startsWith('192.168.')
            ? 0
            : ip.startsWith('10.')
            ? 1
            : 2;
        return peso(a).compareTo(peso(b));
      });
      return lista;
    } catch (_) {
      return const [];
    }
  }

  // ------------------------------------------------------------------ rutas

  Future<void> _atender(HttpRequest solicitud) async {
    final respuesta = solicitud.response;
    try {
      final ruta = solicitud.uri.path;
      final metodo = solicitud.method;
      final (codigo, cuerpo) = switch ((metodo, ruta)) {
        ('GET', '/api/estado') => (200, {'app': 'AsisteU', 'version': version}),
        ('POST', '/api/sesion') => await _iniciarSesion(solicitud),
        ('DELETE', '/api/sesion') => _cerrarSesion(solicitud),
        ('GET', '/api/resumen') => _conAlumno(solicitud, _resumen),
        ('POST', '/api/justificaciones') => await _conAlumnoAsync(
          solicitud,
          (alumno) => _justificar(solicitud, alumno),
        ),
        _ => (404, {'mensaje': 'Ruta no encontrada.'}),
      };
      respuesta
        ..statusCode = codigo
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(cuerpo));
    } catch (e) {
      debugPrint('AsisteU móvil: error al atender: $e');
      respuesta
        ..statusCode = 500
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'mensaje': 'Error interno del servidor.'}));
    } finally {
      await respuesta.close();
    }
  }

  Future<Map<String, dynamic>?> _leerJson(HttpRequest solicitud) async {
    if (solicitud.contentLength > _maximoBytes) return null;
    final partes = <int>[];
    await for (final trozo in solicitud) {
      partes.addAll(trozo);
      if (partes.length > _maximoBytes) return null;
    }
    try {
      final datos = jsonDecode(utf8.decode(partes));
      return datos is Map<String, dynamic> ? datos : null;
    } catch (_) {
      return null;
    }
  }

  Future<(int, Object)> _iniciarSesion(HttpRequest solicitud) async {
    final ip = solicitud.connectionInfo?.remoteAddress.address ?? '?';
    final bloqueo = _fallos[ip];
    if (bloqueo != null &&
        bloqueo.veces >= 5 &&
        DateTime.now().isBefore(bloqueo.hasta)) {
      return (
        429,
        {
          'mensaje':
              'Demasiados intentos. Espera un minuto e intenta de nuevo.',
        },
      );
    }
    final datos = await _leerJson(solicitud);
    final identificador = '${datos?['usuario'] ?? ''}'.trim();
    final clave = '${datos?['clave'] ?? ''}';
    final usuario = ctrl.auth.buscarUsuario(identificador);
    final valido =
        usuario != null &&
        usuario.rol == Rol.alumno &&
        clave.isNotEmpty &&
        usuario.password == clave;
    if (!valido) {
      final previo = _fallos[ip];
      _fallos[ip] = (
        veces: (previo?.veces ?? 0) + 1,
        hasta: DateTime.now().add(const Duration(minutes: 1)),
      );
      return (
        401,
        {
          'mensaje': usuario != null && usuario.rol != Rol.alumno
              ? 'La app es para alumnos. El personal usa la PC.'
              : 'Usuario o contraseña incorrectos.',
        },
      );
    }
    _fallos.remove(ip);
    _sesiones.removeWhere((_, s) => DateTime.now().isAfter(s.vence));
    final token = base64Url.encode(
      List<int>.generate(24, (_) => _azar.nextInt(256)),
    );
    _sesiones[token] = (
      usuarioId: usuario.id,
      vence: DateTime.now().add(_duracionSesion),
    );
    return (
      200,
      {'token': token, 'nombre': usuario.nombres, 'codigo': usuario.codigo},
    );
  }

  (int, Object) _cerrarSesion(HttpRequest solicitud) {
    final token = _token(solicitud);
    if (token != null) _sesiones.remove(token);
    return (200, {'mensaje': 'Sesión cerrada.'});
  }

  String? _token(HttpRequest solicitud) {
    final cabecera = solicitud.headers.value(HttpHeaders.authorizationHeader);
    if (cabecera == null || !cabecera.startsWith('Bearer ')) return null;
    return cabecera.substring(7).trim();
  }

  Usuario? _alumnoDe(HttpRequest solicitud) {
    final token = _token(solicitud);
    if (token == null) return null;
    final sesion = _sesiones[token];
    if (sesion == null) return null;
    if (DateTime.now().isAfter(sesion.vence)) {
      _sesiones.remove(token);
      return null;
    }
    final usuario = ctrl.personas.usuarioPorId(sesion.usuarioId);
    return usuario?.rol == Rol.alumno ? usuario : null;
  }

  static const _sinSesion = (
    401,
    {'mensaje': 'Tu sesión terminó. Vuelve a ingresar.'},
  );

  (int, Object) _conAlumno(
    HttpRequest solicitud,
    (int, Object) Function(Usuario) accion,
  ) {
    final alumno = _alumnoDe(solicitud);
    return alumno == null ? _sinSesion : accion(alumno);
  }

  Future<(int, Object)> _conAlumnoAsync(
    HttpRequest solicitud,
    Future<(int, Object)> Function(Usuario) accion,
  ) async {
    final alumno = _alumnoDe(solicitud);
    return alumno == null ? _sinSesion : await accion(alumno);
  }

  // -------------------------------------------------------------- respuestas

  static String _idAusencia(AusenciaJustificable a) =>
      '${a.bloque.id}|${claveFecha(a.fecha)}';

  Map<String, dynamic> _bloque(BloqueHorario bloque) {
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final docente = seccion == null
        ? null
        : ctrl.academico.docenteDeSeccion(seccion);
    return {
      'curso': curso?.nombre ?? 'Curso',
      'seccion': seccion?.nombre ?? '',
      'dia': bloque.diaSemana,
      'inicio': bloque.horaInicio,
      'fin': bloque.horaFin,
      'aula': ubicacionAula(bloque),
      'porConfirmar': bloque.aulaPorConfirmar,
      'docente': docente?.nombres ?? '',
    };
  }

  (int, Object) _resumen(Usuario alumno) {
    final total = ctrl.asistencia.resumenDe(alumno);
    final cursos = ctrl.asistencia.estadisticasDe(alumno);
    final ahora = DateTime.now();
    final bloques = [...ctrl.academico.bloquesDe(alumno)]
      ..sort((a, b) {
        final dia = a.diaSemana.compareTo(b.diaSemana);
        return dia != 0 ? dia : a.horaInicio.compareTo(b.horaInicio);
      });
    final hoy = {
      for (final p in ctrl.academico.bloquesProgramadosDelDia(alumno, ahora))
        p.bloque.id,
    };
    final justificaciones = ctrl.justificacion.justificacionesDe(alumno.id);
    return (
      200,
      {
        'alumno': {
          'nombre': alumno.nombres,
          'codigo': alumno.codigo,
          'carrera': alumno.escuela,
        },
        'periodo': ctrl.academico.periodoEtiqueta,
        'total': {
          'sesiones': total.sesiones,
          'asistidas': total.asistidas,
          'justificadas': total.justificadas,
          'inasistencias': total.inasistencias,
          'porcentajeAsistencia': total.porcentajeAsistencia,
          'porcentajeInasistencia': total.porcentajeInasistencia,
        },
        'cursos': [
          for (final c in cursos)
            {
              'curso': c.cursoNombre,
              'seccion': c.seccionNombre,
              'sesiones': c.sesiones,
              'asistidas': c.asistidas,
              'justificadas': c.justificadas,
              'inasistencias': c.inasistencias,
              'porcentajeInasistencia': c.porcentajeInasistencia,
              'enRiesgo': c.sesiones > 0 && c.porcentajeInasistencia >= 30,
            },
        ],
        'horario': [
          for (final b in bloques) {..._bloque(b), 'hoy': hoy.contains(b.id)},
        ],
        'justificaciones': [
          for (final j in justificaciones)
            {
              'curso': ctrl.academico.bloquePorId(j.bloqueId) == null
                  ? 'Curso'
                  : ctrl.academico.nombreCursoDe(
                      ctrl.academico.bloquePorId(j.bloqueId)!,
                    ),
              'fecha': j.fecha.toIso8601String(),
              'motivo': j.motivo,
              'estado': j.estado.name,
              'respuesta': j.motivoDecision,
              'conFoto': j.adjunto != null,
            },
        ],
        'ausencias': [
          for (final a in ctrl.justificacion.ausenciasJustificables(alumno))
            {
              'id': _idAusencia(a),
              'curso': a.curso.nombre,
              'seccion': a.seccion.nombre,
              'fecha': a.fecha.toIso8601String(),
              'inicio': a.bloque.horaInicio,
              'fin': a.bloque.horaFin,
            },
        ],
      },
    );
  }

  Future<(int, Object)> _justificar(
    HttpRequest solicitud,
    Usuario alumno,
  ) async {
    final datos = await _leerJson(solicitud);
    if (datos == null) {
      return (400, {'mensaje': 'La solicitud no es válida o es muy grande.'});
    }
    final id = '${datos['ausencia'] ?? ''}';
    AusenciaJustificable? ausencia;
    for (final a in ctrl.justificacion.ausenciasJustificables(alumno)) {
      if (_idAusencia(a) == id) ausencia = a;
    }
    if (ausencia == null) {
      return (409, {'mensaje': 'Esa inasistencia ya no se puede justificar.'});
    }
    Uint8List? foto;
    final fotoTexto = datos['foto'];
    if (fotoTexto is String && fotoTexto.isNotEmpty) {
      try {
        foto = base64Decode(fotoTexto);
      } catch (_) {
        return (400, {'mensaje': 'La foto no es válida.'});
      }
    }
    final resultado = await ctrl.justificacion.crearJustificacion(
      alumno,
      ausencia,
      '${datos['motivo'] ?? ''}',
      adjunto: foto,
    );
    return (resultado.exito ? 200 : 422, {'mensaje': resultado.mensaje});
  }
}
