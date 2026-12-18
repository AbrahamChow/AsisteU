import 'dart:io';

Future<void> borrarArchivo(String ruta) async {
  if (ruta.isEmpty) return;
  try {
    await File(ruta).delete();
  } catch (_) {
    // Si no se puede borrar (ya no existe o está en uso) no se interrumpe
    // el reconocimiento.
  }
}
