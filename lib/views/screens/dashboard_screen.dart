import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../core/fechas.dart';
import '../../models/models.dart';
import '../asistencia_cursos.dart';
import '../widgets.dart';
import 'configurar_horarios_screen.dart';
import 'gestion_justificaciones_screen.dart';
import 'gestion_rostros_screen.dart';
import 'horario_screen.dart';
import 'inasistencias_screen.dart';
import 'justificaciones_screen.dart';
import 'marcar_asistencia_screen.dart';
import 'reportes_screen.dart';
import 'seguridad_screen.dart';
import 'usuarios_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    return switch (usuario.rol) {
      Rol.admin => _DashboardAdmin(usuario: usuario, ctrl: ctrl),
      Rol.alumno => _DashboardAlumno(usuario: usuario, ctrl: ctrl),
      Rol.docente => _DashboardDocente(usuario: usuario, ctrl: ctrl),
      Rol.administrativo => _DashboardAdministrativo(
        usuario: usuario,
        ctrl: ctrl,
      ),
      Rol.director => _DashboardDirector(usuario: usuario, ctrl: ctrl),
      Rol.seguridad => _DashboardSeguridad(ctrl: ctrl),
    };
  }
}

class _CuerpoDashboard extends StatelessWidget {
  final List<Widget> hijos;

  const _CuerpoDashboard({required this.hijos});

  @override
  Widget build(BuildContext context) {
    final amplio = MediaQuery.sizeOf(context).width >= 900;
    final esquema = Theme.of(context).colorScheme;
    return ColoredBox(
      color: const Color(0xFFF4F6F8),
      child: ListView.separated(
        padding: EdgeInsets.all(amplio ? 28 : 16),
        itemBuilder: (context, index) {
          final hijo = hijos[index];
          // Las secciones van en tarjetas blancas sobre el fondo gris.
          if (hijo is! TarjetaSeccion && hijo is! AsistenciaPorCurso) {
            return hijo;
          }
          return Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: esquema.outlineVariant),
            ),
            child: Padding(padding: const EdgeInsets.all(18), child: hijo),
          );
        },
        separatorBuilder: (context, index) => const SizedBox(height: 18),
        itemCount: hijos.length,
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<Widget> hijos;
  final int columnasMax;
  final double anchoMinimo;

  const _Grid({
    required this.hijos,
    this.columnasMax = 4,
    this.anchoMinimo = 190,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const separacion = 12.0;
        final columnas = (constraints.maxWidth / anchoMinimo).floor().clamp(
          1,
          columnasMax,
        );
        final ancho =
            (constraints.maxWidth - separacion * (columnas - 1)) / columnas;
        // Filas de igual altura para que las tarjetas queden alineadas.
        return Column(
          children: [
            for (var inicio = 0; inicio < hijos.length; inicio += columnas) ...[
              if (inicio > 0) const SizedBox(height: separacion),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var i = inicio;
                      i < inicio + columnas && i < hijos.length;
                      i++
                    ) ...[
                      if (i > inicio) const SizedBox(width: separacion),
                      SizedBox(width: ancho, child: hijos[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  final String texto;

  const _TituloSeccion(this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _TarjetaClase extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _TarjetaClase({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final enCurso = ctrl.academico.bloqueEnCurso(usuario, ahora);
    final proximo = ctrl.academico.proximoBloque(usuario, ahora);
    final programado = enCurso ?? proximo;
    if (programado == null) {
      return TarjetaSeccion(
        titulo: 'Mi próxima clase',
        hijo: Text(
          'No hay sesiones programadas en tu horario.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    final bloque = programado.bloque;
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final esHoy = claveFecha(programado.inicio) == claveFecha(ahora);
    final etiqueta = enCurso != null
        ? 'En curso'
        : esHoy
        ? 'Hoy · ${horaCorta(programado.inicio)}'
        : '${diasLargos[programado.inicio.weekday]} · ${horaCorta(programado.inicio)}';
    final yaMarco =
        esHoy && ctrl.asistencia.yaMarco(usuario.id, bloque.id, ahora);

    return TarjetaSeccion(
      titulo: enCurso != null ? 'Clase en curso' : 'Próxima clase',
      accion: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: enCurso != null
              ? const Color(0xFF2E7D32).withValues(alpha: 0.12)
              : Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          etiqueta,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: enCurso != null
                ? const Color(0xFF2E7D32)
                : Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
      ),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            curso?.nombre ?? ctrl.academico.nombreCursoDe(bloque),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Sección ${seccion?.nombre ?? '-'} · ${rangoBloque(bloque)} · ${diasLargos[bloque.diaSemana]}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          InfoAula(bloque: bloque),
          if (yaMarco) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 18,
                  color: Color(0xFF2E7D32),
                ),
                const SizedBox(width: 6),
                Text(
                  'Asistencia registrada hoy',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PaginaDetalle(
                      titulo: 'Marcar asistencia',
                      child: MarcarAsistenciaScreen(),
                    ),
                  ),
                ),
                icon: const Icon(Icons.fingerprint),
                label: const Text('Marcar asistencia'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PaginaDetalle(
                      titulo: 'Mi horario',
                      child: HorarioScreen(),
                    ),
                  ),
                ),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Ver horario'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilaResumenCurso extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final double porcentaje;
  final VoidCallback? onTap;

  const _FilaResumenCurso({
    required this.titulo,
    required this.subtitulo,
    required this.porcentaje,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tono = colorInasistencia(porcentaje);
    final contenido = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${porcentaje.toStringAsFixed(1)} %',
                style: TextStyle(color: tono, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitulo, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (porcentaje / 100).clamp(0, 1),
              minHeight: 6,
              color: tono,
              backgroundColor: tono.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return contenido;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: contenido,
    );
  }
}

class _DashboardAlumno extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _DashboardAlumno({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final resumen = ctrl.asistencia.resumenDe(usuario);
    final estadisticas = ctrl.asistencia.estadisticasDe(usuario);
    final pendientes = ctrl.justificacion
        .justificacionesDe(usuario.id)
        .where((j) => j.estado == EstadoJustificacion.pendiente)
        .length;
    final alerta = estadisticas
        .where((e) => e.porcentajeInasistencia >= 20)
        .fold<EstadisticaCurso?>(null, (peor, e) {
          if (peor == null) return e;
          return e.porcentajeInasistencia > peor.porcentajeInasistencia
              ? e
              : peor;
        });

    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _TarjetaClase(usuario: usuario, ctrl: ctrl),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.verified_outlined,
              etiqueta: 'Asistencia global',
              valor: '${resumen.porcentajeAsistencia.toStringAsFixed(1)} %',
              color: colorInasistencia(resumen.porcentajeInasistencia),
              detalle: '${resumen.asistidas} de ${resumen.sesiones} sesiones',
            ),
            StatCard(
              icono: Icons.trending_down,
              etiqueta: 'Inasistencias acumuladas',
              valor: '${resumen.inasistencias}',
              color: colorInasistencia(resumen.porcentajeInasistencia),
              detalle:
                  '${resumen.porcentajeInasistencia.toStringAsFixed(1)} % del total',
            ),
            StatCard(
              icono: Icons.fact_check_outlined,
              etiqueta: 'Justificaciones pendientes',
              valor: '$pendientes',
              detalle: 'Límite reglamentario: 30 %',
            ),
          ],
        ),
        if (alerta != null)
          BannerNota(
            icono: alerta.porcentajeInasistencia >= 30
                ? Icons.error_outline
                : Icons.warning_amber_rounded,
            color: colorInasistencia(alerta.porcentajeInasistencia),
            texto: alerta.porcentajeInasistencia >= 30
                ? 'Superaste el 30 % de inasistencias en ${alerta.cursoNombre} (${alerta.porcentajeInasistencia.toStringAsFixed(1)} %). No podrías rendir las evaluaciones parciales (Art. 86).'
                : 'Estás cerca del límite del 30 % en ${alerta.cursoNombre} (${alerta.porcentajeInasistencia.toStringAsFixed(1)} %). Revisa tu detalle y justifica tus ausencias.',
            accion: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Inasistencias',
                    child: InasistenciasScreen(),
                  ),
                ),
              ),
              child: const Text('Ver detalle'),
            ),
          ),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 4,
          anchoMinimo: 220,
          hijos: [
            AccionRapida(
              icono: Icons.fingerprint,
              titulo: 'Marcar asistencia',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Marcar asistencia',
                    child: MarcarAsistenciaScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.calendar_month_outlined,
              titulo: 'Mi horario y aulas',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Mi horario',
                    child: HorarioScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.fact_check_outlined,
              titulo: 'Justificar inasistencia',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JustificacionesPage()),
              ),
            ),
            AccionRapida(
              icono: Icons.bar_chart_outlined,
              titulo: 'Mis reportes',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Mis cursos',
          subtitulo: 'Acumulado de inasistencias por curso',
          hijo: Column(
            children: [
              for (var i = 0; i < estadisticas.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _FilaResumenCurso(
                  titulo: estadisticas[i].cursoNombre,
                  subtitulo:
                      'Sección ${estadisticas[i].seccionNombre} · ${estadisticas[i].asistidas} asistidas · ${estadisticas[i].justificadas} justificadas · ${estadisticas[i].inasistencias} inasistencias',
                  porcentaje: estadisticas[i].porcentajeInasistencia,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PaginaDetalle(
                        titulo: 'Inasistencias',
                        child: InasistenciasScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        BannerNota(
          icono: Icons.info_outline,
          texto: 'MVP local: la biometría y el código QR se simulan, y los datos se guardan en este dispositivo. El envío al ERP University queda modelado para una integración futura.',
        ),
      ],
    );
  }
}

class _DashboardDocente extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _DashboardDocente({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final secciones = ctrl.academico.seccionesDe(usuario);
    final alumnos = <String>{};
    for (final seccion in secciones) {
      alumnos.addAll(
        ctrl.academico.alumnosDeSeccion(seccion.id).map((a) => a.id),
      );
    }
    final clasesHoy = ctrl.academico
        .bloquesProgramadosDelDia(usuario, DateTime.now())
        .length;

    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _TarjetaClase(usuario: usuario, ctrl: ctrl),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.class_outlined,
              etiqueta: 'Secciones a cargo',
              valor: '${secciones.length}',
            ),
            StatCard(
              icono: Icons.groups_outlined,
              etiqueta: 'Alumnos matriculados',
              valor: '${alumnos.length}',
            ),
            StatCard(
              icono: Icons.today_outlined,
              etiqueta: 'Clases programadas hoy',
              valor: '$clasesHoy',
            ),
          ],
        ),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 3,
          anchoMinimo: 220,
          hijos: [
            AccionRapida(
              icono: Icons.fingerprint,
              titulo: 'Marcar asistencia',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Marcar asistencia',
                    child: MarcarAsistenciaScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.calendar_month_outlined,
              titulo: 'Mi horario y aulas',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Mi horario',
                    child: HorarioScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.bar_chart_outlined,
              titulo: 'Reportes de mis secciones',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Mis secciones',
          subtitulo: 'Asistencia de los alumnos por sección',
          hijo: Column(
            children: [
              for (var i = 0; i < secciones.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _SeccionDocenteTile(seccion: secciones[i], ctrl: ctrl),
              ],
            ],
          ),
        ),
        BannerNota(
          icono: Icons.info_outline,
          texto: 'Los reportes se calculan con las sesiones realizadas desde el inicio del periodo. La sincronización con el ERP University es un supuesto a validar.',
        ),
      ],
    );
  }
}

class _SeccionDocenteTile extends StatelessWidget {
  final Seccion seccion;
  final Controladores ctrl;

  const _SeccionDocenteTile({required this.seccion, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final curso = ctrl.academico.cursoDeSeccion(seccion);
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
        .where(
          (r) =>
              r.estadistica.porcentajeInasistencia >= 30 &&
              r.estadistica.sesiones > 0,
        )
        .length;
    return _FilaResumenCurso(
      titulo: '${curso?.nombre ?? 'Curso'} · Sección ${seccion.nombre}',
      subtitulo:
          '${reporte.length} alumnos · $enRiesgo sobre el 30 % · Periodo ${seccion.periodo}',
      porcentaje: promedio,
    );
  }
}

class _DashboardAdmin extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _DashboardAdmin({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final activos = ctrl.personas.usuarios.where((u) => u.acceso).toList()
      ..sort((a, b) => a.nombres.compareTo(b.nombres));
    final alumnos = ctrl.personas.usuarios
        .where((u) => u.rol == Rol.alumno)
        .length;
    final docentes = ctrl.personas.usuarios
        .where((u) => u.rol == Rol.docente)
        .length;
    final pendientes = ctrl.justificacion.justificacionesPendientes();

    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.manage_accounts_outlined,
              etiqueta: 'Usuarios registrados',
              valor: '${ctrl.personas.usuarios.length}',
              detalle: '${activos.length} con acceso',
            ),
            StatCard(
              icono: Icons.school_outlined,
              etiqueta: 'Alumnos',
              valor: '$alumnos',
            ),
            StatCard(
              icono: Icons.co_present_outlined,
              etiqueta: 'Docentes',
              valor: '$docentes',
            ),
            StatCard(
              icono: Icons.fact_check_outlined,
              etiqueta: 'Justificaciones pendientes',
              valor: '${pendientes.length}',
              color: pendientes.isEmpty
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFEF6C00),
            ),
          ],
        ),
        const AsistenciaPorCurso(),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 3,
          anchoMinimo: 220,
          hijos: [
            AccionRapida(
              icono: Icons.person_add_alt_1_outlined,
              titulo: 'Crear usuarios y roles',
              onTap: () => _abrirUsuarios(context),
            ),
            AccionRapida(
              icono: Icons.face_retouching_natural,
              titulo: 'Enrolar rostros',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reconocimiento facial',
                    child: GestionRostrosScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.fact_check_outlined,
              titulo: 'Justificaciones',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Justificaciones',
                    child: GestionJustificacionesScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.bar_chart_outlined,
              titulo: 'Reportes institucionales',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Cuentas con acceso',
          subtitulo: 'Usuarios que pueden iniciar sesión',
          accion: TextButton(
            onPressed: () => _abrirUsuarios(context),
            child: const Text('Gestionar'),
          ),
          hijo: activos.isEmpty
              ? Text(
                  'No hay cuentas habilitadas.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : Column(
                  children: [
                    for (var i = 0; i < activos.length && i < 6; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Icon(activos[i].rol.icono),
                        ),
                        title: Text(activos[i].nombres),
                        subtitle: Text(
                          '${activos[i].rol.etiqueta} · ${activos[i].codigo}',
                        ),
                        trailing: activos[i].id == usuario.id
                            ? const Text('Tu cuenta')
                            : null,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  void _abrirUsuarios(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            const PaginaDetalle(titulo: 'Usuarios', child: UsuariosScreen()),
      ),
    );
  }
}

class _DashboardAdministrativo extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _DashboardAdministrativo({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final pendientes = ctrl.justificacion.justificacionesPendientes();
    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.fact_check_outlined,
              etiqueta: 'Justificaciones pendientes',
              valor: '${pendientes.length}',
              color: pendientes.isEmpty
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFEF6C00),
            ),
            StatCard(
              icono: Icons.edit_calendar_outlined,
              etiqueta: 'Aulas por confirmar',
              valor: '${ctrl.academico.bloquesPorConfirmar}',
              detalle: 'Bloques con destino probable',
            ),
            StatCard(
              icono: Icons.login_outlined,
              etiqueta: 'Ingresos al campus hoy',
              valor: '${ctrl.campus.ingresosHoy()}',
            ),
          ],
        ),
        const AsistenciaPorCurso(),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 3,
          anchoMinimo: 220,
          hijos: [
            AccionRapida(
              icono: Icons.fact_check_outlined,
              titulo: 'Gestionar justificaciones',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Justificaciones',
                    child: GestionJustificacionesScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.face_retouching_natural,
              titulo: 'Enrolar rostros',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reconocimiento facial',
                    child: GestionRostrosScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.edit_calendar_outlined,
              titulo: 'Horarios y aulas',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Horarios y aulas',
                    child: ConfigurarHorariosScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.bar_chart_outlined,
              titulo: 'Reportes institucionales',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Solicitudes recientes',
          subtitulo: 'Justificaciones que esperan revisión',
          hijo: pendientes.isEmpty
              ? Text(
                  'No hay justificaciones pendientes.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : Column(
                  children: [
                    for (var i = 0; i < pendientes.length && i < 4; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _JustificacionMini(
                        justificacion: pendientes[i],
                        ctrl: ctrl,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PaginaDetalle(
                              titulo: 'Justificaciones',
                              child: GestionJustificacionesScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _JustificacionMini extends StatelessWidget {
  final Justificacion justificacion;
  final Controladores ctrl;
  final VoidCallback onTap;

  const _JustificacionMini({
    required this.justificacion,
    required this.ctrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final alumno = ctrl.personas.usuarioPorId(justificacion.usuarioId);
    final bloque = ctrl.academico.bloquePorId(justificacion.bloqueId);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: const CircleAvatar(child: Icon(Icons.receipt_long_outlined)),
      title: Text(alumno?.nombres ?? 'Usuario'),
      subtitle: Text(
        '${bloque == null ? 'Sesión' : ctrl.academico.nombreCursoDe(bloque)} · ${fechaCorta(justificacion.fecha)}',
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

class _DashboardDirector extends StatelessWidget {
  final Usuario usuario;
  final Controladores ctrl;

  const _DashboardDirector({required this.usuario, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final resumen = ctrl.asistencia.resumenInstitucional();
    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.verified_outlined,
              etiqueta: 'Asistencia institucional',
              valor: '${resumen.porcentajeAsistencia.toStringAsFixed(1)} %',
              color: colorInasistencia(resumen.porcentajeInasistencia),
              detalle: '${resumen.sesiones} sesiones registradas',
            ),
            StatCard(
              icono: Icons.trending_down,
              etiqueta: 'Inasistencias',
              valor: '${resumen.inasistencias}',
              color: colorInasistencia(resumen.porcentajeInasistencia),
            ),
            StatCard(
              icono: Icons.warning_amber_rounded,
              etiqueta: 'Alumnos sobre el 30 %',
              valor: '${resumen.enRiesgo.length}',
              color: resumen.enRiesgo.isEmpty
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFC62828),
            ),
          ],
        ),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 2,
          anchoMinimo: 240,
          hijos: [
            AccionRapida(
              icono: Icons.bar_chart_outlined,
              titulo: 'Reportes institucionales',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.warning_amber_rounded,
              titulo: 'Casos en riesgo',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Reportes',
                    child: ReportesScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Inasistencia por curso',
          subtitulo: 'Periodo ${ctrl.academico.periodoEtiqueta}',
          hijo: resumen.porCurso.isEmpty
              ? Text(
                  'Aún no hay registros de asistencia.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : Column(
                  children: [
                    for (var i = 0; i < resumen.porCurso.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _FilaResumenCurso(
                        titulo: resumen.porCurso[i].cursoNombre,
                        subtitulo:
                            'Sección ${resumen.porCurso[i].seccionNombre} · ${resumen.porCurso[i].alumnos} alumnos · ${resumen.porCurso[i].inasistencias} inasistencias',
                        porcentaje: resumen.porCurso[i].porcentajeInasistencia,
                      ),
                    ],
                  ],
                ),
        ),
        if (resumen.enRiesgo.isNotEmpty)
          TarjetaSeccion(
            titulo: 'Alumnos que superan el umbral',
            subtitulo: 'Más del 30 % de inasistencias',
            hijo: Column(
              children: [
                for (var i = 0; i < resumen.enRiesgo.length && i < 5; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      child: Text(resumen.enRiesgo[i].alumno.iniciales),
                    ),
                    title: Text(resumen.enRiesgo[i].alumno.nombres),
                    subtitle: Text(resumen.enRiesgo[i].alumno.codigo),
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
      ],
    );
  }
}

class _DashboardSeguridad extends StatelessWidget {
  final Controladores ctrl;

  const _DashboardSeguridad({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final usuario = ctrl.auth.usuarioActual!;
    final ingresos = ctrl.campus.ingresosDelDia(DateTime.now());
    final visitantes = ctrl.campus.visitantesRecientes;
    return _CuerpoDashboard(
      hijos: [
        CabeceraUsuario(usuario: usuario),
        _Grid(
          hijos: [
            StatCard(
              icono: Icons.login_outlined,
              etiqueta: 'Ingresos al campus hoy',
              valor: '${ingresos.length}',
            ),
            StatCard(
              icono: Icons.how_to_reg_outlined,
              etiqueta: 'Visitantes dentro',
              valor: '${ctrl.campus.visitantesDentro()}',
              color: const Color(0xFFEF6C00),
            ),
            StatCard(
              icono: Icons.groups_outlined,
              etiqueta: 'Visitantes registrados hoy',
              valor: '${ctrl.campus.visitantesHoy()}',
            ),
          ],
        ),
        BannerNota(
          icono: Icons.wifi_off_outlined,
          texto: 'El puesto de control opera en modo local: los ingresos se guardan en el dispositivo y se sincronizarán al restablecerse la conexión.',
        ),
        _TituloSeccion('Acciones rápidas'),
        _Grid(
          columnasMax: 3,
          anchoMinimo: 220,
          hijos: [
            AccionRapida(
              icono: Icons.qr_code_scanner,
              titulo: 'Puesto de control',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Puesto de control',
                    child: PuestoControlScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.how_to_reg_outlined,
              titulo: 'Registrar visitante',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Visitantes',
                    child: RegistroVisitantesScreen(),
                  ),
                ),
              ),
            ),
            AccionRapida(
              icono: Icons.history,
              titulo: 'Consultar registros',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PaginaDetalle(
                    titulo: 'Registros',
                    child: RegistroIngresosScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),
        TarjetaSeccion(
          titulo: 'Últimos ingresos de hoy',
          hijo: ingresos.isEmpty
              ? Text(
                  'Aún no se registraron ingresos hoy.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              : Column(
                  children: [
                    for (var i = 0; i < ingresos.length && i < 5; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Icon(
                            ctrl.personas
                                    .usuarioPorId(ingresos[i].usuarioId)
                                    ?.rol
                                    .icono ??
                                Icons.person_outline,
                          ),
                        ),
                        title: Text(
                          ctrl.personas
                                  .usuarioPorId(ingresos[i].usuarioId)
                                  ?.nombres ??
                              'Usuario',
                        ),
                        subtitle: Text(fechaHoraCorta(ingresos[i].fechaHora)),
                        trailing: MetodoChip(metodo: ingresos[i].metodo),
                      ),
                    ],
                  ],
                ),
        ),
        if (visitantes.isNotEmpty)
          TarjetaSeccion(
            titulo: 'Visitantes recientes',
            hijo: Column(
              children: [
                for (var i = 0; i < visitantes.length && i < 3; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      child: Text(
                        visitantes[i].nombres.substring(0, 1).toUpperCase(),
                      ),
                    ),
                    title: Text(visitantes[i].nombres),
                    subtitle: Text(
                      '${visitantes[i].motivo} · ${visitantes[i].areaDestino}',
                    ),
                    trailing: Text(
                      visitantes[i].dentro ? 'Dentro' : 'Salió',
                      style: TextStyle(
                        color: visitantes[i].dentro
                            ? const Color(0xFFEF6C00)
                            : const Color(0xFF2E7D32),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
