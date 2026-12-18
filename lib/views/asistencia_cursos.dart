import 'package:flutter/material.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../controllers/controladores.dart';
import '../models/models.dart';
import 'widgets.dart';

/// Pide confirmación y elimina una asistencia registrada.
Future<void> eliminarAsistenciaConConfirmacion(
  BuildContext context,
  Asistencia asistencia,
  String nombre,
) async {
  final ctrl = Controladores.of(context);
  final ok = await confirmarAccion(
    context,
    titulo: 'Eliminar asistencia',
    mensaje:
        '¿Eliminar la asistencia de $nombre registrada a las '
        '${horaCorta(asistencia.horaRegistro)}? Quedará como falta y podrá '
        'volver a marcar si la clase sigue abierta.',
    confirmar: 'Eliminar',
    peligroso: true,
  );
  if (!ok || !context.mounted) return;
  final error = await ctrl.asistencia.eliminarAsistencia(asistencia.id);
  if (!context.mounted) return;
  avisar(context, error ?? 'Asistencia eliminada.', error: error != null);
}

/// Panel "Asistencia por curso": cada curso registrado del semestre con
/// quién marcó en cada una de sus clases.
class AsistenciaPorCurso extends StatelessWidget {
  const AsistenciaPorCurso({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final cursos = ctrl.asistencia.asistenciaPorCurso();
    final t = Theme.of(context).textTheme;
    return TarjetaSeccion(
      titulo: 'Asistencia por curso',
      subtitulo: cursos.isEmpty
          ? 'Aún no hay cursos registrados en ${ctrl.academico.periodoActual}.'
          : '${cursos.length} ${cursos.length == 1 ? 'curso registrado' : 'cursos registrados'} '
                'en ${ctrl.academico.periodoActual} · toca uno para ver quién marcó',
      hijo: cursos.isEmpty
          ? Text(
              'Cuando registres cursos con su horario, aquí verás qué alumnos marcaron asistencia.',
              style: t.bodySmall,
            )
          : Column(
              children: [
                for (var i = 0; i < cursos.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _CursoAsistencia(
                    key: ValueKey(cursos[i].seccion.id),
                    dato: cursos[i],
                    abierto: false,
                  ),
                ],
              ],
            ),
    );
  }
}

class _CursoAsistencia extends StatefulWidget {
  const _CursoAsistencia({
    super.key,
    required this.dato,
    required this.abierto,
  });

  final AsistenciaCurso dato;
  final bool abierto;

  @override
  State<_CursoAsistencia> createState() => _CursoAsistenciaState();
}

class _CursoAsistenciaState extends State<_CursoAsistencia> {
  late bool _abierto = widget.abierto;
  int _sesion = 0;

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final esquema = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final dato = widget.dato;
    final sesiones = dato.sesiones;
    final indice = sesiones.isEmpty ? 0 : _sesion.clamp(0, sesiones.length - 1);
    final sesion = sesiones.isEmpty ? null : sesiones[indice];
    final registros = sesion == null
        ? const <RegistroSesion>[]
        : ctrl.asistencia.asistenciaDeSesion(sesion);
    final presentes = registros
        .where((r) => r.estado == EstadoAsistencia.asistio)
        .length;
    final horario = ctrl.academico
        .bloquesDeSeccion(dato.seccion.id)
        .map((b) => '${diasCortos[b.diaSemana]} ${b.horaInicio}')
        .join(', ');
    final nombre =
        '${dato.curso?.nombre ?? 'Curso'}'
        '${dato.seccion.nombre == 'A' ? '' : ' · Sección ${dato.seccion.nombre}'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _abierto = !_abierto),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: esquema.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.menu_book_outlined,
                    size: 20,
                    color: esquema.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        [
                          if (horario.isNotEmpty) horario,
                          dato.docente?.nombres ?? 'Sin docente',
                        ].join('  ·  '),
                        style: t.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (sesion != null)
                  Pastilla(
                    '$presentes de ${registros.length} · ${fechaCorta(sesion.fecha)}',
                    color: registros.isNotEmpty && presentes == registros.length
                        ? AppColores.exito
                        : esquema.primary,
                  )
                else
                  Pastilla('Sin clases aún', color: esquema.onSurfaceVariant),
                const SizedBox(width: 4),
                Icon(
                  _abierto ? Icons.expand_less : Icons.expand_more,
                  color: esquema.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        if (_abierto)
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 0, 4, 14),
            child: sesion == null
                ? Text(
                    'Este curso todavía no tiene clases dictadas en el semestre.',
                    style: t.bodySmall,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SelectorClase(
                        sesiones: sesiones,
                        indice: indice,
                        onCambiar: (i) => setState(() => _sesion = i),
                      ),
                      const SizedBox(height: 6),
                      if (dato.docente != null)
                        _FilaMarca(
                          nombre: dato.docente!.nombres,
                          detalle: 'Docente',
                          estado: EstadoAsistencia.falto,
                          asistencia: ctrl.asistencia.asistenciaDe(
                            dato.docente!.id,
                            sesion.bloque.id,
                            sesion.fecha,
                          ),
                        ),
                      if (registros.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No hay alumnos matriculados en este curso.',
                            style: t.bodySmall,
                          ),
                        ),
                      for (final r in _ordenar(registros))
                        _FilaMarca(
                          nombre: r.alumno.nombres,
                          detalle: r.alumno.codigo,
                          estado: r.estado,
                          asistencia: r.asistencia,
                        ),
                    ],
                  ),
          ),
      ],
    );
  }

  List<RegistroSesion> _ordenar(List<RegistroSesion> registros) =>
      [...registros]..sort((a, b) {
        final e = a.estado.index.compareTo(b.estado.index);
        return e != 0 ? e : a.alumno.nombres.compareTo(b.alumno.nombres);
      });
}

/// Elige qué clase del curso revisar (la más reciente primero).
class _SelectorClase extends StatelessWidget {
  const _SelectorClase({
    required this.sesiones,
    required this.indice,
    required this.onCambiar,
  });

  final List<SesionDictada> sesiones;
  final int indice;
  final ValueChanged<int> onCambiar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = sesiones[indice];
    return Row(
      children: [
        Expanded(
          child: Text(
            'Clase del ${fechaLarga(s.fecha).toLowerCase()} · ${rangoBloque(s.bloque)}'
            ' · ${s.bloque.aulaPorConfirmar ? 'Aula por asignar' : ubicacionAula(s.bloque)}',
            style: t.labelLarge,
          ),
        ),
        IconButton(
          tooltip: 'Clase anterior',
          onPressed: indice < sesiones.length - 1
              ? () => onCambiar(indice + 1)
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Clase siguiente',
          onPressed: indice > 0 ? () => onCambiar(indice - 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Fila de una persona en la clase: estado, hora de marcado y eliminar.
class _FilaMarca extends StatelessWidget {
  const _FilaMarca({
    required this.nombre,
    required this.detalle,
    required this.estado,
    required this.asistencia,
  });

  final String nombre;
  final String detalle;
  final EstadoAsistencia estado;
  final Asistencia? asistencia;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final marco = asistencia != null;
    final justificado = !marco && estado == EstadoAsistencia.justificado;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: t.bodyMedium),
                Text(detalle, style: t.bodySmall),
              ],
            ),
          ),
          SizedBox(
            width: 140,
            child: Pastilla(
              marco
                  ? 'Marcó ${horaCorta(asistencia!.horaRegistro)}'
                  : justificado
                  ? 'Justificado'
                  : 'Sin marcar',
              color: marco
                  ? AppColores.exito
                  : justificado
                  ? AppColores.info
                  : AppColores.aviso,
              conPunto: true,
            ),
          ),
          SizedBox(
            width: 44,
            child: marco
                ? IconButton(
                    tooltip: 'Eliminar asistencia',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: AppColores.peligro,
                    onPressed: () => eliminarAsistenciaConConfirmacion(
                      context,
                      asistencia!,
                      nombre,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
