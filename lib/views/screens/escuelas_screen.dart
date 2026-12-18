import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

/// Carreras profesionales (escuelas) de la institución.
class EscuelasScreen extends StatelessWidget {
  const EscuelasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    if (ctrl.auth.usuarioActual?.rol != Rol.admin) {
      return const ListaVacia(
        icono: Icons.lock_outline,
        titulo: 'Acceso restringido',
        mensaje: 'Solo el administrador puede gestionar carreras.',
      );
    }
    final carreras = [
      ...ctrl.academico.escuelas,
    ]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    final esquema = Theme.of(context).colorScheme;
    final sinFiliales = ctrl.academico.sedes.isEmpty;

    return CuerpoPagina(
      hijos: [
        Row(
          children: [
            Expanded(
              child: Text(
                carreras.isEmpty
                    ? ''
                    : '${carreras.length} ${carreras.length == 1 ? 'carrera' : 'carreras'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            FilledButton.icon(
              onPressed: sinFiliales ? null : () => _abrir(context, ctrl),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar carrera'),
            ),
          ],
        ),
        if (carreras.isEmpty)
          EstadoVacio(
            icono: Icons.account_tree_outlined,
            titulo: sinFiliales
                ? 'Primero agrega una filial'
                : 'Todavía no hay carreras',
            mensaje: sinFiliales
                ? 'Cada carrera pertenece a una filial. Créala en la pestaña Filiales.'
                : 'Agrega las carreras profesionales. Luego podrás crear sus cursos.',
            textoAccion: sinFiliales ? null : 'Agregar carrera',
            onAccion: sinFiliales ? null : () => _abrir(context, ctrl),
          )
        else
          TablaDatos(
            columnas: const [
              ColumnaTabla('Carrera', flex: 4),
              ColumnaTabla('Filial', flex: 2),
              ColumnaTabla('Cursos', flex: 1, numerica: true),
              ColumnaTabla('Alumnos', flex: 1, numerica: true),
              ColumnaTabla('Estado', flex: 1),
            ],
            filas: [
              for (final e in carreras)
                FilaTabla(onTap: () => _abrir(context, ctrl, escuela: e), [
                  CeldaTexto(e.nombre, fuerte: true),
                  CeldaTexto(
                    ctrl.academico.nombreSede(e.sedeId).isEmpty
                        ? '—'
                        : ctrl.academico.nombreSede(e.sedeId),
                  ),
                  CeldaTexto(
                    '${ctrl.academico.cursos.where((c) => c.escuela == e.nombre).length}',
                  ),
                  CeldaTexto(
                    '${ctrl.personas.alumnos.where((u) => u.escuela == e.nombre).length}',
                  ),
                  CeldaTexto(
                    e.activa ? 'Activa' : 'Inactiva',
                    color: e.activa ? null : esquema.onSurfaceVariant,
                  ),
                ]),
            ],
          ),
      ],
    );
  }

  Future<void> _abrir(
    BuildContext context,
    Controladores ctrl, {
    Escuela? escuela,
  }) async {
    final resultado = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoEscuela(ctrl: ctrl, inicial: escuela),
    );
    if (resultado == null || !context.mounted) return;
    avisar(context, resultado);
  }
}

class _DialogoEscuela extends StatefulWidget {
  const _DialogoEscuela({required this.ctrl, this.inicial});

  final Controladores ctrl;
  final Escuela? inicial;

  @override
  State<_DialogoEscuela> createState() => _DialogoEscuelaState();
}

class _DialogoEscuelaState extends State<_DialogoEscuela> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: widget.inicial?.nombre ?? '',
  );
  late String _sedeId =
      widget.inicial?.sedeId ??
      (widget.ctrl.academico.sedes.length == 1
          ? widget.ctrl.academico.sedes.first.id
          : '');
  late bool _activa = widget.inicial?.activa ?? true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await widget.ctrl.academico.guardarEscuela(
      id: widget.inicial?.id,
      nombre: _nombre.text,
      sedeId: _sedeId,
      activa: _activa,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _guardando = false;
      });
      return;
    }
    Navigator.of(
      context,
    ).pop(widget.inicial == null ? 'Carrera agregada.' : 'Cambios guardados.');
  }

  Future<void> _eliminar() async {
    final escuela = widget.inicial!;
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar "${escuela.nombre}"',
      mensaje:
          'Solo se puede eliminar si no tiene alumnos, personal ni cursos.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!ok) return;
    final error = await widget.ctrl.academico.eliminarEscuela(escuela.id);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop('Carrera eliminada.');
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final sedes = widget.ctrl.academico.sedes;
    return AlertDialog(
      title: Text(
        widget.inicial == null ? 'Agregar carrera' : 'Editar carrera',
      ),
      scrollable: true,
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Campo(
                etiqueta: 'Nombre de la carrera',
                obligatorio: true,
                child: TextFormField(
                  controller: _nombre,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Ingeniería de Sistemas',
                  ),
                  onFieldSubmitted: (_) => _guardar(),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Escribe el nombre'
                      : null,
                ),
              ),
              const SizedBox(height: AppEspacio.base),
              Campo(
                etiqueta: 'Filial',
                obligatorio: true,
                child: DropdownButtonFormField<String>(
                  initialValue: _sedeId.isEmpty ? null : _sedeId,
                  isExpanded: true,
                  hint: const Text('Elegir'),
                  items: [
                    for (final s in sedes)
                      DropdownMenuItem(value: s.id, child: Text(s.nombre)),
                  ],
                  onChanged: _guardando
                      ? null
                      : (v) => setState(() => _sedeId = v ?? ''),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Elige la filial' : null,
                ),
              ),
              if (widget.inicial != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activa'),
                  value: _activa,
                  onChanged: _guardando
                      ? null
                      : (v) => setState(() => _activa = v),
                ),
              if (_error != null) ...[
                const SizedBox(height: AppEspacio.md),
                BannerNota(
                  icono: Icons.error_outline,
                  texto: _error!,
                  color: esquema.error,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (widget.inicial != null)
          TextButton(
            onPressed: _guardando ? null : _eliminar,
            style: TextButton.styleFrom(foregroundColor: esquema.error),
            child: const Text('Eliminar'),
          ),
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
