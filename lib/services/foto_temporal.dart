import 'dart:typed_data';

import 'package:camera/camera.dart';

import 'borrar_archivo_stub.dart' if (dart.library.io) 'borrar_archivo_io.dart';

/// Lee los bytes de una foto tomada con la cámara y borra el archivo.
///
/// En Windows, `takePicture` guarda cada foto en la carpeta Imágenes del
/// usuario (PhotoCapture_*.jpeg) y nunca la elimina; el kiosco toma una cada
/// pocos segundos, así que sin esto el disco se llena de fotos de rostros.
Future<Uint8List> leerYDescartar(XFile foto) async {
  try {
    return await foto.readAsBytes();
  } finally {
    await borrarArchivo(foto.path);
  }
}
