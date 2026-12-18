import 'package:flutter/material.dart';

import '../controllers/controladores.dart';
import '../services/face_service.dart';
import '../services/fotos_visitantes.dart';
import 'rostro_dialog.dart' show RostrosEnrolados;
import 'widgets.dart';

/// Pide confirmación y deja el sistema como recién empezado para una
/// exposición: borra la actividad y todos los rostros, conservando personas,
/// cursos, horarios y matrículas. Devuelve el estado del motor facial si se
/// restableció, o null si se canceló o falló.
Future<EstadoMotorFacial?> restablecerParaExponer(BuildContext context) async {
  final ctrl = Controladores.of(context);
  final mensajero = ScaffoldMessenger.of(context);
  final colorError = Theme.of(context).colorScheme.error;
  final confirmado = await confirmarAccion(
    context,
    titulo: 'Restablecer para exponer',
    mensaje:
        'Se borrarán todas las asistencias, justificaciones, ingresos, visitantes '
        '(con sus fotos) y notificaciones, y todos los rostros registrados. Se conservan las '
        'personas, cursos, horarios y matrículas. Antes se guarda una copia de '
        'seguridad de los datos. Después tendrás que enrolar los rostros de nuevo.',
    confirmar: 'Restablecer',
    peligroso: true,
  );
  if (!confirmado) return null;

  final servicio = FaceService.instancia;
  final error = await ctrl.asistencia.restablecerParaExponer();
  if (error == null) {
    await FotosVisitantes.instancia.borrarTodas();
    await FotosJustificaciones.instancia.borrarTodas();
  }
  EstadoMotorFacial? estado;
  if (error == null && await servicio.iniciar()) {
    estado = await servicio.reiniciar();
  }
  RostrosEnrolados.actualizarDesde(estado);

  final mensaje =
      error ??
      (estado == null
          ? 'Se borró la actividad, pero no se pudieron borrar los rostros. '
                '${servicio.ultimoError ?? ''}'
          : 'Listo: el sistema quedó sin actividad ni rostros. '
                'Enrola tu rostro y prueba Asistencia.');
  mensajero.showSnackBar(
    SnackBar(
      content: Text(mensaje),
      backgroundColor: error == null && estado != null ? null : colorError,
    ),
  );
  return estado;
}
