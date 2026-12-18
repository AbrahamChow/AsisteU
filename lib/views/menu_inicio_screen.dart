import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/helpers.dart';
import 'iconos_menu.dart';
import 'kiosco_screen.dart';
import 'login_screen.dart';
import 'conexion_movil.dart';
import 'restablecer_exposicion.dart';
import 'visitante_screen.dart';

const _barra = Color(0xFF0B1B33);
const _oro = Color(0xFFF2B705);

/// Pantalla de inicio: cuatro paneles de color a pantalla completa, como en
/// una máquina de autoservicio. Se toca todo el panel para entrar.
/// Asistencia y Visitante no encienden la cámara hasta que se eligen.
class MenuInicioScreen extends StatefulWidget {
  const MenuInicioScreen({super.key});

  @override
  State<MenuInicioScreen> createState() => _MenuInicioScreenState();
}

class _MenuInicioScreenState extends State<MenuInicioScreen> {
  final _hora = DateFormat('HH:mm');
  final _fecha = DateFormat("EEEE d 'de' MMMM", 'es');
  late Timer _reloj;
  DateTime _ahora = DateTime.now();

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _ahora = DateTime.now());
    });
  }

  @override
  void dispose() {
    _reloj.cancel();
    super.dispose();
  }

  void _abrirKiosco() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const KioscoScreen()));
  }

  void _abrirVisitante() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const VisitanteScreen()));
  }

  void _ingresar(String? seccion) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            LoginScreen(seccionInicial: seccion, textoVolver: 'Volver al menú'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paneles = [
      _Panel(
        letra: 'A',
        fondo: _oro,
        texto: const Color(0xFF2A1E00),
        suave: const Color(0xFF6B4E00),
        icono: IconoMenu.kiosco,
        acentoIcono: Colors.white,
        titulo: 'Asistencia',
        descripcion: 'Alumnos y docentes marcan su asistencia con el rostro.',
        requisito: 'Sin cuenta',
        conCandado: false,
        onTap: _abrirKiosco,
      ),
      _Panel(
        letra: 'B',
        fondo: const Color(0xFFE4572E),
        texto: Colors.white,
        suave: const Color(0xFFFFD3C4),
        icono: IconoMenu.visitante,
        acentoIcono: _oro,
        titulo: 'Visitante',
        descripcion:
            'Registra tu ingreso con una foto y tus datos, o tu salida.',
        requisito: 'Sin cuenta',
        conCandado: false,
        onTap: _abrirVisitante,
      ),
      _Panel(
        letra: 'C',
        fondo: const Color(0xFF12715A),
        texto: Colors.white,
        suave: const Color(0xFFA8DCCB),
        icono: IconoMenu.reportes,
        acentoIcono: _oro,
        titulo: 'Reportes',
        descripcion: 'Asistencia por curso, inasistencias y exportación.',
        requisito: 'Con cuenta',
        conCandado: true,
        onTap: () => _ingresar('Reportes'),
      ),
      _Panel(
        letra: 'D',
        fondo: const Color(0xFF0B4DA2),
        texto: Colors.white,
        suave: const Color(0xFFB5CCEB),
        icono: IconoMenu.administracion,
        acentoIcono: _oro,
        titulo: 'Administración',
        descripcion: 'Cursos, horarios, personal, alumnos y rostros.',
        requisito: 'Con cuenta',
        conCandado: true,
        onTap: () => _ingresar(null),
      ),
    ];

    return Scaffold(
      backgroundColor: _barra,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final amplio = c.maxWidth >= 900;
            return Column(
              children: [
                _BarraSuperior(
                  hora: _hora.format(_ahora),
                  fecha: capitalizar(_fecha.format(_ahora)),
                  compacta: !amplio,
                  onRestablecer: () => restablecerParaExponer(context),
                ),
                Expanded(
                  child: Flex(
                    direction: amplio ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < paneles.length; i++)
                        Expanded(
                          flex: i == 0 ? 5 : 4,
                          child: _PanelMenu(panel: paneles[i], amplio: amplio),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Panel {
  const _Panel({
    required this.letra,
    required this.fondo,
    required this.texto,
    required this.suave,
    required this.icono,
    required this.acentoIcono,
    required this.titulo,
    required this.descripcion,
    required this.requisito,
    required this.conCandado,
    required this.onTap,
  });

  final String letra;
  final Color fondo;
  final Color texto;
  final Color suave;
  final IconoMenu icono;
  final Color acentoIcono;
  final String titulo;
  final String descripcion;
  final String requisito;
  final bool conCandado;
  final VoidCallback onTap;
}

class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({
    required this.hora,
    required this.fecha,
    required this.compacta,
    required this.onRestablecer,
  });

  final String hora;
  final String fecha;
  final bool compacta;

  /// Solo para la exposición: deja el sistema sin actividad ni rostros.
  final VoidCallback onRestablecer;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compacta ? 60 : 76,
      color: _barra,
      padding: EdgeInsets.symmetric(horizontal: compacta ? 18 : 40),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Image.asset(
              'assets/logo/asisteu_mark.png',
              height: compacta ? 22 : 26,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'AsisteU',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'App del alumno',
            onPressed: () => mostrarConexionMovil(context),
            color: Colors.white.withValues(alpha: 0.7),
            icon: const Icon(Icons.phone_android),
          ),
          IconButton(
            onPressed: onRestablecer,
            color: Colors.white.withValues(alpha: 0.7),
            icon: const Icon(Icons.warning_amber_rounded),
          ),
          SizedBox(width: compacta ? 8 : 20),
          Text(
            hora,
            style: TextStyle(
              color: Colors.white,
              fontSize: compacta ? 20 : 26,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (!compacta) ...[
            const SizedBox(width: 12),
            Text(
              fecha,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Un panel de color a sangre; todo el panel es el botón.
class _PanelMenu extends StatefulWidget {
  const _PanelMenu({required this.panel, required this.amplio});

  final _Panel panel;
  final bool amplio;

  @override
  State<_PanelMenu> createState() => _PanelMenuState();
}

class _PanelMenuState extends State<_PanelMenu> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.panel;
    final amplio = widget.amplio;
    return Semantics(
      button: true,
      label: '${p.titulo}. ${p.requisito}.',
      child: Material(
        color: p.fondo,
        child: InkWell(
          onTap: p.onTap,
          onHover: (v) => setState(() => _encima = v),
          splashColor: Colors.white.withValues(alpha: 0.12),
          highlightColor: Colors.black.withValues(alpha: 0.06),
          hoverColor: Colors.black.withValues(alpha: 0.05),
          child: Padding(
            padding: amplio
                ? const EdgeInsets.fromLTRB(40, 44, 40, 44)
                : const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: amplio ? _vertical(p) : _horizontal(p),
          ),
        ),
      ),
    );
  }

  /// PC: letra arriba, ícono grande al medio y el texto abajo.
  Widget _vertical(_Panel p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              p.letra,
              style: TextStyle(
                color: p.suave,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: _encima ? 1 : 0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 160),
                offset: _encima ? Offset.zero : const Offset(-0.3, 0),
                child: Icon(Icons.arrow_forward, color: p.texto, size: 30),
              ),
            ),
          ],
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconoDibujado(
              icono: p.icono,
              color: p.texto,
              acento: p.acentoIcono,
              tamano: 140,
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            p.titulo,
            maxLines: 1,
            style: TextStyle(
              color: p.texto,
              fontSize: 58,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -2,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          // Alto fijo de dos líneas: así los títulos quedan alineados entre
          // paneles aunque una descripción sea más corta.
          child: SizedBox(
            height: 17 * 1.4 * 2,
            child: Text(
              p.descripcion,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.suave, fontSize: 17, height: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 22),
        _Requisito(panel: p),
      ],
    );
  }

  /// Pantallas angostas: ícono a la izquierda y texto a la derecha.
  Widget _horizontal(_Panel p) {
    return Row(
      children: [
        IconoDibujado(
          icono: p.icono,
          color: p.texto,
          acento: p.acentoIcono,
          tamano: 72,
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  p.titulo,
                  maxLines: 1,
                  style: TextStyle(
                    color: p.texto,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                p.descripcion,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.suave, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              _Requisito(panel: p),
            ],
          ),
        ),
        Icon(Icons.arrow_forward, color: p.texto),
      ],
    );
  }
}

class _Requisito extends StatelessWidget {
  const _Requisito({required this.panel});

  final _Panel panel;

  @override
  Widget build(BuildContext context) {
    final p = panel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.suave, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.conCandado) ...[
            Icon(Icons.lock_outline, size: 14, color: p.suave),
            const SizedBox(width: 6),
          ],
          Text(
            p.requisito,
            style: TextStyle(
              color: p.suave,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
