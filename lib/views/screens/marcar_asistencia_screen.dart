import 'package:flutter/material.dart';

import '../../core/helpers.dart';
import '../../controllers/controladores.dart';
import '../../models/models.dart';
import '../widgets.dart';

class MarcarAsistenciaScreen extends StatefulWidget {
  const MarcarAsistenciaScreen({super.key});

  @override
  State<MarcarAsistenciaScreen> createState() => _MarcarAsistenciaScreenState();
}

class _MarcarAsistenciaScreenState extends State<MarcarAsistenciaScreen> {
  String? _bloqueSeleccionadoId;
  MetodoMarcado _metodo = MetodoMarcado.biometria;
  String? _mensajeExito;

  Future<void> _marcar(
    Controladores ctrl,
    Usuario usuario,
    BloqueProgramado sesion,
  ) async {
    final confirmado = await dialogoVerificacion(
      context,
      icono: _metodo.icono,
      titulo: _metodo == MetodoMarcado.biometria
          ? 'Verificación biométrica'
          : 'Lectura de código QR',
      descripcion: _metodo == MetodoMarcado.biometria
          ? 'Coloca tu huella dactilar o mira a la cámara del dispositivo. En este MVP la lectura biométrica se simula y la identidad se confirma localmente.'
          : 'Acerca el código QR del aula a la cámara. En este MVP el escaneo se simula y se valida el código de la sesión.',
      boton: _metodo == MetodoMarcado.biometria
          ? 'Verificar huella'
          : 'Escanear QR',
    );
    if (!confirmado || !mounted) return;

    final resultado = await ctrl.asistencia.marcarAsistencia(
      usuario,
      sesion,
      _metodo,
    );
    if (!mounted) return;
    setState(() {
      _mensajeExito = resultado.exito ? resultado.mensaje : null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(resultado.mensaje),
        backgroundColor: resultado.exito
            ? null
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final usuario = ctrl.auth.usuarioActual;
    if (usuario == null) return const SizedBox.shrink();
    final ahora = DateTime.now();
    final sesionesHoy = ctrl.academico.bloquesProgramadosDelDia(usuario, ahora);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BannerNota(
              icono: Icons.verified_user_outlined,
              texto: 'Todo marcado requiere verificar la identidad y solo se habilita dentro de la ventana horaria: desde 20 minutos antes del inicio hasta el fin de la sesión.',
            ),
            const SizedBox(height: 14),
            if (sesionesHoy.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ListaVacia(
                    icono: Icons.event_busy_outlined,
                    titulo: 'No tienes sesiones programadas hoy',
                    mensaje: 'Revisa tu horario semanal. Si faltaste a una sesión anterior, puedes presentar una justificación.',
                  ),
                ),
              )
            else
              ..._contenido(context, ctrl, usuario, sesionesHoy, ahora),
          ],
        ),
      ),
    );
  }

  List<Widget> _contenido(
    BuildContext context,
    Controladores ctrl,
    Usuario usuario,
    List<BloqueProgramado> sesionesHoy,
    DateTime ahora,
  ) {
    BloqueProgramado? seleccionada;
    final indiceSeleccionado = sesionesHoy.indexWhere(
      (s) => s.bloque.id == _bloqueSeleccionadoId,
    );
    if (indiceSeleccionado >= 0) {
      seleccionada = sesionesHoy[indiceSeleccionado];
    } else {
      seleccionada = ctrl.academico.bloqueEnCurso(usuario, ahora);
      if (seleccionada == null) {
        final proxima = sesionesHoy.indexWhere((s) => s.fin.isAfter(ahora));
        seleccionada = proxima >= 0 ? sesionesHoy[proxima] : sesionesHoy.first;
      }
    }
    final bloque = seleccionada.bloque;
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final docente = seccion == null
        ? null
        : ctrl.academico.docenteDeSeccion(seccion);
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final registro = ctrl.asistencia.asistenciaDe(usuario.id, bloque.id, hoy);
    final ventana = ctrl.asistencia.ventanaAbierta(seleccionada, ahora);
    final puedeMarcar = registro == null && ventana;
    final estadistica = seccion == null
        ? null
        : ctrl.asistencia.estadisticaCurso(usuario, seccion);

    return [
      TarjetaSeccion(
        titulo: 'Sesión seleccionada',
        accion: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            rangoBloque(bloque),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        hijo: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              curso?.nombre ?? 'Curso',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Sección ${seccion?.nombre ?? '-'} · ${diasLargos[bloque.diaSemana]} · Periodo ${seccion?.periodo ?? ctrl.academico.periodoEtiqueta}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (docente != null) ...[
              const SizedBox(height: 2),
              Text(
                'Docente: ${docente.nombres}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 10),
            InfoAula(bloque: bloque),
            const SizedBox(height: 12),
            if (registro != null)
              BannerNota(
                icono: Icons.verified_outlined,
                color: const Color(0xFF2E7D32),
                texto:
                    'Asistencia ya registrada a las ${horaCorta(registro.horaRegistro)} mediante ${registro.metodo.etiqueta}.',
              )
            else if (!ventana)
              BannerNota(
                icono: Icons.schedule_outlined,
                color: const Color(0xFFEF6C00),
                texto:
                    'La ventana de marcado está cerrada para esta sesión (${bloque.horaInicio} – ${bloque.horaFin}). Fuera de ella solo procede justificar la inasistencia.',
              )
            else
              BannerNota(
                icono: Icons.lock_open_outlined,
                color: const Color(0xFF2E7D32),
                texto:
                    'Ventana de marcado abierta hasta las ${bloque.horaFin}. Selecciona tu método de verificación.',
              ),
            if (registro == null) ...[
              const SizedBox(height: 14),
              Text(
                'Método de marcado',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.fingerprint, size: 18),
                    label: const Text('Huella / Rostro'),
                    selected: _metodo == MetodoMarcado.biometria,
                    onSelected: (_) =>
                        setState(() => _metodo = MetodoMarcado.biometria),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.qr_code_2_outlined, size: 18),
                    label: const Text('Código QR'),
                    selected: _metodo == MetodoMarcado.qr,
                    onSelected: (_) =>
                        setState(() => _metodo = MetodoMarcado.qr),
                  ),
                ],
              ),
              if (!ventana) ...[
                const SizedBox(height: 4),
                Text(
                  'El marcado se habilita ${AsistenciaController.minutosAnticipacion} minutos '
                  'antes del inicio (${horaCorta(ctrl.asistencia.aperturaDe(seleccionada))}) '
                  'y cierra al terminar la clase.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: puedeMarcar
                    ? () => _marcar(ctrl, usuario, seleccionada!)
                    : null,
                icon: Icon(_metodo.icono),
                label: Text(
                  _metodo == MetodoMarcado.biometria
                      ? 'Verificar huella y marcar'
                      : 'Escanear QR y marcar',
                ),
              ),
            ],
            if (_mensajeExito != null) ...[
              const SizedBox(height: 12),
              BannerNota(
                icono: Icons.check_circle_outline,
                color: const Color(0xFF2E7D32),
                texto: _mensajeExito!,
              ),
            ],
          ],
        ),
      ),
      if (estadistica != null && seccion != null) ...[
        const SizedBox(height: 14),
        TarjetaSeccion(
          titulo: 'Acumulado del curso',
          subtitulo: 'Sesiones finalizadas · ${estadistica.cursoNombre}',
          hijo: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${estadistica.inasistencias} inasistencias de ${estadistica.sesiones} sesiones',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    '${estadistica.porcentajeInasistencia.toStringAsFixed(1)} %',
                    style: TextStyle(
                      color: colorInasistencia(
                        estadistica.porcentajeInasistencia,
                      ),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (estadistica.porcentajeInasistencia / 100).clamp(0, 1),
                  minHeight: 8,
                  color: colorInasistencia(estadistica.porcentajeInasistencia),
                  backgroundColor: colorInasistencia(
                    estadistica.porcentajeInasistencia,
                  ).withValues(alpha: 0.12),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Límite reglamentario: 30 % de inasistencias (Art. 86).',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      TarjetaSeccion(
        titulo: 'Todas las sesiones de hoy',
        subtitulo: fechaLarga(ahora),
        hijo: Column(
          children: [
            for (var i = 0; i < sesionesHoy.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _SesionDelDia(
                sesion: sesionesHoy[i],
                seleccionada: sesionesHoy[i].bloque.id == bloque.id,
                ctrl: ctrl,
                usuario: usuario,
                ahora: ahora,
                onTap: () => setState(() {
                  _bloqueSeleccionadoId = sesionesHoy[i].bloque.id;
                  _mensajeExito = null;
                }),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

class _SesionDelDia extends StatelessWidget {
  final BloqueProgramado sesion;
  final bool seleccionada;
  final Controladores ctrl;
  final Usuario usuario;
  final DateTime ahora;
  final VoidCallback onTap;

  const _SesionDelDia({
    required this.sesion,
    required this.seleccionada,
    required this.ctrl,
    required this.usuario,
    required this.ahora,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bloque = sesion.bloque;
    final seccion = ctrl.academico.seccionDeBloque(bloque);
    final curso = seccion == null
        ? null
        : ctrl.academico.cursoDeSeccion(seccion);
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final registro = ctrl.asistencia.asistenciaDe(usuario.id, bloque.id, hoy);

    late final String estado;
    late final Color color;
    if (registro != null) {
      estado = 'Registrada';
      color = const Color(0xFF2E7D32);
    } else if (ahora.isAfter(sesion.fin)) {
      estado = 'Finalizada';
      color = Theme.of(context).colorScheme.outline;
    } else if (!ahora.isBefore(sesion.inicio)) {
      estado = 'En curso';
      color = const Color(0xFF2E7D32);
    } else if (!ahora.isBefore(
      sesion.inicio.subtract(const Duration(minutes: 30)),
    )) {
      estado = 'Ventana abierta';
      color = const Color(0xFFEF6C00);
    } else {
      estado = 'Próxima';
      color = Theme.of(context).colorScheme.primary;
    }

    return ListTile(
      selected: seleccionada,
      selectedTileColor: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Text(
          bloque.horaInicio.substring(0, 2),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
      ),
      title: Text(
        curso?.nombre ?? 'Curso',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${rangoBloque(bloque)} · Aula ${bloque.aula}${bloque.aulaPorConfirmar ? ' (sugerencia)' : ''}',
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          estado,
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
