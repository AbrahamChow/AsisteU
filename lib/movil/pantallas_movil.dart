// App del alumno (Android): pantallas.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import 'cliente_api.dart';
import 'modelos_movil.dart';

const _dias = [
  '',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

String _mayuscula(String texto) =>
    texto.isEmpty ? texto : texto[0].toUpperCase() + texto.substring(1);

String _fechaLarga(DateTime fecha) =>
    _mayuscula(DateFormat("EEEE d 'de' MMMM", 'es').format(fecha));

void _avisar(BuildContext context, String mensaje, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null,
      ),
    );
}

void _irA(BuildContext context, Widget pantalla) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => pantalla),
    (_) => false,
  );
}

/// Cabecera azul con el logo, común a la conexión y al ingreso.
class _Marca extends StatelessWidget {
  const _Marca({required this.titulo, required this.detalle});

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Image.asset('assets/logo/asisteu_mark.png', height: 34),
        ),
        const SizedBox(height: 22),
        Text(
          titulo,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          detalle,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 15,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Fondo azul arriba y tarjeta blanca abajo.
class _Portada extends StatelessWidget {
  const _Portada({required this.marca, required this.contenido});

  final Widget marca;
  final Widget contenido;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.semilla,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                    child: marca,
                  ),
                  Container(
                    constraints: BoxConstraints(minHeight: c.maxHeight * 0.55),
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(26),
                      ),
                    ),
                    child: contenido,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- conexión

class PantallaConexion extends StatefulWidget {
  const PantallaConexion({super.key, required this.api});

  final ClienteApi api;

  @override
  State<PantallaConexion> createState() => _PantallaConexionState();
}

class _PantallaConexionState extends State<PantallaConexion> {
  late final _direccion = TextEditingController(
    text: widget.api.servidor ?? '',
  );
  bool _probando = false;
  String? _error;

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _conectar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _probando = true;
      _error = null;
    });
    try {
      await widget.api.conectar(_direccion.text);
      if (!mounted) return;
      _irA(context, PantallaIngreso(api: widget.api));
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _probando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return _Portada(
      marca: const _Marca(
        titulo: 'Conecta con tu universidad',
        detalle:
            'Escribe la dirección que muestra la PC de AsisteU (en el menú '
            'inicial, botón del celular).',
      ),
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _direccion,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _conectar(),
            style: const TextStyle(fontSize: 20, letterSpacing: 1),
            decoration: const InputDecoration(
              labelText: 'Dirección de la PC',
              hintText: 'Ej. 192.168.1.34',
              prefixIcon: Icon(Icons.computer_outlined),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(color: esquema.error, height: 1.4)),
          ],
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _probando ? null : _conectar,
            icon: _probando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi),
            label: Text(_probando ? 'Conectando…' : 'Conectar'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 18, color: esquema.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tu celular y la PC deben estar en la misma red Wi-Fi.',
                  style: TextStyle(
                    color: esquema.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- ingreso

class PantallaIngreso extends StatefulWidget {
  const PantallaIngreso({super.key, required this.api});

  final ClienteApi api;

  @override
  State<PantallaIngreso> createState() => _PantallaIngresoState();
}

class _PantallaIngresoState extends State<PantallaIngreso> {
  final _usuario = TextEditingController();
  final _clave = TextEditingController();
  bool _ver = false;
  bool _entrando = false;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    FocusScope.of(context).unfocus();
    if (_usuario.text.trim().isEmpty || _clave.text.isEmpty) {
      setState(() => _error = 'Escribe tu código y tu contraseña.');
      return;
    }
    setState(() {
      _entrando = true;
      _error = null;
    });
    try {
      await widget.api.ingresar(_usuario.text, _clave.text);
      if (!mounted) return;
      _irA(context, PantallaPrincipal(api: widget.api));
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return _Portada(
      marca: const _Marca(
        titulo: 'Hola',
        detalle:
            'Ingresa para ver tu asistencia, tu horario y tus '
            'justificaciones.',
      ),
      contenido: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _usuario,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              decoration: const InputDecoration(
                labelText: 'Código de alumno o DNI',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _clave,
              obscureText: !_ver,
              textInputAction: TextInputAction.go,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _ingresar(),
              decoration: InputDecoration(
                labelText: 'Contraseña',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _ver = !_ver),
                  icon: Icon(_ver ? Icons.visibility_off : Icons.visibility),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: TextStyle(color: esquema.error)),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _entrando ? null : _ingresar,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text(_entrando ? 'Ingresando…' : 'Ingresar'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                await widget.api.olvidarServidor();
                if (context.mounted) {
                  _irA(context, PantallaConexion(api: widget.api));
                }
              },
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text('Cambiar PC (${widget.api.servidor ?? '—'})'),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- principal

class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key, required this.api});

  final ClienteApi api;

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _pestana = 0;
  ResumenAlumno? _resumen;
  String? _error;
  bool _cargando = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final resumen = await widget.api.resumen();
      if (mounted) setState(() => _resumen = resumen);
    } on ErrorApi catch (e) {
      if (!mounted) return;
      if (e.sinSesion) {
        _avisar(context, e.mensaje);
        _irA(context, PantallaIngreso(api: widget.api));
        return;
      }
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _salir() async {
    await widget.api.salir();
    if (mounted) _irA(context, PantallaIngreso(api: widget.api));
  }

  Future<void> _justificar() async {
    final resumen = _resumen;
    if (resumen == null || resumen.ausencias.isEmpty) return;
    final enviado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            PantallaJustificar(api: widget.api, ausencias: resumen.ausencias),
      ),
    );
    if (enviado == null || !mounted) return;
    _avisar(context, enviado);
    setState(() => _pestana = 2);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final resumen = _resumen;
    final Widget cuerpo;
    if (resumen == null) {
      cuerpo = _error == null
          ? const Center(child: CircularProgressIndicator())
          : _SinConexion(mensaje: _error!, onReintentar: _cargar);
    } else {
      cuerpo = RefreshIndicator(
        onRefresh: _cargar,
        child: switch (_pestana) {
          0 => _VistaAsistencia(resumen: resumen),
          1 => _VistaHorario(resumen: resumen),
          _ => _VistaJustificaciones(
            resumen: resumen,
            onJustificar: _justificar,
          ),
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset('assets/logo/asisteu_mark.png', height: 26),
            const SizedBox(width: 10),
            const Text('AsisteU'),
          ],
        ),
        actions: [
          if (_cargando && resumen != null)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          PopupMenuButton<String>(
            onSelected: (opcion) {
              if (opcion == 'salir') _salir();
              if (opcion == 'actualizar') _cargar();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'actualizar', child: Text('Actualizar')),
              PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: cuerpo,
      floatingActionButton:
          _pestana == 2 && (resumen?.ausencias.isNotEmpty ?? false)
          ? FloatingActionButton.extended(
              onPressed: _justificar,
              icon: const Icon(Icons.edit_note),
              label: const Text('Justificar falta'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check),
            label: 'Asistencia',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Horario',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: (resumen?.ausencias.length ?? 0) > 0,
              label: Text('${resumen?.ausencias.length ?? 0}'),
              child: const Icon(Icons.description_outlined),
            ),
            selectedIcon: const Icon(Icons.description),
            label: 'Justificar',
          ),
        ],
      ),
    );
  }
}

class _SinConexion extends StatelessWidget {
  const _SinConexion({required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 52, color: esquema.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- vista asistencia

class _VistaAsistencia extends StatelessWidget {
  const _VistaAsistencia({required this.resumen});

  final ResumenAlumno resumen;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final total = resumen.total;
    final riesgo = resumen.enRiesgo;
    final nombre = resumen.nombre.split(' ').first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.semilla, Color(0xFF16386A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola, $nombre',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  resumen.carrera,
                  resumen.codigo,
                ].where((t) => t.isNotEmpty).join(' · '),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${total.porcentajeAsistencia.round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      height: 1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'de asistencia en el periodo ${resumen.periodo}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: total.porcentajeAsistencia / 100,
                  minHeight: 8,
                  color: AppTheme.oro,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _Dato(texto: '${total.asistidas} asistencias'),
                  _Dato(texto: '${total.justificadas} justificadas'),
                  _Dato(texto: '${total.inasistencias} faltas'),
                ],
              ),
            ],
          ),
        ),
        if (riesgo.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColores.peligro.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColores.peligro.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColores.peligro,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    riesgo.length == 1
                        ? 'Llegaste al 30 % de faltas en ${riesgo.first.curso}. '
                              'Si faltas más, podrías perder el curso.'
                        : 'Llegaste al 30 % de faltas en ${riesgo.length} '
                              'cursos. Si faltas más, podrías perderlos.',
                    style: const TextStyle(
                      color: AppColores.peligro,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'Por curso',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (resumen.cursos.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Aún no estás matriculado en cursos de este periodo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: esquema.onSurfaceVariant),
            ),
          )
        else
          for (final curso in resumen.cursos) _TarjetaCurso(curso: curso),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: TextStyle(
      color: Colors.white.withValues(alpha: 0.9),
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  );
}

class _TarjetaCurso extends StatelessWidget {
  const _TarjetaCurso({required this.curso});

  final AsistenciaCurso curso;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final color = curso.enRiesgo
        ? AppColores.peligro
        : curso.porcentajeInasistencia >= 20
        ? AppColores.aviso
        : AppColores.exito;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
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
                        curso.curso,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (curso.seccion.isNotEmpty)
                        Text(
                          'Sección ${curso.seccion}',
                          style: TextStyle(
                            color: esquema.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  curso.sesiones == 0
                      ? '—'
                      : '${curso.porcentajeAsistencia.round()}%',
                  style: TextStyle(
                    color: color,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: curso.sesiones == 0
                    ? 0
                    : curso.porcentajeAsistencia / 100,
                minHeight: 7,
                color: color,
                backgroundColor: esquema.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    curso.sesiones == 0
                        ? 'Todavía no hubo clases.'
                        : '${curso.asistidas} de ${curso.sesiones} clases · '
                              '${curso.inasistencias} '
                              '${curso.inasistencias == 1 ? 'falta' : 'faltas'}'
                              '${curso.justificadas > 0 ? ' · ${curso.justificadas} justificadas' : ''}',
                    style: TextStyle(
                      color: esquema.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (curso.enRiesgo)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColores.peligro.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'En riesgo',
                      style: TextStyle(
                        color: AppColores.peligro,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- vista horario

class _VistaHorario extends StatelessWidget {
  const _VistaHorario({required this.resumen});

  final ResumenAlumno resumen;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final hoy = resumen.horario.where((c) => c.hoy).toList();
    final dias = <int>{for (final c in resumen.horario) c.dia}.toList()..sort();
    final titulo = Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w700);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Hoy · ${_fechaLarga(DateTime.now())}', style: titulo),
        const SizedBox(height: 10),
        if (hoy.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    Icons.free_breakfast_outlined,
                    color: esquema.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Hoy no tienes clases.')),
                ],
              ),
            ),
          )
        else
          for (final clase in hoy) _TarjetaClase(clase: clase, destacada: true),
        const SizedBox(height: 20),
        Text('Semana', style: titulo),
        const SizedBox(height: 4),
        if (dias.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Aún no tienes clases programadas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: esquema.onSurfaceVariant),
            ),
          ),
        for (final dia in dias) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(
              _dias[dia.clamp(0, 7)],
              style: TextStyle(
                color: esquema.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final clase in resumen.horario.where((c) => c.dia == dia))
            _TarjetaClase(clase: clase),
        ],
      ],
    );
  }
}

class _TarjetaClase extends StatelessWidget {
  const _TarjetaClase({required this.clase, this.destacada = false});

  final ClaseHorario clase;
  final bool destacada;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: destacada ? esquema.primaryContainer.withValues(alpha: 0.5) : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 58,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clase.inicio,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    clase.fin,
                    style: TextStyle(
                      color: esquema.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 3,
              height: 44,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: destacada ? AppTheme.oro : esquema.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clase.seccion.isEmpty
                        ? clase.curso
                        : '${clase.curso} · ${clase.seccion}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 15,
                        color: esquema.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          clase.porConfirmar
                              ? '${clase.aula} (por confirmar)'
                              : clase.aula,
                          style: TextStyle(
                            color: clase.porConfirmar
                                ? AppColores.aviso
                                : esquema.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (clase.docente.isNotEmpty)
                    Text(
                      clase.docente,
                      style: TextStyle(
                        color: esquema.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------- vista justificaciones

class _VistaJustificaciones extends StatelessWidget {
  const _VistaJustificaciones({
    required this.resumen,
    required this.onJustificar,
  });

  final ResumenAlumno resumen;
  final VoidCallback onJustificar;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final pendientes = resumen.ausencias.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          color: pendientes > 0
              ? AppTheme.oro.withValues(alpha: 0.14)
              : esquema.surfaceContainerHighest.withValues(alpha: 0.5),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  pendientes > 0
                      ? Icons.event_busy_outlined
                      : Icons.check_circle_outline,
                  color: pendientes > 0 ? AppColores.aviso : AppColores.exito,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    pendientes == 0
                        ? 'No tienes faltas por justificar.'
                        : pendientes == 1
                        ? 'Tienes 1 falta que puedes justificar (últimos 30 días).'
                        : 'Tienes $pendientes faltas que puedes justificar '
                              '(últimos 30 días).',
                    style: const TextStyle(height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Mis solicitudes',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (resumen.justificaciones.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Aún no enviaste justificaciones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: esquema.onSurfaceVariant),
            ),
          )
        else
          for (final j in resumen.justificaciones) _TarjetaSolicitud(j: j),
      ],
    );
  }
}

class _TarjetaSolicitud extends StatelessWidget {
  const _TarjetaSolicitud({required this.j});

  final JustificacionAlumno j;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final (texto, color) = switch (j.estado) {
      EstadoSolicitud.pendiente => ('Pendiente', AppColores.aviso),
      EstadoSolicitud.aprobada => ('Aprobada', AppColores.exito),
      EstadoSolicitud.rechazada => ('Rechazada', AppColores.peligro),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    j.curso,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    texto,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Falta del ${_fechaLarga(j.fecha).toLowerCase()}',
              style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(j.motivo, style: const TextStyle(height: 1.4)),
            if (j.conFoto) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.photo_outlined, size: 16, color: esquema.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Con foto del certificado',
                    style: TextStyle(color: esquema.primary, fontSize: 13),
                  ),
                ],
              ),
            ],
            if (j.respuesta != null && j.respuesta!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: esquema.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Respuesta: ${j.respuesta}',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- justificar

class PantallaJustificar extends StatefulWidget {
  const PantallaJustificar({
    super.key,
    required this.api,
    required this.ausencias,
  });

  final ClienteApi api;
  final List<AusenciaPendiente> ausencias;

  @override
  State<PantallaJustificar> createState() => _PantallaJustificarState();
}

class _PantallaJustificarState extends State<PantallaJustificar> {
  late String _ausencia = widget.ausencias.first.id;
  final _motivo = TextEditingController();
  Uint8List? _foto;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto(ImageSource origen) async {
    try {
      final archivo = await ImagePicker().pickImage(
        source: origen,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 75,
      );
      if (archivo == null) return;
      final bytes = await archivo.readAsBytes();
      if (mounted) setState(() => _foto = bytes);
    } catch (_) {
      if (mounted) {
        _avisar(
          context,
          'No se pudo abrir la cámara o la galería.',
          error: true,
        );
      }
    }
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    if (_motivo.text.trim().length < 10) {
      setState(() => _error = 'Describe el motivo con al menos 10 caracteres.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final mensaje = await widget.api.justificar(
        ausenciaId: _ausencia,
        motivo: _motivo.text.trim(),
        foto: _foto,
      );
      if (mounted) Navigator.of(context).pop(mensaje);
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final titulo = Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: const Text('Justificar falta')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('¿Qué falta quieres justificar?', style: titulo),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _ausencia,
            onChanged: (valor) {
              if (valor != null) setState(() => _ausencia = valor);
            },
            child: Column(
              children: [
                for (final a in widget.ausencias)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: a.id == _ausencia
                        ? esquema.primaryContainer.withValues(alpha: 0.55)
                        : null,
                    child: RadioListTile<String>(
                      value: a.id,
                      title: Text(
                        a.curso,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${_fechaLarga(a.fecha)} · ${a.inicio}–${a.fin}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Motivo', style: titulo),
          const SizedBox(height: 8),
          TextField(
            controller: _motivo,
            minLines: 3,
            maxLines: 6,
            maxLength: 400,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Ej. Cita médica en el hospital regional.',
            ),
          ),
          const SizedBox(height: 8),
          Text('Certificado o constancia (opcional)', style: titulo),
          const SizedBox(height: 8),
          if (_foto != null)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _foto!,
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filled(
                    tooltip: 'Quitar foto',
                    onPressed: () => setState(() => _foto = null),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _elegirFoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Tomar foto'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _elegirFoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(color: esquema.error)),
          ],
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _enviando ? null : _enviar,
            icon: _enviando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(_enviando ? 'Enviando…' : 'Enviar a Secretaría'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }
}
