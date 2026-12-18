import 'package:flutter/material.dart';

import '../../../core/helpers.dart';
import '../../../core/theme.dart';
import '../../../controllers/controladores.dart';
import '../../widgets.dart';
import '../escuelas_screen.dart';
import '../sedes_screen.dart';
import 'cursos_tab.dart';
import 'personas_tab.dart';
import 'semestres_dialog.dart';

/// Módulo de gestión académica: Personal, Alumnos, Filiales, Carreras y
/// Cursos por carrera, todo organizado según el semestre vigente.
class AcademicoScreen extends StatelessWidget {
  const AcademicoScreen({super.key});

  static const _pestanas = [
    (Icons.badge_outlined, 'Personal'),
    (Icons.school_outlined, 'Alumnos'),
    (Icons.location_city_outlined, 'Filiales'),
    (Icons.account_tree_outlined, 'Carreras'),
    (Icons.menu_book_outlined, 'Cursos'),
  ];

  static const _contenido = [
    PersonasTab(alumnos: false),
    PersonasTab(alumnos: true),
    SedesScreen(),
    EscuelasScreen(),
    CursosTab(),
  ];

  @override
  Widget build(BuildContext context) {
    final amplio = MediaQuery.sizeOf(context).width >= 1000;
    return DefaultTabController(
      length: _pestanas.length,
      child: amplio ? const _VistaAmplia() : _vistaCompacta(context),
    );
  }

  Widget _vistaCompacta(BuildContext context) {
    return Column(
      children: [
        const _BarraSemestre(),
        const _PrimerosPasos(),
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Align(
            alignment: Alignment.centerLeft,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: AppEspacio.sm),
              labelPadding: const EdgeInsets.symmetric(
                horizontal: AppEspacio.base,
              ),
              tabs: [
                for (final (_, texto) in _pestanas)
                  Tab(height: 44, text: texto),
              ],
            ),
          ),
        ),
        const Expanded(child: TabBarView(children: _contenido)),
      ],
    );
  }
}

/// PC: semestre y submenú a la izquierda; la sección elegida en una tarjeta.
class _VistaAmplia extends StatelessWidget {
  const _VistaAmplia();

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return ColoredBox(
      color: const Color(0xFFF4F6F8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: 230,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _TarjetaSemestre(),
                    SizedBox(height: 14),
                    _SubMenu(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                children: [
                  const _PrimerosPasos(conMargen: false),
                  Expanded(
                    child: Material(
                      color: Colors.white,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: esquema.outlineVariant),
                      ),
                      child: const TabBarView(
                        children: AcademicoScreen._contenido,
                      ),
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

class _TarjetaSemestre extends StatelessWidget {
  const _TarjetaSemestre();

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final periodo = ctrl.academico.periodoVigente;
    final programados = ctrl.academico.seccionesDelPeriodo.length;
    final esquema = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: esquema.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Semestre activo', style: t.bodySmall),
          const SizedBox(height: 2),
          Text(
            periodo.codigo,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Del ${fechaCorta(periodo.inicio)} al ${fechaCorta(periodo.fin)}\n'
            '$programados ${programados == 1 ? 'curso con horario' : 'cursos con horario'}',
            style: t.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => mostrarSemestres(context),
              icon: const Icon(Icons.event_note_outlined, size: 17),
              label: const Text('Cambiar semestre'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubMenu extends StatelessWidget {
  const _SubMenu();

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final control = DefaultTabController.of(context);
    final esquema = Theme.of(context).colorScheme;
    final cantidades = [
      ctrl.personas.personal.length,
      ctrl.personas.alumnos.length,
      ctrl.academico.sedes.length,
      ctrl.academico.escuelas.length,
      ctrl.academico.cursos.length,
    ];
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: esquema.outlineVariant),
      ),
      child: AnimatedBuilder(
        animation: control,
        builder: (context, _) => Column(
          children: [
            for (var i = 0; i < AcademicoScreen._pestanas.length; i++)
              _ItemSubMenu(
                icono: AcademicoScreen._pestanas[i].$1,
                texto: AcademicoScreen._pestanas[i].$2,
                cantidad: cantidades[i],
                activo: control.index == i,
                onTap: () => control.animateTo(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _ItemSubMenu extends StatelessWidget {
  const _ItemSubMenu({
    required this.icono,
    required this.texto,
    required this.cantidad,
    required this.activo,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final int cantidad;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final color = activo ? esquema.primary : esquema.onSurfaceVariant;
    return Material(
      color: activo ? esquema.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Icon(icono, size: 19, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                decoration: BoxDecoration(
                  color: activo ? Colors.white : esquema.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$cantidad',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarraSemestre extends StatelessWidget {
  const _BarraSemestre();

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final periodo = ctrl.academico.periodoVigente;
    final programados = ctrl.academico.seccionesDelPeriodo.length;
    return LayoutBuilder(
      builder: (context, c) {
        final lateral = c.maxWidth >= 1100 ? AppEspacio.xl : AppEspacio.base;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            lateral,
            AppEspacio.lg,
            lateral,
            AppEspacio.sm,
          ),
          child: EncabezadoModulo(
            icono: Icons.event_note_outlined,
            titulo: 'Semestre ${periodo.codigo}',
            descripcion:
                'Del ${fechaCorta(periodo.inicio)} al ${fechaCorta(periodo.fin)}  ·  '
                '$programados ${programados == 1 ? 'curso con horario' : 'cursos con horario'}',
            acciones: [
              OutlinedButton(
                onPressed: () => mostrarSemestres(context),
                child: const Text('Cambiar semestre'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Guía de configuración inicial: aparece mientras falte algún paso.
class _PrimerosPasos extends StatelessWidget {
  const _PrimerosPasos({this.conMargen = true});

  /// Sin margen lateral cuando va dentro de la columna de contenido (PC).
  final bool conMargen;

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final pasos = [
      ('Crea una filial', ctrl.academico.sedes.isNotEmpty, 2),
      ('Crea una carrera', ctrl.academico.escuelas.isNotEmpty, 3),
      ('Agrega a los docentes', ctrl.personas.docentes.isNotEmpty, 0),
      ('Agrega a los alumnos', ctrl.personas.alumnos.isNotEmpty, 1),
      (
        'Crea los cursos con su horario',
        ctrl.academico.seccionesDelPeriodo.isNotEmpty,
        4,
      ),
    ];
    if (pasos.every((p) => p.$2)) return const SizedBox.shrink();
    final siguiente = pasos.indexWhere((p) => !p.$2);
    final t = Theme.of(context).textTheme;
    final esquema = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        final lateral = !conMargen
            ? 0.0
            : c.maxWidth >= 1100
            ? AppEspacio.xl
            : AppEspacio.base;
        return Container(
          width: double.infinity,
          margin: EdgeInsets.fromLTRB(
            lateral,
            AppEspacio.sm,
            lateral,
            AppEspacio.md,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppEspacio.base,
            vertical: AppEspacio.md,
          ),
          decoration: BoxDecoration(
            color: esquema.surfaceContainerLow,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: esquema.outlineVariant),
          ),
          child: Wrap(
            spacing: AppEspacio.lg,
            runSpacing: AppEspacio.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Para empezar', style: t.titleSmall),
              for (var i = 0; i < pasos.length; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () =>
                      DefaultTabController.of(context).animateTo(pasos[i].$3),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        pasos[i].$2
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: AppColores.exito,
                              )
                            : Text(
                                '${i + 1}.',
                                style: t.labelLarge?.copyWith(
                                  color: i == siguiente
                                      ? esquema.primary
                                      : esquema.onSurfaceVariant,
                                ),
                              ),
                        const SizedBox(width: 6),
                        Text(
                          pasos[i].$1,
                          style: t.bodyMedium?.copyWith(
                            color: pasos[i].$2
                                ? esquema.onSurfaceVariant
                                : i == siguiente
                                ? esquema.primary
                                : esquema.onSurface,
                            fontWeight: i == siguiente ? FontWeight.w600 : null,
                            decoration: pasos[i].$2
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
