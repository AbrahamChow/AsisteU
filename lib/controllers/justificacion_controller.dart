// Controlador (MVC): justificaciones.
import 'dart:typed_data';

import '../core/fechas.dart';
import '../models/base_datos.dart';
import '../models/models.dart';
import '../services/fotos_visitantes.dart';
import 'academico_controller.dart';
import 'asistencia_controller.dart';

/// Controlador de justificaciones de inasistencia.
class JustificacionController {
  JustificacionController(
    this.db,
    this.academico,
    this.asistencia, {
    FotosJustificaciones? adjuntos,
  }) : adjuntos = adjuntos ?? FotosJustificaciones.instancia;

  /// Dónde se guardan las fotos de los certificados.
  final FotosJustificaciones adjuntos;

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;
  final AcademicoController academico;
  final AsistenciaController asistencia;

  List<Justificacion> get justificaciones => db.justificaciones;

  List<AusenciaJustificable> ausenciasJustificables(Usuario usuario) {
    final resultado = <AusenciaJustificable>[];
    final limite = DateTime.now().subtract(const Duration(days: 30));
    for (final seccion in academico.seccionesDe(usuario)) {
      final curso = db.cursoDeSeccion(seccion);
      if (curso == null) continue;
      for (final bloque in db.bloques.where((b) => b.seccionId == seccion.id)) {
        for (final fecha in asistencia.sesionesRealizadas(bloque)) {
          if (fecha.isBefore(limite)) continue;
          final clave = claveFecha(fecha);
          final asistio = db.asistencias.any(
            (a) =>
                a.usuarioId == usuario.id &&
                a.bloqueId == bloque.id &&
                claveFecha(a.fecha) == clave,
          );
          if (asistio) continue;
          final existente = db.justificaciones.any(
            (j) =>
                j.usuarioId == usuario.id &&
                j.bloqueId == bloque.id &&
                claveFecha(j.fecha) == clave &&
                (j.estado == EstadoJustificacion.pendiente ||
                    j.estado == EstadoJustificacion.aprobada),
          );
          if (existente) continue;
          resultado.add(
            AusenciaJustificable(
              bloque: bloque,
              seccion: seccion,
              curso: curso,
              fecha: fecha,
            ),
          );
        }
      }
    }
    resultado.sort((a, b) => b.fecha.compareTo(a.fecha));
    return resultado;
  }

  Future<ResultadoOperacion> crearJustificacion(
    Usuario usuario,
    AusenciaJustificable ausencia,
    String motivo, {
    Uint8List? adjunto,
  }) async {
    if (motivo.trim().length < 10) {
      return const ResultadoOperacion(
        false,
        'Describe el motivo con al menos 10 caracteres.',
      );
    }
    final id = db.nuevoId('jus');
    final archivo = adjunto == null
        ? null
        : await adjuntos.guardar(id, adjunto);
    if (adjunto != null && archivo == null) {
      return const ResultadoOperacion(
        false,
        'No se pudo guardar la foto del certificado. Intenta de nuevo.',
      );
    }
    db.justificaciones.add(
      Justificacion(
        id: id,
        usuarioId: usuario.id,
        bloqueId: ausencia.bloque.id,
        fecha: ausencia.fecha,
        motivo: motivo.trim(),
        estado: EstadoJustificacion.pendiente,
        fechaSolicitud: DateTime.now(),
        adjunto: archivo,
      ),
    );
    for (final admin in db.usuarios.where(
      (u) => u.rol == Rol.administrativo || u.rol == Rol.admin,
    )) {
      db.notificaciones.add(
        Notificacion(
          id: db.nuevoId('not'),
          usuarioId: admin.id,
          titulo: 'Nueva justificación pendiente',
          mensaje:
              '${usuario.nombres} presentó una justificación de ${ausencia.curso.nombre} (${ausencia.seccion.nombre}).',
          fechaHora: DateTime.now(),
          tipo: TipoNotificacion.justificacion,
        ),
      );
    }
    await db.guardar();
    return const ResultadoOperacion(
      true,
      'Solicitud registrada. Secretaría Académica la revisará.',
    );
  }

  List<Justificacion> justificacionesDe(String usuarioId) {
    final lista = db.justificaciones
        .where((j) => j.usuarioId == usuarioId)
        .toList();
    lista.sort((a, b) => b.fechaSolicitud.compareTo(a.fechaSolicitud));
    return lista;
  }

  List<Justificacion> justificacionesPendientes() {
    final lista = db.justificaciones
        .where((j) => j.estado == EstadoJustificacion.pendiente)
        .toList();
    lista.sort((a, b) => a.fechaSolicitud.compareTo(b.fechaSolicitud));
    return lista;
  }

  Future<ResultadoOperacion> resolverJustificacion(
    String justificacionId,
    Usuario revisor, {
    required bool aprobar,
    String? motivoDecision,
  }) async {
    if (!db.esGestor) {
      return const ResultadoOperacion(
        false,
        'Solo administración puede resolver justificaciones.',
      );
    }
    final indice = db.justificaciones.indexWhere(
      (j) => j.id == justificacionId,
    );
    if (indice < 0) {
      return const ResultadoOperacion(
        false,
        'No se encontró la justificación.',
      );
    }
    final actual = db.justificaciones[indice];
    if (actual.estado != EstadoJustificacion.pendiente) {
      return const ResultadoOperacion(
        false,
        'La justificación ya fue resuelta.',
      );
    }
    db.justificaciones[indice] = actual.copyWith(
      estado: aprobar
          ? EstadoJustificacion.aprobada
          : EstadoJustificacion.rechazada,
      motivoDecision: motivoDecision?.trim().isEmpty ?? true
          ? (aprobar
                ? 'Aprobada por Secretaría Académica.'
                : 'Rechazada por Secretaría Académica.')
          : motivoDecision!.trim(),
      resueltoPor: revisor.id,
    );
    final bloque = db.bloquePorId(actual.bloqueId);
    final curso = bloque == null ? 'curso' : db.nombreCursoDe(bloque);
    db.notificaciones.add(
      Notificacion(
        id: db.nuevoId('not'),
        usuarioId: actual.usuarioId,
        titulo: 'Justificación ${aprobar ? 'aprobada' : 'rechazada'}',
        mensaje:
            'Tu justificación de $curso fue ${aprobar ? 'aprobada' : 'rechazada'} por ${revisor.nombres}.',
        fechaHora: DateTime.now(),
        tipo: TipoNotificacion.justificacion,
      ),
    );
    await db.guardar();
    return ResultadoOperacion(
      true,
      aprobar ? 'Justificación aprobada.' : 'Justificación rechazada.',
    );
  }

  int get justificacionesPendientesTotal => justificacionesPendientes().length;
}
