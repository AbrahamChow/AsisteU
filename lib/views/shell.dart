import 'package:flutter/material.dart';

import '../controllers/controladores.dart';
import '../models/models.dart';
import 'screens/academico/academico_screen.dart';
import 'screens/configurar_horarios_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/gestion_justificaciones_screen.dart';
import 'screens/horario_screen.dart';
import 'screens/inasistencias_screen.dart';
import 'screens/marcar_asistencia_screen.dart';
import 'screens/notificaciones_screen.dart';
import 'screens/reportes_screen.dart';
import 'screens/seguridad_screen.dart';
import 'screens/usuarios_screen.dart';
import 'widgets.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  /// Sección que debe abrirse al entrar (la elige el menú de inicio, por
  /// ejemplo "Reportes"). Se consume una sola vez.
  static String? seccionPendiente;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _Destino {
  final String titulo;
  final IconData icono;
  final IconData iconoActivo;
  final Widget cuerpo;

  const _Destino(this.titulo, this.icono, this.iconoActivo, this.cuerpo);
}

class _AppShellState extends State<AppShell> {
  int _indice = 0;

  /// Pantallas ya abiertas: se construyen al visitarlas y luego conservan
  /// su estado.
  final Set<int> _visitados = {};

  List<_Destino> _destinos(Rol rol) => switch (rol) {
    Rol.admin => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Gestión académica',
        Icons.account_tree_outlined,
        Icons.account_tree,
        AcademicoScreen(),
      ),
      _Destino(
        'Usuarios',
        Icons.manage_accounts_outlined,
        Icons.manage_accounts,
        UsuariosScreen(),
      ),
      _Destino(
        'Justificaciones',
        Icons.fact_check_outlined,
        Icons.fact_check,
        GestionJustificacionesScreen(),
      ),
      _Destino(
        'Horarios y aulas',
        Icons.edit_calendar_outlined,
        Icons.edit_calendar,
        ConfigurarHorariosScreen(),
      ),
      _Destino(
        'Reportes',
        Icons.bar_chart_outlined,
        Icons.bar_chart,
        ReportesScreen(),
      ),
      _Destino(
        'Ingresos y visitantes',
        Icons.badge_outlined,
        Icons.badge,
        RegistroIngresosScreen(),
      ),
    ],
    Rol.alumno => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Marcar asistencia',
        Icons.fingerprint,
        Icons.fingerprint,
        MarcarAsistenciaScreen(),
      ),
      _Destino(
        'Mi horario',
        Icons.calendar_month_outlined,
        Icons.calendar_month,
        HorarioScreen(),
      ),
      _Destino(
        'Inasistencias',
        Icons.assessment_outlined,
        Icons.assessment,
        InasistenciasScreen(),
      ),
    ],
    Rol.docente => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Marcar asistencia',
        Icons.fingerprint,
        Icons.fingerprint,
        MarcarAsistenciaScreen(),
      ),
      _Destino(
        'Mi horario',
        Icons.calendar_month_outlined,
        Icons.calendar_month,
        HorarioScreen(),
      ),
      _Destino(
        'Reportes',
        Icons.bar_chart_outlined,
        Icons.bar_chart,
        ReportesScreen(),
      ),
    ],
    Rol.administrativo => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Justificaciones',
        Icons.fact_check_outlined,
        Icons.fact_check,
        GestionJustificacionesScreen(),
      ),
      _Destino(
        'Horarios y aulas',
        Icons.edit_calendar_outlined,
        Icons.edit_calendar,
        ConfigurarHorariosScreen(),
      ),
      _Destino(
        'Reportes',
        Icons.bar_chart_outlined,
        Icons.bar_chart,
        ReportesScreen(),
      ),
      _Destino(
        'Ingresos y visitantes',
        Icons.badge_outlined,
        Icons.badge,
        RegistroIngresosScreen(),
      ),
    ],
    Rol.director => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Reportes',
        Icons.bar_chart_outlined,
        Icons.bar_chart,
        ReportesScreen(),
      ),
      _Destino(
        'Ingresos y visitantes',
        Icons.badge_outlined,
        Icons.badge,
        RegistroIngresosScreen(),
      ),
    ],
    Rol.seguridad => const [
      _Destino('Inicio', Icons.home_outlined, Icons.home, DashboardScreen()),
      _Destino(
        'Puesto de control',
        Icons.qr_code_scanner,
        Icons.qr_code_scanner,
        PuestoControlScreen(),
      ),
      _Destino(
        'Visitantes',
        Icons.how_to_reg_outlined,
        Icons.how_to_reg,
        RegistroVisitantesScreen(),
      ),
      _Destino(
        'Registros',
        Icons.history,
        Icons.history,
        RegistroIngresosScreen(),
      ),
    ],
  };

  void _abrirNotificaciones() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificacionesPage()));
  }

  Future<void> _cerrarSesion() async {
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Cerrar sesión',
      mensaje: '¿Deseas salir de AsisteU? Los datos registrados quedan guardados en este dispositivo.',
      confirmar: 'Cerrar sesión',
    );
    if (!confirmado || !mounted) return;
    Controladores.of(context).auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final destinos = _destinos(usuario.rol);
    final pendiente = AppShell.seccionPendiente;
    if (pendiente != null) {
      AppShell.seccionPendiente = null;
      final i = destinos.indexWhere((d) => d.titulo == pendiente);
      if (i >= 0) _indice = i;
    }
    final indice = _indice.clamp(0, destinos.length - 1);
    final noLeidas = ctrl.notificacion.notificacionesNoLeidas(usuario.id);

    final appBar = AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(destinos[indice].titulo),
          Text(
            '${usuario.nombres} · ${usuario.rol.etiquetaCorta}',
            style: Theme.of(context).textTheme.labelSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      actions: [
        Badge(
          isLabelVisible: noLeidas > 0,
          label: Text(noLeidas > 9 ? '9+' : '$noLeidas'),
          child: IconButton(
            tooltip: 'Notificaciones',
            onPressed: _abrirNotificaciones,
            icon: const Icon(Icons.notifications_outlined),
          ),
        ),
        IconButton(
          tooltip: 'Cerrar sesión',
          onPressed: _cerrarSesion,
          icon: const Icon(Icons.logout),
        ),
        const SizedBox(width: 4),
      ],
    );

    _visitados.add(indice);
    final cuerpo = IndexedStack(
      index: indice,
      children: [
        for (var i = 0; i < destinos.length; i++)
          _visitados.contains(i) ? destinos[i].cuerpo : const SizedBox.shrink(),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth >= 900;
        if (ancho) {
          return Scaffold(
            body: Row(
              children: [
                _BarraLateral(
                  destinos: destinos,
                  indice: indice,
                  usuario: usuario,
                  onSeleccion: (valor) => setState(() => _indice = valor),
                  onCerrarSesion: _cerrarSesion,
                ),
                Expanded(
                  child: Column(
                    children: [
                      _BarraSuperior(
                        titulo: destinos[indice].titulo,
                        noLeidas: noLeidas,
                        onNotificaciones: _abrirNotificaciones,
                      ),
                      Expanded(child: cuerpo),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          appBar: appBar,
          body: cuerpo,
          bottomNavigationBar: NavigationBar(
            selectedIndex: indice,
            onDestinationSelected: (valor) => setState(() => _indice = valor),
            destinations: [
              for (final destino in destinos)
                NavigationDestination(
                  icon: Icon(destino.icono),
                  selectedIcon: Icon(destino.iconoActivo),
                  label: destino.titulo,
                ),
            ],
          ),
        );
      },
    );
  }
}

const _azulMenu = Color(0xFF082A56);
const _oro = Color(0xFFF2B705);
const _textoMenu = Color(0xFFC9D6E3);
const _textoMenuTenue = Color(0xFF7F93A8);
const _lineaMenu = Color(0xFF1E3E66);

/// Barra lateral azul institucional (PC): marca, menú del rol y usuario.
class _BarraLateral extends StatelessWidget {
  const _BarraLateral({
    required this.destinos,
    required this.indice,
    required this.usuario,
    required this.onSeleccion,
    required this.onCerrarSesion,
  });

  final List<_Destino> destinos;
  final int indice;
  final Usuario usuario;
  final ValueChanged<int> onSeleccion;
  final VoidCallback onCerrarSesion;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      color: _azulMenu,
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.asset(
                        'assets/logo/asisteu_mark.png',
                        height: 24,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'AsisteU',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Text(
                  'MENÚ',
                  style: TextStyle(
                    color: _textoMenuTenue,
                    fontSize: 11,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < destinos.length; i++)
                      _ItemMenu(
                        destino: destinos[i],
                        activo: i == indice,
                        onTap: () => onSeleccion(i),
                      ),
                  ],
                ),
              ),
              const Divider(color: _lineaMenu, height: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: _oro,
                    child: Text(
                      usuario.iniciales,
                      style: const TextStyle(
                        color: Color(0xFF3A2600),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          usuario.nombres,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          usuario.rol.etiqueta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textoMenu,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar sesión',
                    onPressed: onCerrarSesion,
                    icon: const Icon(Icons.logout, size: 19),
                    color: _textoMenu,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    required this.destino,
    required this.activo,
    required this.onTap,
  });

  final _Destino destino;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = activo ? Colors.white : _textoMenu;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Material(
          color: activo
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.transparent,
          child: InkWell(
            onTap: onTap,
            hoverColor: Colors.white.withValues(alpha: 0.06),
            child: Stack(
              children: [
                if (activo)
                  const Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: SizedBox(width: 3, child: ColoredBox(color: _oro)),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        activo ? destino.iconoActivo : destino.icono,
                        size: 20,
                        color: color,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          destino.titulo,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontSize: 14,
                            fontWeight: activo
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra superior blanca del área de contenido (PC).
class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({
    required this.titulo,
    required this.noLeidas,
    required this.onNotificaciones,
  });

  final String titulo;
  final int noLeidas;
  final VoidCallback onNotificaciones;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Container(
      height: 64,
      padding: const EdgeInsets.only(left: 28, right: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: esquema.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          Badge(
            isLabelVisible: noLeidas > 0,
            label: Text(noLeidas > 9 ? '9+' : '$noLeidas'),
            child: IconButton(
              tooltip: 'Notificaciones',
              onPressed: onNotificaciones,
              icon: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
    );
  }
}
