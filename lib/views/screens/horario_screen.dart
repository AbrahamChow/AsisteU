import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../core/fechas.dart';
import '../../models/models.dart';
import '../widgets.dart';

class HorarioScreen extends StatelessWidget {
  const HorarioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final ahora = DateTime.now();
    final bloques = ctrl.academico.bloquesDe(usuario);
    final hoy = ahora.weekday;
    final dias = <int>[
      for (var d = 1; d <= 6; d++)
        if (bloques.any((b) => b.diaSemana == d) || d == hoy) d,
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.event_available_outlined,
              texto:
                  'Horario vigente del periodo ${ctrl.academico.periodoEtiqueta}. Si no se puede confirmar el aula, el sistema muestra el destino más probable señalado como sugerencia.',
            ),
            const SizedBox(height: 14),
            if (bloques.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListaVacia(
                    icono: Icons.event_busy_outlined,
                    titulo: 'Sin horario registrado',
                    mensaje: 'No tienes bloques horarios asignados en este periodo. Consulta con Secretaría Académica.',
                  ),
                ),
              )
            else ...[
              if (!bloques.any((b) => b.diaSemana == hoy))
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: BannerNota(
                    icono: Icons.free_cancellation_outlined,
                    texto: 'Hoy no tienes sesiones programadas.',
                  ),
                ),
              for (final dia in dias) ...[
                _DiaHorario(
                  dia: dia,
                  esHoy: dia == hoy,
                  usuario: usuario,
                  ctrl: ctrl,
                  ahora: ahora,
                ),
                const SizedBox(height: 14),
              ],
            ],
            BannerNota(
              icono: Icons.cloud_off_outlined,
              texto: 'El horario se conserva disponible sin conexión. La sincronización con el ERP University se simula en este MVP.',
            ),
          ],
        ),
      ),
    );
  }
}

class _DiaHorario extends StatelessWidget {
  final int dia;
  final bool esHoy;
  final Usuario usuario;
  final Controladores ctrl;
  final DateTime ahora;

  const _DiaHorario({
    required this.dia,
    required this.esHoy,
    required this.usuario,
    required this.ctrl,
    required this.ahora,
  });

  @override
  Widget build(BuildContext context) {
    final bloques =
        ctrl.academico
            .bloquesDe(usuario)
            .where((b) => b.diaSemana == dia)
            .toList()
          ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
    return TarjetaSeccion(
      titulo: diasLargos[dia],
      accion: esHoy
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Hoy',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            )
          : null,
      hijo: bloques.isEmpty
          ? Text(
              'Sin sesiones programadas.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          : Column(
              children: [
                for (var i = 0; i < bloques.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _BloqueHorarioTile(
                    bloque: bloques[i],
                    esHoy: esHoy,
                    usuario: usuario,
                    ctrl: ctrl,
                    ahora: ahora,
                  ),
                ],
              ],
            ),
    );
  }
}

class _BloqueHorarioTile extends StatelessWidget {
  final BloqueHorario bloque;
  final bool esHoy;
  final Usuario usuario;
  final Controladores ctrl;
  final DateTime ahora;

  const _BloqueHorarioTile({
    required this.bloque,
    required this.esHoy,
    required this.usuario,
    required this.ctrl,
    required this.ahora,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final docente = seccion == null
        ? null
        : ctrl.academico.docenteDeSeccion(seccion);
    final inicio = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
      minutosDeHora(bloque.horaInicio) ~/ 60,
      minutosDeHora(bloque.horaInicio) % 60,
    );
    final fin = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
      minutosDeHora(bloque.horaFin) ~/ 60,
      minutosDeHora(bloque.horaFin) % 60,
    );
    final enCurso = esHoy && !ahora.isBefore(inicio) && !ahora.isAfter(fin);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bloque.horaInicio,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  bloque.horaFin,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          Container(
            width: 3,
            height: 64,
            margin: const EdgeInsets.only(right: 12, top: 2),
            decoration: BoxDecoration(
              color: enCurso ? const Color(0xFF2E7D32) : esquema.primary,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        curso?.nombre ?? 'Curso',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (enCurso)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E7D32)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'En curso',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF2E7D32),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Sección ${seccion?.nombre ?? '-'}${docente != null ? ' · ${docente.nombres}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                InfoAula(bloque: bloque),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
