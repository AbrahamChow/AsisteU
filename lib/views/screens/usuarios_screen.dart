import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

enum VistaUsuarios { todos, alumnos, personal }

class UsuariosScreen extends StatefulWidget {
  final VistaUsuarios vista;

  const UsuariosScreen({super.key, this.vista = VistaUsuarios.todos});

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  final TextEditingController _busqueda = TextEditingController();
  String _filtro = '';

  List<Rol> get _roles => switch (widget.vista) {
    VistaUsuarios.todos => Rol.values,
    VistaUsuarios.alumnos => const [Rol.alumno],
    VistaUsuarios.personal => const [
      Rol.docente,
      Rol.administrativo,
      Rol.director,
      Rol.seguridad,
      Rol.admin,
    ],
  };

  String get _titulo => switch (widget.vista) {
    VistaUsuarios.todos => 'Cuentas',
    VistaUsuarios.alumnos => 'Alumnos',
    VistaUsuarios.personal => 'Personal',
  };

  String get _etiquetaCrear => switch (widget.vista) {
    VistaUsuarios.todos => 'Crear usuario',
    VistaUsuarios.alumnos => 'Nuevo alumno',
    VistaUsuarios.personal => 'Nuevo personal',
  };

  String get _unidad => switch (widget.vista) {
    VistaUsuarios.todos => 'usuarios',
    VistaUsuarios.alumnos => 'alumnos',
    VistaUsuarios.personal => 'personas',
  };

  String get _banner => switch (widget.vista) {
    VistaUsuarios.todos =>
      'Como administrador del sistema puedes crear cuentas y asignar roles. '
          'Solo las cuentas con acceso pueden iniciar sesión. Los registros iniciales '
          'de alumnos y docentes aparecen sin acceso hasta que lo habilites.',
    VistaUsuarios.alumnos =>
      'Gestiona los registros de alumnos, su escuela profesional, su acceso al '
          'sistema y sus credenciales. Los alumnos sin acceso no pueden iniciar sesión.',
    VistaUsuarios.personal =>
      'Gestiona al personal de la institución: docentes, administrativos, '
          'dirección, seguridad y administradores del sistema. Solo las cuentas '
          'con acceso pueden iniciar sesión.',
  };

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _crear(Controladores ctrl) async {
    final creado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoUsuario(ctrl: ctrl, rolesPermitidos: _roles),
    );
    if (creado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Usuario creado con acceso al sistema.')),
    );
  }

  Future<void> _editar(Controladores ctrl, Usuario usuario) async {
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoUsuario(
        ctrl: ctrl,
        rolesPermitidos: _roles,
        inicial: usuario,
      ),
    );
    if (guardado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Datos del usuario actualizados.')),
    );
  }

  Future<void> _darAcceso(Controladores ctrl, Usuario usuario) async {
    final habilitado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoPassword(
        titulo: 'Dar acceso a ${usuario.nombres}',
        descripcion: 'Podrá iniciar sesión con su DNI, código o correo y esta contraseña.',
        etiqueta: 'Contraseña de acceso',
        accion: 'Habilitar acceso',
        alGuardar: (password) =>
            ctrl.personas.habilitarAcceso(usuario.id, password),
      ),
    );
    if (habilitado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Acceso habilitado para ${usuario.nombres}.')),
    );
  }

  Future<void> _cambiarPassword(Controladores ctrl, Usuario usuario) async {
    final cambiado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoPassword(
        titulo: 'Cambiar contraseña',
        descripcion: 'Nueva contraseña para ${usuario.nombres}.',
        etiqueta: 'Nueva contraseña',
        accion: 'Actualizar',
        alGuardar: (password) =>
            ctrl.personas.cambiarPassword(usuario.id, password),
      ),
    );
    if (cambiado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Contraseña actualizada para ${usuario.nombres}.'),
      ),
    );
  }

  Future<void> _quitarAcceso(Controladores ctrl, Usuario usuario) async {
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Quitar acceso',
      mensaje:
          '${usuario.nombres} ya no podrá iniciar sesión en AsisteU. Sus registros se conservan.',
      confirmar: 'Quitar acceso',
      peligroso: true,
    );
    if (!confirmado) return;
    await ctrl.personas.quitarAcceso(usuario.id);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final actual = ctrl.auth.usuarioActual;
    if (actual == null || actual.rol != Rol.admin) {
      return const ListaVacia(
        icono: Icons.lock_outline,
        titulo: 'Acceso restringido',
        mensaje: 'Solo el administrador del sistema puede gestionar usuarios y credenciales.',
      );
    }

    final usuarios =
        ctrl.personas.usuarios.where((u) => _roles.contains(u.rol)).toList()
          ..sort((a, b) {
            final porRol = a.rol.index.compareTo(b.rol.index);
            return porRol != 0
                ? porRol
                : a.nombres.toLowerCase().compareTo(b.nombres.toLowerCase());
          });
    final texto = _filtro.trim().toLowerCase();
    final visibles = texto.isEmpty
        ? usuarios
        : usuarios
              .where(
                (u) =>
                    u.nombres.toLowerCase().contains(texto) ||
                    u.dni.toLowerCase().contains(texto) ||
                    u.codigo.toLowerCase().contains(texto) ||
                    u.correo.toLowerCase().contains(texto) ||
                    u.escuela.toLowerCase().contains(texto) ||
                    u.rol.etiqueta.toLowerCase().contains(texto),
              )
              .toList();
    final conAcceso = usuarios.where((u) => u.acceso).length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.admin_panel_settings_outlined,
              texto: _banner,
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: _titulo,
              subtitulo: '${usuarios.length} $_unidad · $conAcceso con acceso',
              accion: FilledButton.icon(
                onPressed: () => _crear(ctrl),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(_etiquetaCrear),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              ),
              hijo: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _busqueda,
                    onChanged: (valor) => setState(() => _filtro = valor),
                    decoration: const InputDecoration(
                      labelText: 'Buscar por nombre, DNI, código o correo',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (visibles.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'No se encontraron usuarios con ese criterio.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    )
                  else
                    for (var i = 0; i < visibles.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _FilaUsuario(
                        usuario: visibles[i],
                        esActual: visibles[i].id == actual.id,
                        onEditar: () => _editar(ctrl, visibles[i]),
                        onDarAcceso: () => _darAcceso(ctrl, visibles[i]),
                        onQuitarAcceso: () => _quitarAcceso(ctrl, visibles[i]),
                        onCambiarPassword: () =>
                            _cambiarPassword(ctrl, visibles[i]),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaUsuario extends StatelessWidget {
  const _FilaUsuario({
    required this.usuario,
    required this.esActual,
    required this.onEditar,
    required this.onDarAcceso,
    required this.onQuitarAcceso,
    required this.onCambiarPassword,
  });

  final Usuario usuario;
  final bool esActual;
  final VoidCallback onEditar;
  final VoidCallback onDarAcceso;
  final VoidCallback onQuitarAcceso;
  final VoidCallback onCambiarPassword;

  @override
  Widget build(BuildContext context) {
    final colorAcceso = usuario.acceso
        ? const Color(0xFF2E7D32)
        : const Color(0xFF8A5B00);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: CircleAvatar(child: Icon(usuario.rol.icono)),
      title: Text(usuario.nombres),
      subtitle: Text(
        '${usuario.rol.etiqueta} · DNI ${usuario.dni} · ${usuario.codigo}\n'
        '${usuario.correo} · ${usuario.escuela}',
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: colorAcceso.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              usuario.acceso ? 'Con acceso' : 'Sin acceso',
              style: TextStyle(
                color: colorAcceso,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (esActual)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                'Tu cuenta',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            )
          else
            PopupMenuButton<String>(
              tooltip: 'Acciones',
              onSelected: (valor) {
                if (valor == 'editar') {
                  onEditar();
                } else if (valor == 'acceso') {
                  if (usuario.acceso) {
                    onQuitarAcceso();
                  } else {
                    onDarAcceso();
                  }
                } else if (valor == 'password') {
                  onCambiarPassword();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'editar',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Editar datos'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'acceso',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        usuario.acceso
                            ? Icons.lock_outline
                            : Icons.lock_open_outlined,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Text(usuario.acceso ? 'Quitar acceso' : 'Dar acceso'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'password',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.password_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Cambiar contraseña'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DialogoUsuario extends StatefulWidget {
  const _DialogoUsuario({
    required this.ctrl,
    required this.rolesPermitidos,
    this.inicial,
  });

  final Controladores ctrl;
  final List<Rol> rolesPermitidos;
  final Usuario? inicial;

  @override
  State<_DialogoUsuario> createState() => _DialogoUsuarioState();
}

class _DialogoUsuarioState extends State<_DialogoUsuario> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nombres;
  late final TextEditingController _dni;
  late final TextEditingController _correo;
  late final TextEditingController _codigo;
  late final TextEditingController _password;
  late Rol _rol;
  late String _escuela;
  bool _verPassword = false;
  bool _guardando = false;
  String? _error;

  bool get _esEdicion => widget.inicial != null;

  bool get _esCuentaPropia =>
      widget.inicial != null &&
      widget.inicial!.id == widget.ctrl.auth.usuarioActual?.id;

  @override
  void initState() {
    super.initState();
    final inicial = widget.inicial;
    _nombres = TextEditingController(text: inicial?.nombres ?? '');
    _dni = TextEditingController(text: inicial?.dni ?? '');
    _correo = TextEditingController(text: inicial?.correo ?? '');
    _codigo = TextEditingController(text: inicial?.codigo ?? '');
    _password = TextEditingController();
    _rol = widget.rolesPermitidos.contains(inicial?.rol)
        ? inicial!.rol
        : widget.rolesPermitidos.first;
    final escuelas = widget.ctrl.academico.escuelas;
    _escuela =
        inicial?.escuela ??
        (escuelas.isEmpty ? 'General' : escuelas.first.nombre);
  }

  @override
  void dispose() {
    _nombres.dispose();
    _dni.dispose();
    _correo.dispose();
    _codigo.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _obligatorio(String? valor) =>
      valor == null || valor.trim().isEmpty ? 'Campo obligatorio' : null;

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = _esEdicion
        ? await widget.ctrl.personas.actualizarUsuario(
            id: widget.inicial!.id,
            dni: _dni.text,
            nombres: _nombres.text,
            correo: _correo.text,
            codigo: _codigo.text,
            rol: _rol,
            escuela: _escuela,
          )
        : await widget.ctrl.personas.crearUsuario(
            dni: _dni.text,
            nombres: _nombres.text,
            correo: _correo.text,
            codigo: _codigo.text,
            rol: _rol,
            password: _password.text,
            escuela: _escuela,
          );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _guardando = false;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final nombresEscuelas = <String>{
      for (final escuela in widget.ctrl.academico.escuelas) escuela.nombre,
      if (_escuela.isNotEmpty) _escuela,
    }.toList()..sort();
    return AlertDialog(
      title: Text(_esEdicion ? 'Editar usuario' : 'Crear usuario'),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nombres,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nombres completos',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: _obligatorio,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _dni,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'DNI'),
                      validator: _obligatorio,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _codigo,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Código de usuario',
                      ),
                      validator: _obligatorio,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _correo,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo institucional',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (valor) {
                  final correo = (valor ?? '').trim();
                  if (correo.isEmpty) return 'Campo obligatorio';
                  if (!correo.contains('@') || !correo.contains('.')) {
                    return 'Ingresa un correo válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              if (widget.rolesPermitidos.length > 1)
                DropdownButtonFormField<Rol>(
                  initialValue: _rol,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Rol',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  items: [
                    for (final rol in widget.rolesPermitidos)
                      DropdownMenuItem(value: rol, child: Text(rol.etiqueta)),
                  ],
                  onChanged: _guardando || _esCuentaPropia
                      ? null
                      : (valor) {
                          if (valor != null) setState(() => _rol = valor);
                        },
                )
              else
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Rol',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  child: Text(_rol.etiqueta),
                ),
              const SizedBox(height: 6),
              Text(
                _esCuentaPropia
                    ? 'No puedes cambiar tu propio rol.'
                    : descripcionRol(_rol),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: esquema.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _escuela,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Escuela profesional',
                  prefixIcon: Icon(Icons.apartment_outlined),
                ),
                items: [
                  for (final nombre in nombresEscuelas)
                    DropdownMenuItem(value: nombre, child: Text(nombre)),
                ],
                onChanged: _guardando
                    ? null
                    : (valor) {
                        if (valor != null) setState(() => _escuela = valor);
                      },
                validator: _obligatorio,
              ),
              if (!_esEdicion) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: !_verPassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _guardar(),
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    helperText: 'Mínimo 6 caracteres',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _verPassword ? 'Ocultar' : 'Mostrar',
                      icon: Icon(
                        _verPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _verPassword = !_verPassword),
                    ),
                  ),
                  validator: (valor) =>
                      (valor ?? '').length < 6 ? 'Mínimo 6 caracteres' : null,
                ),
              ] else ...[
                const SizedBox(height: 12),
                Text(
                  'Para cambiar la contraseña usa la opción del menú de la fila.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: esquema.onSurfaceVariant),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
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
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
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
              : Text(_esEdicion ? 'Guardar cambios' : 'Crear usuario'),
        ),
      ],
    );
  }
}

class _DialogoPassword extends StatefulWidget {
  const _DialogoPassword({
    required this.titulo,
    required this.descripcion,
    required this.etiqueta,
    required this.accion,
    required this.alGuardar,
  });

  final String titulo;
  final String descripcion;
  final String etiqueta;
  final String accion;
  final Future<String?> Function(String password) alGuardar;

  @override
  State<_DialogoPassword> createState() => _DialogoPasswordState();
}

class _DialogoPasswordState extends State<_DialogoPassword> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _verPassword = false;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await widget.alGuardar(_password.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _guardando = false;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.titulo),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.descripcion,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                autofocus: true,
                obscureText: !_verPassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _guardar(),
                decoration: InputDecoration(
                  labelText: widget.etiqueta,
                  helperText: 'Mínimo 6 caracteres',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _verPassword ? 'Ocultar' : 'Mostrar',
                    icon: Icon(
                      _verPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _verPassword = !_verPassword),
                  ),
                ),
                validator: (valor) =>
                    (valor ?? '').length < 6 ? 'Mínimo 6 caracteres' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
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
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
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
              : Text(widget.accion),
        ),
      ],
    );
  }
}
