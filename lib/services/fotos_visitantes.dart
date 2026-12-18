// Servicio: guarda en el equipo las fotos de los visitantes y los
// certificados que los alumnos adjuntan a sus justificaciones.
//
// Las fotos van a la carpeta de datos de la aplicación (no a Imágenes del
// usuario), en una subcarpeta por tipo, y solo las ven los perfiles que
// consultan los registros.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Fotos de los visitantes (subcarpeta "visitantes").
class FotosVisitantes extends CarpetaFotos {
  FotosVisitantes._() : super('visitantes');

  static final instancia = FotosVisitantes._();
}

/// Certificados adjuntos a las justificaciones (subcarpeta "justificaciones").
class FotosJustificaciones extends CarpetaFotos {
  FotosJustificaciones._() : super('justificaciones');

  static final instancia = FotosJustificaciones._();
}

/// Carpeta de fotos dentro de los datos de la aplicación.
class CarpetaFotos {
  CarpetaFotos(this.subcarpeta);

  final String subcarpeta;

  Directory? _carpeta;

  Future<Directory> _directorio() async {
    final existente = _carpeta;
    if (existente != null) return existente;
    final base = await getApplicationSupportDirectory();
    final carpeta = Directory(
      '${base.path}${Platform.pathSeparator}$subcarpeta',
    );
    await carpeta.create(recursive: true);
    return _carpeta = carpeta;
  }

  /// Guarda la foto y devuelve el nombre del archivo, o null si falló.
  Future<String?> guardar(String id, Uint8List bytes) async {
    try {
      final carpeta = await _directorio();
      final nombre = '$id.jpg';
      await File('${carpeta.path}${Platform.pathSeparator}$nombre')
          .writeAsBytes(bytes, flush: true);
      return nombre;
    } catch (error) {
      debugPrint('AsisteU: no se pudo guardar la foto en $subcarpeta: $error');
      return null;
    }
  }

  /// Archivo de la foto, si existe.
  Future<File?> archivo(String? nombre) async {
    if (nombre == null) return null;
    try {
      final carpeta = await _directorio();
      final file = File('${carpeta.path}${Platform.pathSeparator}$nombre');
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// Bytes de la foto, si existe.
  Future<Uint8List?> leer(String? nombre) async {
    try {
      return await (await archivo(nombre))?.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// Borra todas las fotos (al restablecer el sistema para la exposición).
  Future<void> borrarTodas() async {
    try {
      final carpeta = await _directorio();
      if (await carpeta.exists()) await carpeta.delete(recursive: true);
      _carpeta = null;
    } catch (error) {
      debugPrint('AsisteU: no se pudieron borrar las fotos: $error');
    }
  }
}
