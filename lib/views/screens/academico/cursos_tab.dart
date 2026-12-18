import 'package:flutter/material.dart';

import '../../../core/helpers.dart';
import '../../../core/theme.dart';
import '../../../controllers/controladores.dart';
import '../../../core/fechas.dart';
import '../../../models/models.dart';
import '../../widgets.dart';
import '../../asistencia_cursos.dart';
import 'personas_tab.dart' show BarraGuardar;

const _ciclos = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

int _ordenCiclo(String c) {
  final i = _ciclos.indexOf(c.toUpperCase());
  return i < 0 ? 99 : i;
}

String _horarioCorto(Controladores ctrl, Seccion s) => ctrl.academico
    .bloquesDeSeccion(s.id)
    .map((b) => '${diasCortos[b.diaSemana]} ${b.horaInicio}–${b.horaFin}')
    .join(', ');

/// Cursos agrupados por carrera, con su estado en el semestre vigente.
class CursosTab extends StatefulWidget {
  const CursosTab({super.key});

  @override
  State<CursosTab> createState() => _CursosTabState();
}

class _CursosTabState extends State<CursosTab>
    with AutomaticKeepAliveClientMixin {
  String _busqueda = '';
  String? _carrera;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ctrl = Controladores.watch(context);
    final q = _busqueda.trim().toLowerCase();
    final cursos = ctrl.academico.cursos.where((c) {
      if (_carrera != null && c.escuela != _carrera) return false;
      return q.isEmpty || c.nombre.toLowerCase().contains(q);
    }).toList();
    final carreras = [for (final e in ctrl.academico.escuelas) e.nombre]
      ..sort();
    final grupos = <String, List<Curso>>{};
    for (final c in cursos) {
      (grupos[c.escuela] ??= []).add(c);
    }
    final ordenGrupos = grupos.keys.toList()..sort();
    final sinProgramar = ctrl.academico.cursos
        .where((c) => ctrl.academico.seccionesDeCurso(c.id).isEmpty)
        .length;

    return CuerpoPagina(
      hijos: [
        BarraListado(
          pista: 'Buscar curso',
          onBuscar: (v) => setState(() => _busqueda = v),
          filtros: [
            if (carreras.length > 1)
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  initialValue: _carrera,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Todas las carreras'),
                    ),
                    for (final c in carreras)
                      DropdownMenuItem(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _carrera = v),
                ),
              ),
          ],
          accion: FilledButton.icon(
            onPressed: ctrl.academico.escuelas.isEmpty
                ? null
                : () => abrirProgramacion(context, carrera: _carrera),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar curso'),
          ),
        ),
        if (sinProgramar > 0 && ctrl.academico.cursos.isNotEmpty)
          BannerNota(
            icono: Icons.info_outline,
            color: AppColores.aviso,
            texto:
                '$sinProgramar ${sinProgramar == 1 ? 'curso no tiene' : 'cursos no tienen'} '
                'horario en ${ctrl.academico.periodoActual}. Ábrelo y pulsa "Programar" para '
                'asignarle horario, docente y alumnos.',
          ),
        if (cursos.isEmpty)
          EstadoVacio(
            icono: Icons.menu_book_outlined,
            titulo: ctrl.academico.escuelas.isEmpty
                ? 'Primero crea una carrera'
                : ctrl.academico.cursos.isEmpty
                ? 'Todavía no hay cursos'
                : 'No hay coincidencias',
            mensaje: ctrl.academico.escuelas.isEmpty
                ? 'Los cursos pertenecen a una carrera. Créala en la pestaña Carreras.'
                : ctrl.academico.cursos.isEmpty
                ? 'Agrega un curso con su horario, docente y alumnos.'
                : 'Revisa lo que escribiste en la búsqueda.',
            textoAccion:
                ctrl.academico.escuelas.isNotEmpty &&
                    ctrl.academico.cursos.isEmpty
                ? 'Agregar curso'
                : null,
            onAccion: () => abrirProgramacion(context, carrera: _carrera),
          ),
        for (final carrera in ordenGrupos)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ordenGrupos.length > 1 || carreras.length > 1) ...[
                TituloGrupo(carrera),
                const SizedBox(height: AppEspacio.sm),
              ],
              _tabla(
                ctrl,
                grupos[carrera]!..sort((a, b) {
                  final c = _ordenCiclo(a.ciclo)
                      .compareTo(_ordenCiclo(b.ciclo));
                  return c != 0 ? c : a.nombre.compareTo(b.nombre);
                }),
              ),
            ],
          ),
      ],
    );
  }

  Widget _tabla(Controladores ctrl, List<Curso> lista) {
    final esquema = Theme.of(context).colorScheme;
    return TablaDatos(
      columnas: const [
        ColumnaTabla('Curso', flex: 4),
        ColumnaTabla('Ciclo', flex: 1),
        ColumnaTabla('Docente', flex: 3),
        ColumnaTabla('Horario', flex: 4),
        ColumnaTabla('Alumnos', flex: 1, numerica: true),
      ],
      filas: [
        for (final c in lista)
          () {
            final secciones = ctrl.academico.seccionesDeCurso(c.id);
            void abrir() => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CursoDetallePage(cursoId: c.id),
              ),
            );
            if (secciones.isEmpty) {
              return FilaTabla(onTap: abrir, [
                CeldaTexto(c.nombre, fuerte: true),
                CeldaTexto(c.ciclo),
                const CeldaTexto('—'),
                const CeldaTexto('Sin programar', color: AppColores.aviso),
                const CeldaTexto('—'),
              ]);
            }
            final docentes = secciones
                .map(
                  (s) =>
                      ctrl.academico.docenteDeSeccion(s)?.nombres ??
                      'Sin docente',
                )
                .toSet()
                .join(', ');
            final alumnos = secciones.fold<int>(
              0,
              (n, s) => n + ctrl.academico.alumnosDeSeccion(s.id).length,
            );
            return FilaTabla(onTap: abrir, [
              CeldaTexto(
                c.nombre,
                fuerte: true,
                secundario: secciones.length > 1
                    ? '${secciones.length} secciones'
                    : null,
              ),
              CeldaTexto(c.ciclo),
              CeldaTexto(
                docentes,
                color: docentes == 'Sin docente'
                    ? esquema.onSurfaceVariant
                    : null,
              ),
              CeldaTexto(
                secciones.map((s) => _horarioCorto(ctrl, s)).join(' / '),
              ),
              CeldaTexto('$alumnos'),
            ]);
          }(),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Detalle del curso: programación por semestre + asistencia
// -----------------------------------------------------------------------------

class CursoDetallePage extends StatefulWidget {
  const CursoDetallePage({super.key, required this.cursoId});

  final String cursoId;

  @override
  State<CursoDetallePage> createState() => _CursoDetallePageState();
}

class _CursoDetallePageState extends State<CursoDetallePage> {
  late String _periodo = Controladores.of(context).academico.periodoActual;

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final curso = ctrl.academico.cursoPorId(widget.cursoId);
    if (curso == null) {
      return const PaginaDetalle(
        titulo: 'Curso',
        child: ListaVacia(
          icono: Icons.menu_book_outlined,
          titulo: 'Curso no encontrado',
          mensaje: 'Es posible que se haya eliminado.',
        ),
      );
    }
    final periodos = {
      ctrl.academico.periodoActual,
      ...ctrl.academico.periodosDeCurso(curso.id),
    }.toList()..sort((a, b) => compararPeriodos(b, a));
    final secciones = ctrl.academico.seccionesDeCurso(
      curso.id,
      periodo: _periodo,
    );
    final esquema = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(curso.nombre),
          actions: [
            if (periodos.length > 1)
              Padding(
                padding: const EdgeInsets.only(right: AppEspacio.sm),
                child: SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    initialValue: _periodo,
                    isExpanded: true,
                    items: [
                      for (final p in periodos)
                        DropdownMenuItem(
                          value: p,
                          child: Text(
                            p == ctrl.academico.periodoActual
                                ? '$p (actual)'
                                : p,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _periodo = v ?? _periodo),
                  ),
                ),
              ),
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (v) => v == 'editar'
                  ? _editarDatos(context, ctrl, curso)
                  : _eliminarCurso(context, ctrl, curso),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'editar',
                  child: Text('Cambiar nombre, carrera o ciclo'),
                ),
                PopupMenuItem(
                  value: 'eliminar',
                  child: Text(
                    'Eliminar curso',
                    style: TextStyle(color: esquema.error),
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppEspacio.sm),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Horario y alumnos'),
              Tab(text: 'Asistencia'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _Programacion(
              curso: curso,
              periodo: _periodo,
              secciones: secciones,
              ctrl: ctrl,
            ),
            _ReporteAsistencia(
              curso: curso,
              periodo: _periodo,
              secciones: secciones,
              ctrl: ctrl,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editarDatos(
    BuildContext context,
    Controladores ctrl,
    Curso curso,
  ) => showDialog<void>(
    context: context,
    builder: (_) => _DialogoDatosCurso(ctrl: ctrl, curso: curso),
  );

  Future<void> _eliminarCurso(
    BuildContext context,
    Controladores ctrl,
    Curso curso,
  ) async {
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar "${curso.nombre}"',
      mensaje: 'Solo se puede eliminar si no tiene horario en ningún semestre.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!ok) return;
    final error = await ctrl.academico.eliminarCurso(curso.id);
    if (!context.mounted) return;
    if (error != null) {
      avisar(context, error, error: true);
      return;
    }
    Navigator.of(context).pop();
    avisar(context, 'Curso eliminado.');
  }
}

class _Programacion extends StatelessWidget {
  const _Programacion({
    required this.curso,
    required this.periodo,
    required this.secciones,
    required this.ctrl,
  });

  final Curso curso;
  final String periodo;
  final List<Seccion> secciones;
  final Controladores ctrl;

  @override
  Widget build(BuildContext context) {
    final vigente = periodo == ctrl.academico.periodoActual;
    final t = Theme.of(context).textTheme;
    return CuerpoPagina(
      hijos: [
        Text(
          '${curso.escuela}  ·  Ciclo ${curso.ciclo}  ·  Semestre $periodo',
          style: t.bodySmall,
        ),
        if (!vigente)
          BannerNota(
            icono: Icons.history,
            texto: 'Estás viendo el historial de $periodo.',
            color: AppColores.aviso,
          ),
        if (secciones.isEmpty)
          EstadoVacio(
            icono: Icons.event_busy_outlined,
            titulo: 'Sin horario en $periodo',
            mensaje: 'Asígnale horario, docente y alumnos para este semestre.',
            textoAccion: 'Programar',
            onAccion: () =>
                abrirProgramacion(context, curso: curso, periodo: periodo),
          )
        else ...[
          for (final s in secciones)
            _SeccionResumen(
              seccion: s,
              curso: curso,
              ctrl: ctrl,
              varias: secciones.length > 1,
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => abrirProgramacion(
                context,
                curso: curso,
                periodo: periodo,
                nombreSugerido: String.fromCharCode(65 + secciones.length),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar otra sección'),
            ),
          ),
        ],
      ],
    );
  }
}

class _SeccionResumen extends StatelessWidget {
  const _SeccionResumen({
    required this.seccion,
    required this.curso,
    required this.ctrl,
    required this.varias,
  });

  final Seccion seccion;
  final Curso curso;
  final Controladores ctrl;
  final bool varias;

  @override
  Widget build(BuildContext context) {
    final docente = ctrl.academico.docenteDeSeccion(seccion);
    final bloques = ctrl.academico.bloquesDeSeccion(seccion.id);
    final alumnos = ctrl.academico.alumnosDeSeccion(seccion.id);
    final t = Theme.of(context).textTheme;
    return TarjetaSeccion(
      titulo: varias ? 'Sección ${seccion.nombre}' : 'Horario',
      accion: OutlinedButton(
        onPressed: () => abrirProgramacion(
          context,
          curso: curso,
          periodo: seccion.periodo,
          seccion: seccion,
        ),
        child: const Text('Editar'),
      ),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DatoLinea(
            etiqueta: 'Docente',
            valor: docente?.nombres ?? 'Sin asignar',
          ),
          for (final b in bloques)
            DatoLinea(
              etiqueta: diasLargos[b.diaSemana],
              valor:
                  '${rangoBloque(b)}   ·   ${b.aulaPorConfirmar ? 'Aula por asignar' : ubicacionAula(b)}',
            ),
          DatoLinea(
            etiqueta: 'Marcado',
            valor:
                'Desde ${AsistenciaController.minutosAnticipacion} min antes del inicio hasta el final',
          ),
          const SizedBox(height: AppEspacio.base),
          Text('Alumnos (${alumnos.length})', style: t.titleSmall),
          const SizedBox(height: AppEspacio.sm),
          if (alumnos.isEmpty)
            Text('Ningún alumno matriculado.', style: t.bodySmall)
          else
            Wrap(
              spacing: AppEspacio.lg,
              runSpacing: AppEspacio.xs,
              children: [
                for (final a in alumnos)
                  SizedBox(
                    width: 260,
                    child: Text(
                      a.nombres,
                      style: t.bodyMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReporteAsistencia extends StatefulWidget {
  const _ReporteAsistencia({
    required this.curso,
    required this.periodo,
    required this.secciones,
    required this.ctrl,
  });

  final Curso curso;
  final String periodo;
  final List<Seccion> secciones;
  final Controladores ctrl;

  @override
  State<_ReporteAsistencia> createState() => _ReporteAsistenciaState();
}

class _ReporteAsistenciaState extends State<_ReporteAsistencia> {
  String? _seccionId;
  int _sesion = 0;
  bool _verResumen = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    if (widget.secciones.isEmpty) {
      return CuerpoPagina(
        hijos: [
          EstadoVacio(
            icono: Icons.fact_check_outlined,
            titulo: 'Sin asistencia',
            mensaje: 'El curso no tiene horario en ${widget.periodo}.',
          ),
        ],
      );
    }
    final seccion = widget.secciones.firstWhere(
      (s) => s.id == _seccionId,
      orElse: () => widget.secciones.first,
    );
    final sesiones = ctrl.asistencia.sesionesDeSeccion(seccion.id);
    final indice = sesiones.isEmpty ? 0 : _sesion.clamp(0, sesiones.length - 1);

    return CuerpoPagina(
      hijos: [
        Wrap(
          spacing: AppEspacio.sm,
          runSpacing: AppEspacio.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.secciones.length > 1)
              for (final s in widget.secciones)
                ChoiceChip(
                  label: Text('Sección ${s.nombre}'),
                  selected: s.id == seccion.id,
                  onSelected: (_) => setState(() {
                    _seccionId = s.id;
                    _sesion = 0;
                  }),
                ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Por clase')),
                ButtonSegment(value: true, label: Text('Total del semestre')),
              ],
              selected: {_verResumen},
              onSelectionChanged: (v) => setState(() => _verResumen = v.first),
            ),
            TextButton(
              onPressed: () => exportarCsv(
                context,
                '${widget.curso.nombre} ${seccion.nombre} ${widget.periodo}',
                _csv(ctrl, seccion, sesiones),
              ),
              child: const Text('Exportar a Excel (CSV)'),
            ),
          ],
        ),
        if (_verResumen)
          _ResumenAlumnos(reporte: ctrl.asistencia.reporteSeccion(seccion.id))
        else if (sesiones.isEmpty)
          const EstadoVacio(
            icono: Icons.hourglass_empty,
            titulo: 'Aún no hay clases',
            mensaje:
                'Aquí verás quién asistió desde el día de la primera clase.',
          )
        else ...[
          _SelectorSesion(
            sesiones: sesiones,
            indice: indice,
            onCambiar: (i) => setState(() => _sesion = i),
          ),
          _DetalleSesion(
            registros: ctrl.asistencia.asistenciaDeSesion(sesiones[indice]),
          ),
        ],
      ],
    );
  }

  String _csv(
    Controladores ctrl,
    Seccion seccion,
    List<SesionDictada> sesiones,
  ) {
    final alumnos = ctrl.academico.alumnosDeSeccion(seccion.id);
    final cronologico = sesiones.reversed.toList();
    final filas = <String>[
      [
        'Código',
        'Alumno',
        for (final s in cronologico)
          '${fechaCorta(s.fecha)} ${s.bloque.horaInicio}',
        'Asistencias',
        'Faltas',
      ].join(';'),
    ];
    final registros = {
      for (final s in cronologico)
        s: {
          for (final r in ctrl.asistencia.asistenciaDeSesion(s))
            r.alumno.id: r.estado,
        },
    };
    for (final a in alumnos) {
      var asist = 0;
      var faltas = 0;
      final celdas = <String>[];
      for (final s in cronologico) {
        final e = registros[s]![a.id] ?? EstadoAsistencia.falto;
        if (e == EstadoAsistencia.falto) {
          faltas++;
        } else {
          asist++;
        }
        celdas.add(switch (e) {
          EstadoAsistencia.asistio => 'A',
          EstadoAsistencia.justificado => 'J',
          EstadoAsistencia.falto => 'F',
        });
      }
      filas.add(
        [a.codigo, a.nombres, ...celdas, '$asist', '$faltas'].join(';'),
      );
    }
    return filas.join('\n');
  }
}

class _SelectorSesion extends StatelessWidget {
  const _SelectorSesion({
    required this.sesiones,
    required this.indice,
    required this.onCambiar,
  });

  final List<SesionDictada> sesiones;
  final int indice;
  final ValueChanged<int> onCambiar;

  @override
  Widget build(BuildContext context) {
    final s = sesiones[indice];
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fechaLarga(s.fecha), style: t.titleMedium),
              Text(
                '${rangoBloque(s.bloque)}  ·  ${ubicacionAula(s.bloque)}  ·  clase ${sesiones.length - indice} de ${sesiones.length}',
                style: t.bodySmall,
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: indice < sesiones.length - 1
              ? () => onCambiar(indice + 1)
              : null,
          child: const Text('Anterior'),
        ),
        const SizedBox(width: AppEspacio.sm),
        OutlinedButton(
          onPressed: indice > 0 ? () => onCambiar(indice - 1) : null,
          child: const Text('Siguiente'),
        ),
        const SizedBox(width: AppEspacio.sm),
        PopupMenuButton<int>(
          tooltip: 'Elegir fecha',
          onSelected: onCambiar,
          itemBuilder: (_) => [
            for (var i = 0; i < sesiones.length; i++)
              PopupMenuItem(
                value: i,
                child: Text(
                  '${fechaCorta(sesiones[i].fecha)}  ${rangoBloque(sesiones[i].bloque)}',
                ),
              ),
          ],
          child: const Padding(
            padding: EdgeInsets.all(AppEspacio.sm),
            child: Icon(Icons.calendar_month_outlined, size: 20),
          ),
        ),
      ],
    );
  }
}

class _DetalleSesion extends StatelessWidget {
  const _DetalleSesion({required this.registros});

  final List<RegistroSesion> registros;

  @override
  Widget build(BuildContext context) {
    final asistieron = registros
        .where((r) => r.estado == EstadoAsistencia.asistio)
        .length;
    final faltaron = registros
        .where((r) => r.estado == EstadoAsistencia.falto)
        .length;
    final justificados = registros.length - asistieron - faltaron;
    final orden = [...registros]
      ..sort((a, b) {
        final e = b.estado.index.compareTo(a.estado.index);
        return e != 0 ? e : a.alumno.nombres.compareTo(b.alumno.nombres);
      });
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$asistieron asistieron  ·  $faltaron faltaron'
          '${justificados > 0 ? '  ·  $justificados justificados' : ''}',
          style: t.bodyMedium,
        ),
        const SizedBox(height: AppEspacio.md),
        TablaDatos(
          columnas: const [
            ColumnaTabla('Alumno', flex: 4),
            ColumnaTabla('Código', flex: 2),
            ColumnaTabla('Estado', flex: 2),
            ColumnaTabla('Hora', flex: 1),
            ColumnaTabla('Cómo marcó', flex: 2),
            ColumnaTabla('', flex: 1),
          ],
          filas: [
            for (final r in orden)
              FilaTabla([
                CeldaTexto(r.alumno.nombres, fuerte: true),
                CeldaTexto(r.alumno.codigo),
                CeldaTexto(r.estado.etiqueta, color: r.estado.color),
                CeldaTexto(
                  r.asistencia == null
                      ? '—'
                      : horaCorta(r.asistencia!.horaRegistro),
                ),
                CeldaTexto(r.asistencia?.metodo.etiqueta ?? '—'),
                r.asistencia == null
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          tooltip: 'Eliminar asistencia',
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: AppColores.peligro,
                          onPressed: () => eliminarAsistenciaConConfirmacion(
                            context,
                            r.asistencia!,
                            r.alumno.nombres,
                          ),
                        ),
                      ),
              ]),
          ],
        ),
      ],
    );
  }
}

class _ResumenAlumnos extends StatelessWidget {
  const _ResumenAlumnos({required this.reporte});

  final List<ReporteAlumno> reporte;

  @override
  Widget build(BuildContext context) {
    if (reporte.isEmpty) {
      return const EstadoVacio(
        icono: Icons.groups_outlined,
        titulo: 'Sin alumnos',
        mensaje: 'Matricula alumnos desde "Horario y alumnos" → Editar.',
      );
    }
    return TablaDatos(
      columnas: const [
        ColumnaTabla('Alumno', flex: 4),
        ColumnaTabla('Clases', flex: 1, numerica: true),
        ColumnaTabla('Asistió', flex: 1, numerica: true),
        ColumnaTabla('Justificó', flex: 1, numerica: true),
        ColumnaTabla('Faltó', flex: 1, numerica: true),
        ColumnaTabla('% faltas', flex: 1, numerica: true),
      ],
      filas: [
        for (final r in reporte)
          FilaTabla([
            CeldaTexto(
              r.alumno.nombres,
              fuerte: true,
              secundario: r.alumno.codigo,
            ),
            CeldaTexto('${r.estadistica.sesiones}'),
            CeldaTexto('${r.estadistica.asistidas}'),
            CeldaTexto('${r.estadistica.justificadas}'),
            CeldaTexto('${r.estadistica.inasistencias}'),
            CeldaTexto(
              '${r.estadistica.porcentajeInasistencia.toStringAsFixed(0)} %',
              color: r.estadistica.porcentajeInasistencia >= 30
                  ? AppColores.peligro
                  : null,
              fuerte: r.estadistica.porcentajeInasistencia >= 30,
            ),
          ]),
      ],
    );
  }
}

class _DialogoDatosCurso extends StatefulWidget {
  const _DialogoDatosCurso({required this.ctrl, required this.curso});

  final Controladores ctrl;
  final Curso curso;

  @override
  State<_DialogoDatosCurso> createState() => _DialogoDatosCursoState();
}

class _DialogoDatosCursoState extends State<_DialogoDatosCurso> {
  late final _nombre = TextEditingController(text: widget.curso.nombre);
  late String _carrera = widget.curso.escuela;
  late String _ciclo = widget.curso.ciclo;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Datos del curso'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CamposCurso(
              nombre: _nombre,
              carrera: _carrera,
              ciclo: _ciclo,
              carreras: [
                for (final e in widget.ctrl.academico.escuelas) e.nombre,
              ],
              onCarrera: (v) => setState(() => _carrera = v),
              onCiclo: (v) => setState(() => _ciclo = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppEspacio.md),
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () async {
            final r = await widget.ctrl.academico.guardarCurso(
              id: widget.curso.id,
              nombre: _nombre.text,
              escuela: _carrera,
              ciclo: _ciclo,
            );
            if (!context.mounted) return;
            if (r.error != null) {
              setState(() => _error = r.error);
              return;
            }
            Navigator.pop(context);
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _CamposCurso extends StatelessWidget {
  const _CamposCurso({
    required this.nombre,
    required this.carrera,
    required this.ciclo,
    required this.carreras,
    required this.onCarrera,
    required this.onCiclo,
    this.autofocus = false,
  });

  final TextEditingController nombre;
  final String carrera;
  final String ciclo;
  final List<String> carreras;
  final ValueChanged<String> onCarrera;
  final ValueChanged<String> onCiclo;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final lista = [...carreras]..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Campo(
          etiqueta: 'Nombre del curso',
          obligatorio: true,
          child: TextFormField(
            controller: nombre,
            autofocus: autofocus,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ej. Matemática I'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Escribe el nombre' : null,
          ),
        ),
        const SizedBox(height: AppEspacio.base),
        FilaCampos(
          [
            Campo(
              etiqueta: 'Carrera',
              obligatorio: true,
              child: DropdownButtonFormField<String>(
                initialValue: lista.contains(carrera) ? carrera : null,
                isExpanded: true,
                hint: const Text('Elegir'),
                items: [
                  for (final c in lista)
                    DropdownMenuItem(
                      value: c,
                      child: Text(c, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => onCarrera(v ?? carrera),
                validator: (v) => v == null ? 'Elige la carrera' : null,
              ),
            ),
            Campo(
              etiqueta: 'Ciclo',
              obligatorio: true,
              child: DropdownButtonFormField<String>(
                initialValue: _ciclos.contains(ciclo) ? ciclo : null,
                items: [
                  for (final c in _ciclos)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => onCiclo(v ?? ciclo),
                validator: (v) => v == null ? 'Elige el ciclo' : null,
              ),
            ),
          ],
          flex: const [3, 1],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Programación: datos del curso (si es nuevo) + horario, docente y alumnos.
// -----------------------------------------------------------------------------

Future<void> abrirProgramacion(
  BuildContext context, {
  Curso? curso,
  String? periodo,
  Seccion? seccion,
  String? carrera,
  String nombreSugerido = 'A',
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProgramacionPage(
        curso: curso,
        periodo: periodo ?? Controladores.of(context).academico.periodoActual,
        seccion: seccion,
        carreraInicial: carrera,
        nombreSugerido: nombreSugerido,
      ),
    ),
  );
}

/// Bloque en edición con sus controladores de texto.
class _BloqueEditable {
  _BloqueEditable(BloqueBorrador b)
    : id = b.id,
      dia = b.diaSemana,
      inicio = TextEditingController(text: b.horaInicio),
      fin = TextEditingController(text: b.horaFin),
      aula = TextEditingController(text: b.aula == 'Por asignar' ? '' : b.aula),
      pabellon = TextEditingController(text: b.pabellon),
      piso = TextEditingController(text: b.piso);

  final String? id;
  int dia;
  final TextEditingController inicio;
  final TextEditingController fin;
  final TextEditingController aula;
  final TextEditingController pabellon;
  final TextEditingController piso;
  final Key clave = UniqueKey();

  BloqueBorrador get borrador => BloqueBorrador(
    id: id,
    diaSemana: dia,
    horaInicio: inicio.text,
    horaFin: fin.text,
    aula: aula.text,
    pabellon: pabellon.text,
    piso: piso.text,
  );

  void dispose() {
    for (final c in [inicio, fin, aula, pabellon, piso]) {
      c.dispose();
    }
  }
}

class ProgramacionPage extends StatefulWidget {
  const ProgramacionPage({
    super.key,
    this.curso,
    required this.periodo,
    this.seccion,
    this.carreraInicial,
    this.nombreSugerido = 'A',
  });

  final Curso? curso;
  final String periodo;
  final Seccion? seccion;
  final String? carreraInicial;
  final String nombreSugerido;

  @override
  State<ProgramacionPage> createState() => _ProgramacionPageState();
}

class _ProgramacionPageState extends State<ProgramacionPage> {
  final _form = GlobalKey<FormState>();
  late final Controladores _ctrl = Controladores.of(context);

  late final _nombreCurso = TextEditingController(
    text: widget.curso?.nombre ?? '',
  );
  late String _carrera =
      widget.curso?.escuela ??
      widget.carreraInicial ??
      (_ctrl.academico.escuelas.length == 1
          ? _ctrl.academico.escuelas.first.nombre
          : '');
  late String _ciclo = widget.curso?.ciclo ?? 'I';

  late final _nombreSeccion = TextEditingController(
    text: widget.seccion?.nombre ?? widget.nombreSugerido,
  );
  late String _docenteId = widget.seccion?.docenteId ?? '';
  late final List<_BloqueEditable> _bloques = widget.seccion == null
      ? [
          _BloqueEditable(
            const BloqueBorrador(
              diaSemana: 1,
              horaInicio: '08:00',
              horaFin: '09:30',
            ),
          ),
        ]
      : [
          for (final b in _ctrl.academico.bloquesDeSeccion(widget.seccion!.id))
            _BloqueEditable(BloqueBorrador.desde(b)),
        ];
  late final Set<String> _alumnos = widget.seccion == null
      ? <String>{}
      : _ctrl.academico
            .alumnosDeSeccion(widget.seccion!.id)
            .map((a) => a.id)
            .toSet();

  String _busqueda = '';
  bool _soloCarrera = true;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombreCurso.dispose();
    _nombreSeccion.dispose();
    for (final b in _bloques) {
      b.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    var cursoId = widget.curso?.id;
    var creado = false;
    if (cursoId == null) {
      final r = await _ctrl.academico.guardarCurso(
        nombre: _nombreCurso.text,
        escuela: _carrera,
        ciclo: _ciclo,
      );
      if (r.error != null) {
        setState(() {
          _guardando = false;
          _error = r.error;
        });
        return;
      }
      cursoId = r.id;
      creado = true;
    }
    final error = await _ctrl.academico.guardarSeccion(
      id: widget.seccion?.id,
      cursoId: cursoId!,
      periodo: widget.periodo,
      nombre: _nombreSeccion.text,
      docenteId: _docenteId,
      horario: [for (final b in _bloques) b.borrador],
      alumnoIds: _alumnos.toList(),
    );
    if (!mounted) return;
    if (error != null) {
      // El curso recién creado no debe quedar huérfano si falló el horario.
      if (creado) await _ctrl.academico.eliminarCurso(cursoId);
      setState(() {
        _guardando = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
    avisar(
      context,
      widget.curso == null ? 'Curso creado.' : 'Cambios guardados.',
    );
  }

  Future<void> _eliminarSeccion() async {
    final s = widget.seccion;
    if (s == null) return;
    final ok = await confirmarAccion(
      context,
      titulo: 'Quitar horario de ${widget.periodo}',
      mensaje: 'Se quitan el horario y las matrículas de este semestre.',
      confirmar: 'Quitar',
      peligroso: true,
    );
    if (!ok) return;
    final error = await _ctrl.academico.eliminarSeccion(s.id);
    if (!mounted) return;
    if (error != null) {
      avisar(context, error, error: true);
      return;
    }
    Navigator.of(context).pop();
    avisar(context, 'Horario quitado.');
  }

  void _agregarBloque() {
    final ultimo = _bloques.isEmpty ? null : _bloques.last;
    setState(
      () => _bloques.add(
        _BloqueEditable(
          BloqueBorrador(
            diaSemana: ultimo == null ? 1 : (ultimo.dia % 6) + 1,
            horaInicio: ultimo?.inicio.text ?? '08:00',
            horaFin: ultimo?.fin.text ?? '09:30',
            aula: ultimo?.aula.text ?? '',
            pabellon: ultimo?.pabellon.text ?? '',
            piso: ultimo?.piso.text ?? '',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final nuevoCurso = widget.curso == null;
    final esquema = Theme.of(context).colorScheme;
    final docente = _docenteId.isEmpty
        ? null
        : ctrl.personas.usuarioPorId(_docenteId);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          nuevoCurso
              ? 'Nuevo curso'
              : '${widget.curso!.nombre} · ${widget.periodo}',
        ),
        actions: [
          if (widget.seccion != null)
            TextButton(
              onPressed: _guardando ? null : _eliminarSeccion,
              style: TextButton.styleFrom(foregroundColor: esquema.error),
              child: const Text('Quitar horario'),
            ),
          const SizedBox(width: AppEspacio.sm),
        ],
      ),
      bottomNavigationBar: BarraGuardar(
        guardando: _guardando,
        textoGuardar: nuevoCurso ? 'Crear curso' : 'Guardar',
        onGuardar: _guardar,
        resumen:
            '${_bloques.length} ${_bloques.length == 1 ? 'clase' : 'clases'} por semana  ·  '
            '${_alumnos.length} ${_alumnos.length == 1 ? 'alumno' : 'alumnos'}  ·  '
            '${docente?.nombres ?? 'sin docente'}',
      ),
      body: Form(
        key: _form,
        child: CuerpoPagina(
          hijos: [
            if (_error != null)
              BannerNota(
                icono: Icons.error_outline,
                texto: _error!,
                color: esquema.error,
              ),
            if (nuevoCurso)
              TarjetaSeccion(
                titulo: 'Curso',
                hijo: _CamposCurso(
                  nombre: _nombreCurso,
                  carrera: _carrera,
                  ciclo: _ciclo,
                  autofocus: true,
                  carreras: [for (final e in ctrl.academico.escuelas) e.nombre],
                  onCarrera: (v) => setState(() => _carrera = v),
                  onCiclo: (v) => setState(() => _ciclo = v),
                ),
              ),
            _seccionDocente(ctrl),
            _seccionHorario(),
            _seccionAlumnos(ctrl),
          ],
        ),
      ),
    );
  }

  /// ¿La persona puede estar en este curso? Solo si es de la misma filial.
  bool _mismaFilial(Controladores ctrl, Usuario u) {
    final delCurso = ctrl.academico.sedeDeCarrera(_carrera);
    final suya = ctrl.academico.sedeDePersona(u);
    return delCurso.isEmpty || suya.isEmpty || suya == delCurso;
  }

  Widget _seccionDocente(Controladores ctrl) {
    final docentes = ctrl.personas.docentes
        .where((d) => d.id == _docenteId || _mismaFilial(ctrl, d))
        .toList();
    return TarjetaSeccion(
      titulo: 'Quién lo dicta',
      hijo: FilaCampos(
        [
          Campo(
            etiqueta: 'Docente',
            ayuda: docentes.isEmpty
                ? 'Aún no hay docentes. Agrégalos en la pestaña Personal; puedes asignarlo después.'
                : null,
            child: DropdownButtonFormField<String>(
              initialValue: _docenteId,
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Asignar después'),
                ),
                for (final d in docentes)
                  DropdownMenuItem(
                    value: d.id,
                    child: Text(d.nombres, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _docenteId = v ?? ''),
            ),
          ),
          Campo(
            etiqueta: 'Sección',
            ayuda: 'Usa B, C… solo si el curso tiene varios grupos.',
            child: TextFormField(
              controller: _nombreSeccion,
              textCapitalization: TextCapitalization.characters,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Requerido' : null,
            ),
          ),
        ],
        flex: const [3, 1],
      ),
    );
  }

  Widget _seccionHorario() {
    return TarjetaSeccion(
      titulo: 'Horario semanal',
      accion: TextButton.icon(
        onPressed: _agregarBloque,
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Agregar día'),
      ),
      hijo: _bloques.isEmpty
          ? Text(
              'Agrega al menos un día de clase.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColores.aviso),
            )
          : Column(
              children: [
                for (var i = 0; i < _bloques.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppEspacio.lg),
                  _FilaBloque(
                    key: _bloques[i].clave,
                    bloque: _bloques[i],
                    onDia: (d) => setState(() => _bloques[i].dia = d),
                    onCambio: () => setState(() {}),
                    onQuitar: _bloques.length == 1
                        ? null
                        : () => setState(() => _bloques.removeAt(i).dispose()),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _seccionAlumnos(Controladores ctrl) {
    final q = _busqueda.trim().toLowerCase();
    final lista = ctrl.personas.alumnos.where((a) {
      if (!_alumnos.contains(a.id) && !_mismaFilial(ctrl, a)) return false;
      if (_soloCarrera &&
          _carrera.isNotEmpty &&
          a.escuela != _carrera &&
          !_alumnos.contains(a.id)) {
        return false;
      }
      return q.isEmpty ||
          a.nombres.toLowerCase().contains(q) ||
          a.codigo.toLowerCase().contains(q) ||
          a.dni.contains(q);
    }).toList();
    final todos =
        lista.isNotEmpty && lista.every((a) => _alumnos.contains(a.id));
    final t = Theme.of(context).textTheme;
    return TarjetaSeccion(
      titulo: 'Alumnos (${_alumnos.length})',
      accion: lista.isEmpty
          ? null
          : TextButton(
              onPressed: () => setState(() {
                if (todos) {
                  _alumnos.removeAll(lista.map((a) => a.id));
                } else {
                  _alumnos.addAll(lista.map((a) => a.id));
                }
              }),
              child: Text(todos ? 'Desmarcar todos' : 'Marcar todos'),
            ),
      hijo: ctrl.personas.alumnos.isEmpty
          ? Text(
              'Aún no hay alumnos. Agrégalos en la pestaña Alumnos; puedes matricularlos después.',
              style: t.bodySmall,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _busqueda = v),
                        decoration: const InputDecoration(
                          hintText: 'Buscar alumno por nombre, código o DNI',
                          prefixIcon: Icon(Icons.search, size: 18),
                        ),
                      ),
                    ),
                    if (_carrera.isNotEmpty) ...[
                      const SizedBox(width: AppEspacio.md),
                      FilterChip(
                        label: const Text('Solo de esta carrera'),
                        selected: _soloCarrera,
                        onSelected: (v) => setState(() => _soloCarrera = v),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppEspacio.sm),
                if (lista.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppEspacio.base),
                    child: Text('Ningún alumno coincide.', style: t.bodySmall),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 440),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final a in lista)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _alumnos.contains(a.id),
                            onChanged: (v) => setState(() {
                              v == true
                                  ? _alumnos.add(a.id)
                                  : _alumnos.remove(a.id);
                            }),
                            title: Text(a.nombres),
                            subtitle: Text('${a.codigo}  ·  ${a.escuela}'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _FilaBloque extends StatelessWidget {
  const _FilaBloque({
    super.key,
    required this.bloque,
    required this.onDia,
    required this.onCambio,
    required this.onQuitar,
  });

  final _BloqueEditable bloque;
  final ValueChanged<int> onDia;
  final VoidCallback onCambio;
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    final valida = validarHora(bloque.inicio.text) == null;
    final apertura = valida
        ? horaDeMinutos(
            (minutosDeHora(bloque.inicio.text) -
                    AsistenciaController.minutosAnticipacion)
                .clamp(0, 24 * 60),
          )
        : null;
    Widget hora(String etiqueta, TextEditingController c) => Campo(
      etiqueta: etiqueta,
      child: TextFormField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FormatoHora()],
        decoration: const InputDecoration(hintText: 'HH:MM'),
        onChanged: (_) => onCambio(),
        validator: validarHora,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var d = 1; d <= 6; d++)
                    ChoiceChip(
                      label: Text(diasLargos[d]),
                      selected: bloque.dia == d,
                      onSelected: (_) => onDia(d),
                    ),
                ],
              ),
            ),
            if (onQuitar != null)
              TextButton(onPressed: onQuitar, child: const Text('Quitar')),
          ],
        ),
        const SizedBox(height: AppEspacio.md),
        FilaCampos(
          [
            hora('Entrada', bloque.inicio),
            hora('Salida', bloque.fin),
            Campo(
              etiqueta: 'Aula',
              child: TextFormField(
                controller: bloque.aula,
                decoration: const InputDecoration(hintText: 'Ej. A-201'),
              ),
            ),
            Campo(
              etiqueta: 'Pabellón',
              child: TextFormField(controller: bloque.pabellon),
            ),
            Campo(
              etiqueta: 'Piso',
              child: TextFormField(controller: bloque.piso),
            ),
          ],
          flex: const [2, 2, 3, 2, 1],
        ),
        if (apertura != null) ...[
          const SizedBox(height: 6),
          Text(
            'Los alumnos podrán marcar desde las $apertura.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
