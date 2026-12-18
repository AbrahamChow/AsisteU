import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../core/fechas.dart';
import '../../models/models.dart';
import '../widgets.dart';

class ConfigurarHorariosScreen extends StatefulWidget {
  const ConfigurarHorariosScreen({super.key});

  @override
  State<ConfigurarHorariosScreen> createState() =>
      _ConfigurarHorariosScreenState();
}

class _ConfigurarHorariosScreenState extends State<ConfigurarHorariosScreen> {
  /// Carrera elegida; null muestra todas, agrupadas por carrera.
  String? _carrera;

  Future<void> _abrirDialogo(
    BuildContext context, {
    BloqueHorario? bloque,
  }) async {
    final ctrl = Controladores.of(context);
    final resultado = await showDialog<ResultadoOperacion>(
      context: context,
      builder: (_) => _DialogoBloque(ctrl: ctrl, bloque: bloque),
    );
    if (!context.mounted || resultado == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(resultado.mensaje),
        backgroundColor: resultado.exito
            ? null
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _eliminar(BuildContext context, BloqueHorario bloque) async {
    final ctrl = Controladores.of(context);
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Eliminar bloque horario',
      mensaje:
          '${ctrl.academico.nombreCursoDe(bloque)} · ${diasLargos[bloque.diaSemana]} ${bloque.horaInicio}–${bloque.horaFin}. Si el bloque ya tiene asistencias registradas no se eliminará, para conservar el historial.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!confirmado || !context.mounted) return;
    final resultado = await ctrl.academico.eliminarBloque(bloque.id);
    if (!context.mounted) return;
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
    final academico = ctrl.academico;
    final bloques = [...academico.bloquesDelPeriodo]
      ..sort((a, b) {
        final dia = a.diaSemana.compareTo(b.diaSemana);
        return dia != 0 ? dia : a.horaInicio.compareTo(b.horaInicio);
      });
    final porCarrera = <String, List<BloqueHorario>>{};
    for (final b in bloques) {
      final carrera = academico.carreraDeBloque(b);
      porCarrera.putIfAbsent(carrera, () => []).add(b);
    }
    final carreras = {
      for (final e in academico.escuelas)
        if (e.activa) e.nombre,
      ...porCarrera.keys.where((c) => c.isNotEmpty),
    }.toList()..sort();
    final elegida = carreras.contains(_carrera) ? _carrera : null;
    final esquema = Theme.of(context).colorScheme;

    Widget contenido;
    if (bloques.isEmpty) {
      contenido = const _SinBloques(
        mensaje: 'Agrega el primer bloque para el periodo académico.',
      );
    } else if (elegida != null) {
      final lista = porCarrera[elegida] ?? const <BloqueHorario>[];
      contenido = lista.isEmpty
          ? _SinBloques(mensaje: '$elegida aún no tiene bloques horarios.')
          : Column(children: _dias(context, ctrl, lista));
    } else {
      contenido = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final carrera in [
            ...carreras,
            if (porCarrera.containsKey('')) '',
          ])
            if (porCarrera[carrera]?.isNotEmpty ?? false) ...[
              _EncabezadoCarrera(
                nombre: carrera.isEmpty ? 'Sin carrera' : carrera,
                bloques: porCarrera[carrera]!.length,
              ),
              const SizedBox(height: 10),
              ..._dias(context, ctrl, porCarrera[carrera]!),
              const SizedBox(height: 10),
            ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        BannerNota(
          icono: Icons.edit_calendar_outlined,
          texto: 'Registra y actualiza los horarios académicos y la asignación de aulas. Marca un bloque como "aula por confirmar" para que el sistema muestre un destino probable al usuario.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Bloques horarios · Periodo ${academico.periodoEtiqueta}',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _abrirDialogo(context),
              icon: const Icon(Icons.add),
              label: const Text('Agregar bloque'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Organización por carrera.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Todas las carreras (${bloques.length})'),
              selected: elegida == null,
              showCheckmark: false,
              onSelected: (_) => setState(() => _carrera = null),
            ),
            for (final carrera in carreras)
              ChoiceChip(
                avatar: Icon(
                  Icons.school_outlined,
                  size: 16,
                  color: elegida == carrera
                      ? esquema.onSecondaryContainer
                      : esquema.onSurfaceVariant,
                ),
                label: Text('$carrera (${porCarrera[carrera]?.length ?? 0})'),
                selected: elegida == carrera,
                showCheckmark: false,
                onSelected: (_) => setState(() => _carrera = carrera),
              ),
          ],
        ),
        const SizedBox(height: 16),
        contenido,
      ],
    );
  }

  /// Tarjetas por día con los bloques de [lista] (ya ordenados).
  List<Widget> _dias(
    BuildContext context,
    Controladores ctrl,
    List<BloqueHorario> lista,
  ) {
    final dias = <int>{for (final b in lista) b.diaSemana}.toList()..sort();
    return [
      for (final dia in dias) ...[
        TarjetaSeccion(
          titulo: diasLargos[dia],
          hijo: Column(
            children: [
              for (final (i, bloque)
                  in lista.where((b) => b.diaSemana == dia).indexed) ...[
                if (i > 0) const Divider(height: 1),
                _BloqueAdminTile(
                  bloque: bloque,
                  ctrl: ctrl,
                  onEditar: () => _abrirDialogo(context, bloque: bloque),
                  onEliminar: () => _eliminar(context, bloque),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
    ];
  }
}

class _EncabezadoCarrera extends StatelessWidget {
  const _EncabezadoCarrera({required this.nombre, required this.bloques});

  final String nombre;
  final int bloques;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: esquema.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.school_outlined, color: esquema.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              nombre,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: esquema.onPrimaryContainer,
              ),
            ),
          ),
          Text(
            bloques == 1 ? '1 bloque' : '$bloques bloques',
            style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _SinBloques extends StatelessWidget {
  const _SinBloques({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ListaVacia(
          icono: Icons.event_busy_outlined,
          titulo: 'Sin bloques horarios',
          mensaje: mensaje,
        ),
      ),
    );
  }
}

class _BloqueAdminTile extends StatelessWidget {
  final BloqueHorario bloque;
  final Controladores ctrl;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  const _BloqueAdminTile({
    required this.bloque,
    required this.ctrl,
    required this.onEditar,
    required this.onEliminar,
  });

  @override
  Widget build(BuildContext context) {
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final docente = seccion == null
        ? null
        : ctrl.academico.docenteDeSeccion(seccion);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Text(
          bloque.horaInicio.substring(0, 2),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onPrimaryContainer,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      title: Text(
        '${curso?.nombre ?? 'Curso'} · Sección ${seccion?.nombre ?? '-'}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${rangoBloque(bloque)} · ${docente?.nombres ?? ''}'),
          const SizedBox(height: 2),
          Text(ubicacionAula(bloque)),
          if (bloque.aulaPorConfirmar) ...[
            const SizedBox(height: 6),
            const ChipSugerencia(),
          ],
        ],
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Editar aula',
            onPressed: onEditar,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Eliminar bloque',
            onPressed: onEliminar,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

class _DialogoBloque extends StatefulWidget {
  final Controladores ctrl;
  final BloqueHorario? bloque;

  const _DialogoBloque({required this.ctrl, this.bloque});

  @override
  State<_DialogoBloque> createState() => _DialogoBloqueState();
}

class _DialogoBloqueState extends State<_DialogoBloque> {
  late final TextEditingController _aula = TextEditingController(
    text: widget.bloque?.aula ?? '',
  );
  late final TextEditingController _pabellon = TextEditingController(
    text: widget.bloque?.pabellon ?? '',
  );
  late final TextEditingController _piso = TextEditingController(
    text: widget.bloque?.piso ?? '',
  );
  late bool _aulaPorConfirmar = widget.bloque?.aulaPorConfirmar ?? false;
  late Seccion? _seccion = widget.bloque == null
      ? (widget.ctrl.academico.seccionesDelPeriodo.isEmpty
            ? null
            : widget.ctrl.academico.seccionesDelPeriodo.first)
      : widget.ctrl.academico.seccionPorId(widget.bloque!.seccionId);
  late int _dia = widget.bloque?.diaSemana ?? 1;
  late TimeOfDay _inicio = _parseHora(widget.bloque?.horaInicio ?? '07:00');
  late TimeOfDay _fin = _parseHora(widget.bloque?.horaFin ?? '08:30');
  String? _error;
  bool _guardando = false;

  static TimeOfDay _parseHora(String hora) {
    final partes = hora.split(':');
    return TimeOfDay(hour: int.parse(partes[0]), minute: int.parse(partes[1]));
  }

  static String _formatear(TimeOfDay hora) =>
      '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _aula.dispose();
    _pabellon.dispose();
    _piso.dispose();
    super.dispose();
  }

  Future<void> _elegirHora({required bool inicio}) async {
    final seleccion = await showTimePicker(
      context: context,
      initialTime: inicio ? _inicio : _fin,
      helpText: inicio ? 'Hora de inicio' : 'Hora de fin',
    );
    if (seleccion == null) return;
    setState(() {
      if (inicio) {
        _inicio = seleccion;
      } else {
        _fin = seleccion;
      }
    });
  }

  Future<void> _guardar() async {
    if (_seccion == null) {
      setState(() => _error = 'Selecciona una sección.');
      return;
    }
    if (minutosDeHora(_formatear(_fin)) <= minutosDeHora(_formatear(_inicio))) {
      setState(
        () => _error = 'La hora de fin debe ser mayor que la hora de inicio.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    ResultadoOperacion resultado;
    if (widget.bloque == null) {
      resultado = await widget.ctrl.academico.agregarBloque(
        seccionId: _seccion!.id,
        diaSemana: _dia,
        horaInicio: _formatear(_inicio),
        horaFin: _formatear(_fin),
        aula: _aula.text,
        pabellon: _pabellon.text,
        piso: _piso.text,
        aulaPorConfirmar: _aulaPorConfirmar,
      );
    } else {
      resultado = await widget.ctrl.academico.actualizarBloque(
        widget.bloque!.copyWith(
          aula: _aula.text.trim(),
          pabellon: _pabellon.text.trim(),
          piso: _piso.text.trim(),
          aulaPorConfirmar: _aulaPorConfirmar,
        ),
      );
    }
    if (!mounted) return;
    if (!resultado.exito) {
      // Se queda en el formulario para corregir (p. ej. un cruce de horario).
      setState(() {
        _guardando = false;
        _error = resultado.mensaje;
      });
      return;
    }
    Navigator.pop(context, resultado);
  }

  @override
  Widget build(BuildContext context) {
    final esNuevo = widget.bloque == null;
    return AlertDialog(
      title: Text(esNuevo ? 'Agregar bloque horario' : 'Editar bloque horario'),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (esNuevo) ...[
                DropdownButtonFormField<Seccion>(
                  initialValue: _seccion,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Curso y sección',
                    prefixIcon: Icon(Icons.class_outlined),
                  ),
                  items: [
                    for (final seccion
                        in widget.ctrl.academico.seccionesDelPeriodo)
                      DropdownMenuItem(
                        value: seccion,
                        child: Text(
                          '${widget.ctrl.academico.cursoDeSeccion(seccion)?.nombre ?? 'Curso'} · Sección ${seccion.nombre}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (valor) => setState(() => _seccion = valor),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _dia,
                  decoration: const InputDecoration(
                    labelText: 'Día de la semana',
                    prefixIcon: Icon(Icons.today_outlined),
                  ),
                  items: [
                    for (var dia = 1; dia <= 6; dia++)
                      DropdownMenuItem(
                        value: dia,
                        child: Text(diasLargos[dia]),
                      ),
                  ],
                  onChanged: (valor) => setState(() => _dia = valor ?? 1),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _elegirHora(inicio: true),
                        icon: const Icon(Icons.schedule),
                        label: Text('Inicio ${_formatear(_inicio)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _elegirHora(inicio: false),
                        icon: const Icon(Icons.schedule_outlined),
                        label: Text('Fin ${_formatear(_fin)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else ...[
                Text(
                  '${widget.ctrl.academico.nombreCursoDe(widget.bloque!)} · ${diasLargos[widget.bloque!.diaSemana]} ${widget.bloque!.horaInicio}–${widget.bloque!.horaFin}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _aula,
                decoration: const InputDecoration(
                  labelText: 'Aula',
                  prefixIcon: Icon(Icons.meeting_room_outlined),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pabellon,
                      decoration: const InputDecoration(labelText: 'Pabellón'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _piso,
                      decoration: const InputDecoration(labelText: 'Piso'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aula por confirmar'),
                subtitle: const Text(
                  'El aula indicada se mostrará como destino probable (sugerencia).',
                ),
                value: _aulaPorConfirmar,
                onChanged: (valor) => setState(() => _aulaPorConfirmar = valor),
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(esNuevo ? 'Agregar' : 'Guardar cambios'),
        ),
      ],
    );
  }
}
