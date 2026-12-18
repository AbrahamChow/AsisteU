import 'package:flutter/material.dart';

import '../../../core/helpers.dart';
import '../../../core/theme.dart';
import '../../../controllers/controladores.dart';
import '../../../models/models.dart';
import '../../widgets.dart';

Future<void> mostrarSemestres(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _DialogoSemestres(),
);

class _DialogoSemestres extends StatelessWidget {
  const _DialogoSemestres();

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final lista = ctrl.academico.periodosOrdenados;
    return AlertDialog(
      title: const Text('Semestres académicos'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BannerNota(
              icono: Icons.lightbulb_outline,
              texto:
                  'Al activar un semestre nuevo, los cursos aparecen en blanco: '
                  'asigna su horario, docente y alumnos. Los semestres anteriores '
                  'conservan su historial de asistencia.',
            ),
            const SizedBox(height: AppEspacio.md),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: lista.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppEspacio.sm),
                itemBuilder: (context, i) =>
                    _FilaSemestre(periodo: lista[i], ctrl: ctrl),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        FilledButton.icon(
          onPressed: () => _editar(context, ctrl, null),
          icon: const Icon(Icons.add),
          label: Text(
            'Nuevo semestre (${ctrl.academico.siguientePeriodoSugerido})',
          ),
        ),
      ],
    );
  }
}

class _FilaSemestre extends StatelessWidget {
  const _FilaSemestre({required this.periodo, required this.ctrl});

  final Periodo periodo;
  final Controladores ctrl;

  @override
  Widget build(BuildContext context) {
    final vigente = periodo.codigo == ctrl.academico.periodoActual;
    final cursos = ctrl.academico.secciones
        .where((s) => s.periodo == periodo.codigo)
        .map((s) => s.cursoId)
        .toSet()
        .length;
    return TarjetaItem(
      inicio: CircleAvatar(
        backgroundColor: vigente
            ? AppColores.exito.withValues(alpha: 0.14)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          vigente ? Icons.event_available : Icons.history,
          color: vigente ? AppColores.exito : null,
        ),
      ),
      titulo: periodo.codigo,
      subtitulo:
          '${fechaCorta(periodo.inicio)} – ${fechaCorta(periodo.fin)} · '
          '$cursos ${cursos == 1 ? 'curso' : 'cursos'}',
      etiquetas: [
        if (vigente)
          const Etiqueta(
            'Vigente',
            color: AppColores.exito,
            icono: Icons.check,
          ),
      ],
      fin: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!vigente)
            TextButton(
              onPressed: () => _activar(context, ctrl, periodo),
              child: const Text('Activar'),
            ),
          PopupMenuButton<String>(
            tooltip: 'Acciones',
            onSelected: (v) async {
              if (v == 'editar') {
                await _editar(context, ctrl, periodo);
              } else {
                final error = await ctrl.academico.eliminarPeriodo(
                  periodo.codigo,
                );
                if (context.mounted) {
                  avisar(
                    context,
                    error ?? 'Semestre eliminado.',
                    error: error != null,
                  );
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'editar',
                child: Text('Editar fechas'),
              ),
              if (!vigente)
                const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _activar(
  BuildContext context,
  Controladores ctrl,
  Periodo periodo,
) async {
  final ok = await confirmarAccion(
    context,
    titulo: 'Activar ${periodo.codigo}',
    mensaje:
        'El kiosco, los horarios y los paneles pasarán a trabajar con el '
        'semestre ${periodo.codigo}. El semestre ${ctrl.academico.periodoActual} queda '
        'guardado como historial.',
    confirmar: 'Activar semestre',
  );
  if (!ok) return;
  await ctrl.academico.cambiarPeriodo(periodo.codigo);
  if (context.mounted) avisar(context, 'Semestre ${periodo.codigo} activado.');
}

Future<void> _editar(
  BuildContext context,
  Controladores ctrl,
  Periodo? periodo,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _FormSemestre(ctrl: ctrl, inicial: periodo),
  );
}

class _FormSemestre extends StatefulWidget {
  const _FormSemestre({required this.ctrl, this.inicial});

  final Controladores ctrl;
  final Periodo? inicial;

  @override
  State<_FormSemestre> createState() => _FormSemestreState();
}

class _FormSemestreState extends State<_FormSemestre> {
  late final Periodo _base =
      widget.inicial ??
      widget.ctrl.academico.periodoSugerido(
        widget.ctrl.academico.siguientePeriodoSugerido,
      );
  late final TextEditingController _codigo = TextEditingController(
    text: _base.codigo,
  );
  late DateTime _inicio = _base.inicio;
  late DateTime _fin = _base.fin;
  bool _activar = false;
  String? _error;
  bool _guardando = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _elegir(bool inicio) async {
    final valor = await showDatePicker(
      context: context,
      initialDate: inicio ? _inicio : _fin,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (valor == null) return;
    setState(() => inicio ? _inicio = valor : _fin = valor);
  }

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await widget.ctrl.academico.guardarPeriodo(
      codigoAnterior: widget.inicial?.codigo,
      codigo: _codigo.text,
      inicio: _inicio,
      fin: _fin,
      activar: _activar,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _guardando = false;
      });
      return;
    }
    Navigator.pop(context);
    avisar(
      context,
      _activar
          ? 'Semestre ${_codigo.text.toUpperCase()} creado y activado.'
          : 'Semestre guardado.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = widget.inicial == null;
    return AlertDialog(
      title: Text(
        nuevo ? 'Nuevo semestre' : 'Editar ${widget.inicial!.codigo}',
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _codigo,
              decoration: const InputDecoration(
                labelText: 'Código',
                hintText: '2027-I',
                prefixIcon: Icon(Icons.tag),
              ),
            ),
            const SizedBox(height: AppEspacio.md),
            Row(
              children: [
                Expanded(
                  child: _CampoFecha(
                    etiqueta: 'Inicio de clases',
                    fecha: _inicio,
                    onTap: () => _elegir(true),
                  ),
                ),
                const SizedBox(width: AppEspacio.md),
                Expanded(
                  child: _CampoFecha(
                    etiqueta: 'Fin de clases',
                    fecha: _fin,
                    onTap: () => _elegir(false),
                  ),
                ),
              ],
            ),
            if (nuevo)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _activar,
                onChanged: (v) => setState(() => _activar = v),
                title: const Text('Activarlo como semestre vigente'),
                subtitle: const Text(
                  'Los cursos quedarán en blanco para programarlos.',
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: AppEspacio.sm),
              BannerNota(
                icono: Icons.error_outline,
                texto: _error!,
                color: Theme.of(context).colorScheme.error,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(nuevo ? 'Crear semestre' : 'Guardar'),
        ),
      ],
    );
  }
}

class _CampoFecha extends StatelessWidget {
  const _CampoFecha({
    required this.etiqueta,
    required this.fecha,
    required this.onTap,
  });

  final String etiqueta;
  final DateTime fecha;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: etiqueta,
          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(fechaCorta(fecha)),
      ),
    );
  }
}
