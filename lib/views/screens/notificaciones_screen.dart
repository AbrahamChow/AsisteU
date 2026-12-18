import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../widgets.dart';

class NotificacionesPage extends StatelessWidget {
  const NotificacionesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final notificaciones = ctrl.notificacion.notificacionesDe(usuario.id);
    final noLeidas = ctrl.notificacion.notificacionesNoLeidas(usuario.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          if (noLeidas > 0)
            TextButton.icon(
              onPressed: () => ctrl.notificacion.marcarTodasLeidas(usuario.id),
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Marcar leídas'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (noLeidas > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BannerNota(
                    icono: Icons.mark_email_unread_outlined,
                    texto:
                        'Tienes $noLeidas notificaciones sin leer. Las alertas de inasistencias se generan al acercarse o superar el límite del 30 %.',
                  ),
                ),
              if (notificaciones.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: ListaVacia(
                      icono: Icons.notifications_none,
                      titulo: 'Sin notificaciones',
                      mensaje: 'Aquí verás el resultado del marcado, el estado de tus justificaciones y las alertas académicas.',
                    ),
                  ),
                )
              else
                for (final notificacion in notificaciones) ...[
                  Card(
                    color: notificacion.leida
                        ? null
                        : Theme.of(context).colorScheme.primaryContainer
                              .withValues(alpha: 0.35),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      onTap: notificacion.leida
                          ? null
                          : () => ctrl.notificacion.marcarNotificacionLeida(
                              notificacion.id,
                            ),
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: Icon(
                          iconoTipoNotificacion(notificacion.tipo),
                          size: 20,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              notificacion.titulo,
                              style: TextStyle(
                                fontWeight: notificacion.leida
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!notificacion.leida)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(notificacion.mensaje),
                            const SizedBox(height: 4),
                            Text(
                              fechaHoraCorta(notificacion.fechaHora),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
