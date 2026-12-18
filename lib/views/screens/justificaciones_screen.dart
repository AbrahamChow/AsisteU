import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

class JustificacionesPage extends StatelessWidget {
  const JustificacionesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Justificaciones de inasistencia')),
      body: const JustificacionesScreen(),
    );
  }
}

class JustificacionesScreen extends StatefulWidget {
  const JustificacionesScreen({super.key});

  @override
  State<JustificacionesScreen> createState() => _JustificacionesScreenState();
}

class _JustificacionesScreenState extends State<JustificacionesScreen> {
  Future<void> _nueva() async {
    final ctrl = Controladores.of(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return;
    final resultado = await showDialog<ResultadoOperacion>(
      context: context,
      builder: (_) => _FormularioJustificacion(ctrl: ctrl, usuario: usuario),
    );
    if (!mounted || resultado == null) return;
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
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final justificaciones = ctrl.justificacion.justificacionesDe(usuario.id);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.receipt_long_outlined,
              texto: 'Sustenta una ausencia para que no se compute como inasistencia injustificada. Secretaría Académica revisa, aprueba o rechaza la solicitud.',
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _nueva,
              icon: const Icon(Icons.post_add_outlined),
              label: const Text('Nueva justificación'),
            ),
            const SizedBox(height: 14),
            if (justificaciones.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.fact_check_outlined,
                    titulo: 'Sin justificaciones registradas',
                    mensaje: 'Cuando faltes a una sesión, podrás sustentar la ausencia desde esta pantalla.',
                  ),
                ),
              )
            else
              for (final justificacion in justificaciones) ...[
                _TarjetaJustificacion(justificacion: justificacion, ctrl: ctrl),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _TarjetaJustificacion extends StatelessWidget {
  final Justificacion justificacion;
  final Controladores ctrl;

  const _TarjetaJustificacion({
    required this.justificacion,
    required this.ctrl,
  });

  @override
  Widget build(BuildContext context) {
    final bloque = ctrl.academico.bloquePorId(justificacion.bloqueId);
    final curso = bloque == null
        ? 'Curso'
        : ctrl.academico.nombreCursoDe(bloque);
    final seccion = bloque == null
        ? null
        : ctrl.academico.seccionDeBloque(bloque);
    final revisor = justificacion.resueltoPor == null
        ? null
        : ctrl.personas.usuarioPorId(justificacion.resueltoPor!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        curso,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Sección ${seccion?.nombre ?? '-'} · Sesión del ${fechaCorta(justificacion.fecha)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                EstadoJustificacionChip(estado: justificacion.estado),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              justificacion.motivo,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (justificacion.motivoDecision != null &&
                justificacion.motivoDecision!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorEstadoJustificacion(justificacion.estado)
                      .withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Decisión: ${justificacion.motivoDecision}${revisor == null ? '' : ' — ${revisor.nombres}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Solicitada el ${fechaHoraCorta(justificacion.fechaSolicitud)}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _FormularioJustificacion extends StatefulWidget {
  final Controladores ctrl;
  final Usuario usuario;

  const _FormularioJustificacion({required this.ctrl, required this.usuario});

  @override
  State<_FormularioJustificacion> createState() =>
      _FormularioJustificacionState();
}

class _FormularioJustificacionState extends State<_FormularioJustificacion> {
  late final List<AusenciaJustificable> _candidatas;
  final TextEditingController _motivo = TextEditingController();
  AusenciaJustificable? _seleccionada;
  String? _error;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _candidatas = widget.ctrl.justificacion.ausenciasJustificables(
      widget.usuario,
    );
    _seleccionada = _candidatas.isEmpty ? null : _candidatas.first;
  }

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final ausencia = _seleccionada;
    if (ausencia == null) return;
    if (_motivo.text.trim().length < 10) {
      setState(() => _error = 'Describe el motivo con al menos 10 caracteres.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    final resultado = await widget.ctrl.justificacion.crearJustificacion(
      widget.usuario,
      ausencia,
      _motivo.text,
    );
    if (!mounted) return;
    Navigator.pop(context, resultado);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva justificación'),
      content: SizedBox(
        width: 520,
        child: _candidatas.isEmpty
            ? Text(
                'No tienes ausencias recientes pendientes de justificar. Si necesitas corregir un registro, contacta a Secretaría Académica.',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<AusenciaJustificable>(
                      initialValue: _seleccionada,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Sesión a justificar',
                        prefixIcon: Icon(Icons.event_busy_outlined),
                      ),
                      items: [
                        for (final ausencia in _candidatas)
                          DropdownMenuItem(
                            value: ausencia,
                            child: Text(
                              '${ausencia.curso.nombre} · ${fechaCorta(ausencia.fecha)} · ${ausencia.bloque.horaInicio}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (valor) =>
                          setState(() => _seleccionada = valor),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _motivo,
                      maxLines: 3,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: const InputDecoration(
                        labelText: 'Motivo y sustento',
                        hintText: 'Describe la razón de la ausencia y el documento que la respalda.',
                        alignLabelWithHint: true,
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
                    const SizedBox(height: 10),
                    Text(
                      'La solicitud quedará pendiente hasta que Secretaría Académica la apruebe o rechace.',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        if (_candidatas.isNotEmpty)
          FilledButton(
            onPressed: _enviando ? null : _enviar,
            child: _enviando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Enviar solicitud'),
          ),
      ],
    );
  }
}
