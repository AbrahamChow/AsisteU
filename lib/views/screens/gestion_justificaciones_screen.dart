import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../../services/fotos_visitantes.dart';
import '../widgets.dart';

class GestionJustificacionesScreen extends StatefulWidget {
  const GestionJustificacionesScreen({super.key});

  @override
  State<GestionJustificacionesScreen> createState() =>
      _GestionJustificacionesScreenState();
}

class _GestionJustificacionesScreenState
    extends State<GestionJustificacionesScreen> {
  String _filtro = 'Pendientes';

  List<Justificacion> _filtrar(List<Justificacion> todas) {
    switch (_filtro) {
      case 'Aprobadas':
        return todas
            .where((j) => j.estado == EstadoJustificacion.aprobada)
            .toList();
      case 'Rechazadas':
        return todas
            .where((j) => j.estado == EstadoJustificacion.rechazada)
            .toList();
      case 'Todas':
        return todas;
      default:
        return todas
            .where((j) => j.estado == EstadoJustificacion.pendiente)
            .toList();
    }
  }

  Future<void> _resolver(Justificacion justificacion, bool aprobar) async {
    final ctrl = Controladores.of(context);
    final revisor = ctrl.auth.usuarioActual;
    if (revisor == null) return;
    final decision = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoDecision(aprobar: aprobar),
    );
    if (decision == null || !mounted) return;
    final resultado = await ctrl.justificacion.resolverJustificacion(
      justificacion.id,
      revisor,
      aprobar: aprobar,
      motivoDecision: decision,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(resultado.mensaje),
        backgroundColor: resultado.exito
            ? null
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final todas = [...ctrl.justificacion.justificaciones]
      ..sort((a, b) => b.fechaSolicitud.compareTo(a.fechaSolicitud));
    final pendientes = todas.where(
      (j) => j.estado == EstadoJustificacion.pendiente,
    );
    final filtradas = _filtrar(todas);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.fact_check_outlined,
              texto: 'Revisa las justificaciones presentadas. La aprobación descuenta la inasistencia del acumulado del alumno y la decisión se notifica de inmediato.',
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: 'Solicitudes de justificación',
              subtitulo: '${pendientes.length} pendientes de revisión',
              hijo: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final opcion in const [
                    'Pendientes',
                    'Aprobadas',
                    'Rechazadas',
                    'Todas',
                  ])
                    ChoiceChip(
                      label: Text(opcion),
                      selected: _filtro == opcion,
                      onSelected: (_) => setState(() => _filtro = opcion),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (filtradas.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.inbox_outlined,
                    titulo: 'No hay solicitudes en esta bandeja',
                    mensaje: switch (_filtro) {
                      'Pendientes' =>
                        'Todas las justificaciones fueron revisadas.',
                      'Aprobadas' => 'Aún no se aprobaron justificaciones.',
                      'Rechazadas' => 'Aún no se rechazaron justificaciones.',
                      _ => 'No existen justificaciones registradas.',
                    },
                  ),
                ),
              )
            else
              for (final justificacion in filtradas) ...[
                _TarjetaGestion(
                  justificacion: justificacion,
                  ctrl: ctrl,
                  onAprobar: () => _resolver(justificacion, true),
                  onRechazar: () => _resolver(justificacion, false),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _TarjetaGestion extends StatelessWidget {
  final Justificacion justificacion;
  final Controladores ctrl;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;

  const _TarjetaGestion({
    required this.justificacion,
    required this.ctrl,
    required this.onAprobar,
    required this.onRechazar,
  });

  @override
  Widget build(BuildContext context) {
    final alumno = ctrl.personas.usuarioPorId(justificacion.usuarioId);
    final bloque = ctrl.academico.bloquePorId(justificacion.bloqueId);
    final seccion = bloque == null
        ? null
        : ctrl.academico.seccionDeBloque(bloque);
    final curso = bloque == null
        ? 'Curso'
        : ctrl.academico.nombreCursoDe(bloque);
    final revisor = justificacion.resueltoPor == null
        ? null
        : ctrl.personas.usuarioPorId(justificacion.resueltoPor!);
    final pendiente = justificacion.estado == EstadoJustificacion.pendiente;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(child: Text(alumno?.iniciales ?? '?')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alumno?.nombres ?? 'Usuario',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${alumno?.codigo ?? ''} · ${alumno?.correo ?? ''}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                EstadoJustificacionChip(estado: justificacion.estado),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$curso · Sección ${seccion?.nombre ?? '-'}',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              'Sesión del ${fechaCorta(justificacion.fecha)} · Solicitada el ${fechaHoraCorta(justificacion.fechaSolicitud)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                justificacion.motivo,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (justificacion.adjunto != null) ...[
              const SizedBox(height: 10),
              _CertificadoAdjunto(archivo: justificacion.adjunto!),
            ],
            if (justificacion.motivoDecision != null &&
                justificacion.motivoDecision!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Decisión: ${justificacion.motivoDecision}${revisor == null ? '' : ' — ${revisor.nombres}'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (pendiente) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: onRechazar,
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar'),
                  ),
                  FilledButton.icon(
                    onPressed: onAprobar,
                    icon: const Icon(Icons.check),
                    label: const Text('Aprobar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogoDecision extends StatefulWidget {
  final bool aprobar;

  const _DialogoDecision({required this.aprobar});

  @override
  State<_DialogoDecision> createState() => _DialogoDecisionState();
}

class _DialogoDecisionState extends State<_DialogoDecision> {
  final TextEditingController _motivo = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!widget.aprobar && _motivo.text.trim().isEmpty) {
      setState(() => _error = 'Indica el motivo del rechazo.');
      return;
    }
    Navigator.pop(context, _motivo.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.aprobar ? 'Aprobar justificación' : 'Rechazar justificación',
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.aprobar
                  ? 'La inasistencia dejará de computarse en el acumulado del alumno.'
                  : 'La inasistencia se mantendrá en el acumulado del alumno.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _motivo,
              maxLines: 2,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: widget.aprobar
                    ? 'Comentario (opcional)'
                    : 'Motivo del rechazo',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: widget.aprobar
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
          onPressed: _confirmar,
          child: Text(widget.aprobar ? 'Aprobar' : 'Rechazar'),
        ),
      ],
    );
  }
}

/// Foto del certificado que el alumno envió desde el celular.
class _CertificadoAdjunto extends StatelessWidget {
  const _CertificadoAdjunto({required this.archivo});

  final String archivo;

  void _ampliar(BuildContext context, Uint8List bytes) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            InteractiveViewer(
              maxScale: 5,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return FutureBuilder<Uint8List?>(
      future: FotosJustificaciones.instancia.leer(archivo),
      builder: (context, datos) {
        final bytes = datos.data;
        if (datos.connectionState != ConnectionState.done) {
          return const SizedBox(height: 90);
        }
        if (bytes == null) {
          return Text(
            'La foto del certificado no está disponible en esta PC.',
            style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 12.5),
          );
        }
        return Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _ampliar(context, bytes),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  bytes,
                  width: 120,
                  height: 90,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Certificado adjunto',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  TextButton.icon(
                    onPressed: () => _ampliar(context, bytes),
                    icon: const Icon(Icons.zoom_in, size: 18),
                    label: const Text('Ver en grande'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
