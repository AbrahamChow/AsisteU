import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';
import 'justificaciones_screen.dart';

class InasistenciasScreen extends StatelessWidget {
  const InasistenciasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final estadisticas = ctrl.asistencia.estadisticasDe(usuario);
    final resumen = ctrl.asistencia.resumenDe(usuario);
    final totalSesiones = estadisticas.fold<int>(0, (a, e) => a + e.sesiones);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.gavel_outlined,
              texto: 'Reglamento Académico General: la asistencia es obligatoria (Art. 84) y superar el 30 % de inasistencias impide rendir las evaluaciones parciales (Art. 86).',
            ),
            const SizedBox(height: 14),
            TarjetaSeccion(
              titulo: 'Resumen general',
              subtitulo:
                  'Periodo ${ctrl.academico.periodoEtiqueta} · sesiones finalizadas',
              hijo: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${resumen.inasistencias}',
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorInasistencia(
                                resumen.porcentajeInasistencia,
                              ),
                            ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'inasistencias de ${resumen.sesiones} sesiones',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${resumen.porcentajeInasistencia.toStringAsFixed(1)} %',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorInasistencia(
                            resumen.porcentajeInasistencia,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (resumen.porcentajeInasistencia / 100).clamp(0, 1),
                      minHeight: 10,
                      color: colorInasistencia(resumen.porcentajeInasistencia),
                      backgroundColor: colorInasistencia(
                        resumen.porcentajeInasistencia,
                      ).withValues(alpha: 0.12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      _DatoResumen(
                        etiqueta: 'Asistidas',
                        valor: '${resumen.asistidas}',
                        color: const Color(0xFF2E7D32),
                      ),
                      _DatoResumen(
                        etiqueta: 'Justificadas',
                        valor: '${resumen.justificadas}',
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      _DatoResumen(
                        etiqueta: 'Inasistencias',
                        valor: '${resumen.inasistencias}',
                        color: const Color(0xFFC62828),
                      ),
                      _DatoResumen(
                        etiqueta: 'Límite',
                        valor: '30 %',
                        color: const Color(0xFFEF6C00),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (totalSesiones == 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.insights_outlined,
                    titulo: 'Aún no hay sesiones finalizadas',
                    mensaje: 'El acumulado se calculará cuando finalicen las primeras sesiones del periodo.',
                  ),
                ),
              )
            else ...[
              for (final estadistica in estadisticas) ...[
                _TarjetaCurso(
                  estadistica: estadistica,
                  usuario: usuario,
                  ctrl: ctrl,
                ),
                const SizedBox(height: 14),
              ],
            ],
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JustificacionesPage()),
              ),
              icon: const Icon(Icons.post_add_outlined),
              label: const Text('Presentar justificación de inasistencia'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatoResumen extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color color;

  const _DatoResumen({
    required this.etiqueta,
    required this.valor,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text('$etiqueta: ', style: Theme.of(context).textTheme.labelSmall),
        Text(
          valor,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

class _TarjetaCurso extends StatelessWidget {
  final EstadisticaCurso estadistica;
  final Usuario usuario;
  final Controladores ctrl;

  const _TarjetaCurso({
    required this.estadistica,
    required this.usuario,
    required this.ctrl,
  });

  @override
  Widget build(BuildContext context) {
    final tono = colorInasistencia(estadistica.porcentajeInasistencia);
    final seccion = ctrl.academico.seccionPorId(estadistica.seccionId);
    final docente = seccion == null
        ? null
        : ctrl.academico.docenteDeSeccion(seccion);
    return TarjetaSeccion(
      titulo:
          '${estadistica.cursoNombre} · Sección ${estadistica.seccionNombre}',
      subtitulo: docente == null ? null : 'Docente: ${docente.nombres}',
      accion: Text(
        '${estadistica.porcentajeInasistencia.toStringAsFixed(1)} %',
        style: TextStyle(
          color: tono,
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${estadistica.asistidas} asistidas · ${estadistica.justificadas} justificadas · ${estadistica.inasistencias} inasistencias de ${estadistica.sesiones} sesiones',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: (estadistica.porcentajeInasistencia / 100).clamp(0, 1),
              minHeight: 8,
              color: tono,
              backgroundColor: tono.withValues(alpha: 0.12),
            ),
          ),
          const SizedBox(height: 10),
          if (estadistica.sesiones == 0)
            Text(
              'Sin sesiones finalizadas en este curso.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else if (estadistica.porcentajeInasistencia >= 30)
            BannerNota(
              icono: Icons.error_outline,
              color: const Color(0xFFC62828),
              texto: 'Superaste el límite del 30 %. No podrías rendir las evaluaciones parciales mientras no se aprueben tus justificaciones.',
            )
          else if (estadistica.porcentajeInasistencia >= 20)
            BannerNota(
              icono: Icons.warning_amber_rounded,
              color: const Color(0xFFEF6C00),
              texto: 'Estás cerca del límite del 30 %. Justifica tus ausencias para no superarlo.',
            )
          else
            BannerNota(
              icono: Icons.check_circle_outline,
              color: const Color(0xFF2E7D32),
              texto: 'Dentro del límite reglamentario.',
            ),
        ],
      ),
    );
  }
}
