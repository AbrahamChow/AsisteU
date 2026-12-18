import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

/// Filiales (sedes) de la institución.
class SedesScreen extends StatelessWidget {
  const SedesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    if (ctrl.auth.usuarioActual?.rol != Rol.admin) {
      return const ListaVacia(
        icono: Icons.lock_outline,
        titulo: 'Acceso restringido',
        mensaje: 'Solo el administrador puede gestionar filiales.',
      );
    }
    final sedes = [
      ...ctrl.academico.sedes,
    ]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    final esquema = Theme.of(context).colorScheme;

    return CuerpoPagina(
      hijos: [
        Row(
          children: [
            Expanded(
              child: Text(
                sedes.isEmpty
                    ? ''
                    : '${sedes.length} ${sedes.length == 1 ? 'filial' : 'filiales'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            FilledButton.icon(
              onPressed: () => _abrir(context, ctrl),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar filial'),
            ),
          ],
        ),
        if (sedes.isEmpty)
          EstadoVacio(
            icono: Icons.location_city_outlined,
            titulo: 'Todavía no hay filiales',
            mensaje:
                'Una filial es un local de la universidad (por ejemplo, Sede Central). '
                'Las carreras se asignan a una filial.',
            textoAccion: 'Agregar filial',
            onAccion: () => _abrir(context, ctrl),
          )
        else
          TablaDatos(
            columnas: const [
              ColumnaTabla('Filial', flex: 3),
              ColumnaTabla('Dirección', flex: 4),
              ColumnaTabla('Carreras', flex: 1, numerica: true),
              ColumnaTabla('Estado', flex: 1),
            ],
            filas: [
              for (final s in sedes)
                FilaTabla(onTap: () => _abrir(context, ctrl, sede: s), [
                  CeldaTexto(s.nombre, fuerte: true),
                  CeldaTexto(s.direccion),
                  CeldaTexto(
                    '${ctrl.academico.escuelas.where((e) => e.sedeId == s.id).length}',
                  ),
                  CeldaTexto(
                    s.activa ? 'Activa' : 'Inactiva',
                    color: s.activa ? null : esquema.onSurfaceVariant,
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
    Sede? sede,
  }) async {
    final resultado = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoSede(ctrl: ctrl, inicial: sede),
    );
    if (resultado == null || !context.mounted) return;
    avisar(context, resultado);
  }
}

class _DialogoSede extends StatefulWidget {
  const _DialogoSede({required this.ctrl, this.inicial});

  final Controladores ctrl;
  final Sede? inicial;

  @override
  State<_DialogoSede> createState() => _DialogoSedeState();
}

class _DialogoSedeState extends State<_DialogoSede> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: widget.inicial?.nombre ?? '',
  );
  late final _direccion = TextEditingController(
    text: widget.inicial?.direccion ?? '',
  );
  late bool _activa = widget.inicial?.activa ?? true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await widget.ctrl.academico.guardarSede(
      id: widget.inicial?.id,
      nombre: _nombre.text,
      direccion: _direccion.text,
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
    ).pop(widget.inicial == null ? 'Filial agregada.' : 'Cambios guardados.');
  }

  Future<void> _eliminar() async {
    final sede = widget.inicial!;
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar "${sede.nombre}"',
      mensaje: 'Solo se puede eliminar si no tiene carreras.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!ok) return;
    final error = await widget.ctrl.academico.eliminarSede(sede.id);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop('Filial eliminada.');
  }

  String? _obligatorio(String? v) =>
      v == null || v.trim().isEmpty ? 'Completa este campo' : null;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.inicial == null ? 'Agregar filial' : 'Editar filial'),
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
                etiqueta: 'Nombre',
                obligatorio: true,
                child: TextFormField(
                  controller: _nombre,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Sede Central',
                  ),
                  validator: _obligatorio,
                ),
              ),
              const SizedBox(height: AppEspacio.base),
              Campo(
                etiqueta: 'Dirección',
                obligatorio: true,
                child: TextFormField(
                  controller: _direccion,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _guardar(),
                  validator: _obligatorio,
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
