import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

class ReportesScreen extends StatelessWidget {
  const ReportesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();

    final tabs = <({String titulo, Widget contenido})>[];
    if (usuario.rol == Rol.alumno) {
      tabs.add((
        titulo: 'Mi reporte',
        contenido: _ReportePersonal(usuario: usuario),
      ));
    }
    if (usuario.rol == Rol.docente) {
      tabs.add((
        titulo: 'Mis secciones',
        contenido: _ReportesSecciones(
          secciones: ctrl.academico.seccionesDe(usuario),
        ),
      ));
    }
    if (usuario.rol == Rol.administrativo || usuario.rol == Rol.admin) {
      tabs.add((
        titulo: 'Institucional',
        contenido: const _ReporteInstitucional(),
      ));
      tabs.add((
        titulo: 'Por sección',
        contenido: _ReportesSecciones(
          secciones: ctrl.academico.seccionesDelPeriodo,
        ),
      ));
    }
    if (usuario.rol == Rol.director) {
      tabs.add((
        titulo: 'Institucional',
        contenido: const _ReporteInstitucional(),
      ));
    }
    if (tabs.isEmpty) {
      return const ListaVacia(
        icono: Icons.bar_chart_outlined,
        titulo: 'Reportes no disponibles',
        mensaje: 'Este perfil no tiene reportes asignados.',
      );
    }
    if (tabs.length == 1) return tabs.first.contenido;

    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [for (final tab in tabs) Tab(text: tab.titulo)],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [for (final tab in tabs) tab.contenido],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportePersonal extends StatelessWidget {
  final Usuario usuario;

  const _ReportePersonal({required this.usuario});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final estadisticas = ctrl.asistencia.estadisticasDe(usuario);
    final resumen = ctrl.asistencia.resumenDe(usuario);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.bar_chart_outlined,
              texto:
                  'Reporte individual de asistencia e inasistencias por curso. Se consideran las sesiones finalizadas del periodo ${ctrl.academico.periodoEtiqueta}.',
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: 'Resumen individual',
              subtitulo: '${usuario.nombres} · ${usuario.codigo}',
              hijo: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MetricaTexto(
                          etiqueta: 'Sesiones',
                          valor: '${resumen.sesiones}',
                        ),
                      ),
                      Expanded(
                        child: _MetricaTexto(
                          etiqueta: 'Asistidas',
                          valor: '${resumen.asistidas}',
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                      Expanded(
                        child: _MetricaTexto(
                          etiqueta: 'Justificadas',
                          valor: '${resumen.justificadas}',
                        ),
                      ),
                      Expanded(
                        child: _MetricaTexto(
                          etiqueta: 'Inasistencias',
                          valor: '${resumen.inasistencias}',
                          color: const Color(0xFFC62828),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: (resumen.porcentajeInasistencia / 100).clamp(0, 1),
                      minHeight: 8,
                      color: colorInasistencia(resumen.porcentajeInasistencia),
                      backgroundColor: colorInasistencia(
                        resumen.porcentajeInasistencia,
                      ).withValues(alpha: 0.12),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Inasistencia global: ${resumen.porcentajeInasistencia.toStringAsFixed(1)} % · Límite 30 %',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (estadisticas.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.insights_outlined,
                    titulo: 'Sin datos de asistencia',
                    mensaje: 'Aún no hay sesiones finalizadas en tus cursos.',
                  ),
                ),
              )
            else
              for (final estadistica in estadisticas) ...[
                _TarjetaEstadistica(estadistica: estadistica),
                const SizedBox(height: 12),
              ],
            OutlinedButton.icon(
              onPressed: () => _exportarPersonal(
                context,
                ctrl,
                usuario,
                estadisticas,
                resumen,
              ),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Exportar mi reporte (CSV)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricaTexto extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color? color;

  const _MetricaTexto({
    required this.etiqueta,
    required this.valor,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valor,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700, color: color),
        ),
        Text(etiqueta, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _TarjetaEstadistica extends StatelessWidget {
  final EstadisticaCurso estadistica;

  const _TarjetaEstadistica({required this.estadistica});

  @override
  Widget build(BuildContext context) {
    final tono = colorInasistencia(estadistica.porcentajeInasistencia);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${estadistica.cursoNombre} · Sección ${estadistica.seccionNombre}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${estadistica.porcentajeInasistencia.toStringAsFixed(1)} %',
                  style: TextStyle(color: tono, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${estadistica.sesiones} sesiones · ${estadistica.asistidas} asistidas · ${estadistica.justificadas} justificadas · ${estadistica.inasistencias} inasistencias',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (estadistica.porcentajeInasistencia / 100).clamp(0, 1),
                minHeight: 6,
                color: tono,
                backgroundColor: tono.withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportesSecciones extends StatelessWidget {
  final List<Seccion> secciones;

  const _ReportesSecciones({required this.secciones});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.groups_outlined,
              texto: 'Reporte de asistencia por sección: incluye a todos los alumnos matriculados y marca a quienes superan el 30 % de inasistencias.',
            ),
            const SizedBox(height: 14),
            if (secciones.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.groups_outlined,
                    titulo: 'Sin secciones asignadas',
                    mensaje: 'No tienes secciones a cargo en este periodo.',
                  ),
                ),
              )
            else
              for (final seccion in secciones) ...[
                _SeccionReporte(seccion: seccion, ctrl: ctrl),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _SeccionReporte extends StatelessWidget {
  final Seccion seccion;
  final Controladores ctrl;

  const _SeccionReporte({required this.seccion, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final curso = ctrl.academico.cursoDeSeccion(seccion);
    final docente = ctrl.academico.docenteDeSeccion(seccion);
    final reporte = ctrl.asistencia.reporteSeccion(seccion.id);
    final conSesiones = reporte
        .where((r) => r.estadistica.sesiones > 0)
        .toList();
    final promedio = conSesiones.isEmpty
        ? 0.0
        : conSesiones
                  .map((r) => r.estadistica.porcentajeInasistencia)
                  .reduce((a, b) => a + b) /
              conSesiones.length;
    final enRiesgo = reporte
        .where((r) => r.estadistica.porcentajeInasistencia >= 30)
        .length;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Text(
            seccion.nombre,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          curso?.nombre ?? 'Curso',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${docente?.nombres ?? ''} · ${reporte.length} alumnos · $enRiesgo sobre el 30 %',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${promedio.toStringAsFixed(1)} %',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colorInasistencia(promedio),
              ),
            ),
            Text('inasistencia', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        children: [
          const Divider(height: 1),
          for (var i = 0; i < reporte.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 16,
                child: Text(
                  reporte[i].alumno.iniciales,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              title: Text(reporte[i].alumno.nombres),
              subtitle: Text(
                '${reporte[i].estadistica.asistidas} asistidas · ${reporte[i].estadistica.justificadas} justificadas · ${reporte[i].estadistica.inasistencias} inasistencias',
              ),
              trailing: Text(
                '${reporte[i].estadistica.porcentajeInasistencia.toStringAsFixed(1)} %',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colorInasistencia(
                    reporte[i].estadistica.porcentajeInasistencia,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () =>
                  _exportarSeccion(context, ctrl, seccion, reporte),
              icon: const Icon(Icons.download_outlined),
              label: Text('Exportar sección ${seccion.nombre} (CSV)'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReporteInstitucional extends StatefulWidget {
  const _ReporteInstitucional();

  @override
  State<_ReporteInstitucional> createState() => _ReporteInstitucionalState();
}

class _ReporteInstitucionalState extends State<_ReporteInstitucional> {
  String _cursoId = 'todos';

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final cursoId = _cursoId == 'todos' ? null : _cursoId;
    final resumen = ctrl.asistencia.resumenInstitucional(cursoId: cursoId);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.account_balance_outlined,
              texto: 'Reportes consolidados de asistencia por escuela, curso, sección y periodo. La exportación queda registrada en la traza de auditoría.',
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _cursoId,
                        decoration: const InputDecoration(
                          labelText: 'Curso',
                          prefixIcon: Icon(Icons.filter_list),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'todos',
                            child: Text('Todos los cursos'),
                          ),
                          for (final curso in ctrl.academico.cursos)
                            DropdownMenuItem(
                              value: curso.id,
                              child: Text(curso.nombre),
                            ),
                        ],
                        onChanged: (valor) =>
                            setState(() => _cursoId = valor ?? 'todos'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                const separacion = 12.0;
                final columnas = (constraints.maxWidth / 200).floor().clamp(
                  1,
                  4,
                );
                final ancho =
                    (constraints.maxWidth - separacion * (columnas - 1)) /
                    columnas;
                final tarjetas = [
                  StatCard(
                    icono: Icons.verified_outlined,
                    etiqueta: 'Asistencia',
                    valor:
                        '${resumen.porcentajeAsistencia.toStringAsFixed(1)} %',
                    color: colorInasistencia(resumen.porcentajeInasistencia),
                  ),
                  StatCard(
                    icono: Icons.trending_down,
                    etiqueta: 'Inasistencias',
                    valor: '${resumen.inasistencias}',
                    color: colorInasistencia(resumen.porcentajeInasistencia),
                  ),
                  StatCard(
                    icono: Icons.groups_outlined,
                    etiqueta: 'Alumnos',
                    valor: '${resumen.alumnos}',
                  ),
                  StatCard(
                    icono: Icons.warning_amber_rounded,
                    etiqueta: 'Sobre el 30 %',
                    valor: '${resumen.enRiesgo.length}',
                    color: resumen.enRiesgo.isEmpty
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFFC62828),
                  ),
                ];
                return Wrap(
                  spacing: separacion,
                  runSpacing: separacion,
                  children: [
                    for (final tarjeta in tarjetas)
                      SizedBox(width: ancho, child: tarjeta),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: 'Detalle por curso',
              subtitulo:
                  'Facultad de Ingenierías · ${_cursoId == 'todos' ? 'Todos los cursos' : ctrl.academico.cursoPorId(_cursoId)?.nombre ?? ''}',
              hijo: resumen.porCurso.isEmpty
                  ? Text(
                      'No existen registros de asistencia para los criterios seleccionados.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < resumen.porCurso.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _FilaInstitucional(curso: resumen.porCurso[i]),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: 'Alumnos que superan el umbral',
              subtitulo: 'Casos con más del 30 % de inasistencias',
              hijo: resumen.enRiesgo.isEmpty
                  ? Text(
                      'Ningún alumno supera el límite del 30 % en el ámbito seleccionado.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  : Column(
                      children: [
                        for (
                          var i = 0;
                          i < resumen.enRiesgo.length && i < 10;
                          i++
                        ) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              child: Text(resumen.enRiesgo[i].alumno.iniciales),
                            ),
                            title: Text(resumen.enRiesgo[i].alumno.nombres),
                            subtitle: Text(
                              '${resumen.enRiesgo[i].alumno.codigo} · ${resumen.enRiesgo[i].resumen.inasistencias} inasistencias de ${resumen.enRiesgo[i].resumen.sesiones} sesiones',
                            ),
                            trailing: Text(
                              '${resumen.enRiesgo[i].resumen.porcentajeInasistencia.toStringAsFixed(1)} %',
                              style: const TextStyle(
                                color: Color(0xFFC62828),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => _exportarInstitucional(context, resumen),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Exportar reporte institucional (CSV)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaInstitucional extends StatelessWidget {
  final ResumenCursoInstitucional curso;

  const _FilaInstitucional({required this.curso});

  @override
  Widget build(BuildContext context) {
    final tono = colorInasistencia(curso.porcentajeInasistencia);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${curso.cursoNombre} · Sección ${curso.seccionNombre}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${curso.porcentajeInasistencia.toStringAsFixed(1)} %',
                style: TextStyle(color: tono, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${curso.alumnos} alumnos · ${curso.sesiones} sesiones · ${curso.asistidas} asistidas · ${curso.justificadas} justificadas · ${curso.inasistencias} inasistencias',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (curso.porcentajeInasistencia / 100).clamp(0, 1),
              minHeight: 6,
              color: tono,
              backgroundColor: tono.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

String _csvPersonal(
  Usuario usuario,
  List<EstadisticaCurso> estadisticas,
  ResumenAsistencia resumen,
) {
  final lineas = <String>[
    'Reporte individual de asistencia;AsisteU;Periodo;2026-II',
    'Alumno;${usuario.nombres};Código;${usuario.codigo};DNI;${usuario.dni}',
    'Curso;Sección;Sesiones;Asistidas;Justificadas;Inasistencias;% Inasistencia',
    for (final e in estadisticas)
      '${e.cursoNombre};${e.seccionNombre};${e.sesiones};${e.asistidas};${e.justificadas};${e.inasistencias};${e.porcentajeInasistencia.toStringAsFixed(2)}',
    'TOTAL;;${resumen.sesiones};${resumen.asistidas};${resumen.justificadas};${resumen.inasistencias};${resumen.porcentajeInasistencia.toStringAsFixed(2)}',
  ];
  return lineas.join('\n');
}

Future<void> _exportarPersonal(
  BuildContext context,
  Controladores ctrl,
  Usuario usuario,
  List<EstadisticaCurso> estadisticas,
  ResumenAsistencia resumen,
) => exportarCsv(
  context,
  'reporte personal (${ctrl.academico.periodoEtiqueta})',
  _csvPersonal(usuario, estadisticas, resumen),
);

String _csvSeccion(
  Controladores ctrl,
  Seccion seccion,
  List<ReporteAlumno> reporte,
) {
  final curso = ctrl.academico.cursoDeSeccion(seccion);
  final lineas = <String>[
    'Reporte de asistencia por sección;AsisteU;Periodo;${seccion.periodo}',
    'Curso;${curso?.nombre ?? ''};Sección;${seccion.nombre}',
    'Código;Alumno;Sesiones;Asistidas;Justificadas;Inasistencias;% Inasistencia;Estado',
    for (final fila in reporte)
      '${fila.alumno.codigo};${fila.alumno.nombres};${fila.estadistica.sesiones};${fila.estadistica.asistidas};${fila.estadistica.justificadas};${fila.estadistica.inasistencias};${fila.estadistica.porcentajeInasistencia.toStringAsFixed(2)};${fila.estadistica.porcentajeInasistencia >= 30 ? 'Supera el 30 %' : 'Dentro del límite'}',
  ];
  return lineas.join('\n');
}

Future<void> _exportarSeccion(
  BuildContext context,
  Controladores ctrl,
  Seccion seccion,
  List<ReporteAlumno> reporte,
) => exportarCsv(
  context,
  'sección ${seccion.nombre} (${ctrl.academico.periodoEtiqueta})',
  _csvSeccion(ctrl, seccion, reporte),
);

String _csvInstitucional(ResumenInstitucional resumen) {
  final lineas = <String>[
    'Reporte institucional de asistencia;AsisteU;Periodo;2026-II',
    'Universidad Tecnológica de los Andes;Filial Cusco;Escuela Profesional de Ingeniería de Sistemas e Informática',
    'Alumnos;${resumen.alumnos};Sesiones;${resumen.sesiones};Asistidas;${resumen.asistidas};Justificadas;${resumen.justificadas};Inasistencias;${resumen.inasistencias};% Inasistencia;${resumen.porcentajeInasistencia.toStringAsFixed(2)}',
    '',
    'Curso;Sección;Alumnos;Sesiones;Asistidas;Justificadas;Inasistencias;% Inasistencia',
    for (final curso in resumen.porCurso)
      '${curso.cursoNombre};${curso.seccionNombre};${curso.alumnos};${curso.sesiones};${curso.asistidas};${curso.justificadas};${curso.inasistencias};${curso.porcentajeInasistencia.toStringAsFixed(2)}',
    '',
    'Alumnos sobre el 30 % de inasistencias',
    'Código;Alumno;Sesiones;Inasistencias;% Inasistencia',
    for (final caso in resumen.enRiesgo)
      '${caso.alumno.codigo};${caso.alumno.nombres};${caso.resumen.sesiones};${caso.resumen.inasistencias};${caso.resumen.porcentajeInasistencia.toStringAsFixed(2)}',
  ];
  return lineas.join('\n');
}

Future<void> _exportarInstitucional(
  BuildContext context,
  ResumenInstitucional resumen,
) => exportarCsv(context, 'reporte institucional', _csvInstitucional(resumen));
