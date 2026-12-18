import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/helpers.dart';
import '../../../core/theme.dart';
import '../../../controllers/controladores.dart';
import '../../../models/models.dart';
import '../../rostro_dialog.dart';
import '../../widgets.dart';

/// Listado de Personal (alumnos == false) o de Alumnos (alumnos == true).
class PersonasTab extends StatefulWidget {
  const PersonasTab({super.key, required this.alumnos});

  final bool alumnos;

  @override
  State<PersonasTab> createState() => _PersonasTabState();
}

class _PersonasTabState extends State<PersonasTab>
    with AutomaticKeepAliveClientMixin {
  String _busqueda = '';
  String? _carrera;
  Rol? _rol;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(RostrosEnrolados.refrescar());
  }

  bool _coincide(Usuario u) {
    final q = _busqueda.trim().toLowerCase();
    if (_carrera != null && u.escuela != _carrera) return false;
    if (_rol != null && u.rol != _rol) return false;
    if (q.isEmpty) return true;
    return u.nombres.toLowerCase().contains(q) ||
        u.dni.contains(q) ||
        u.codigo.toLowerCase().contains(q) ||
        u.correo.toLowerCase().contains(q);
  }

  Future<void> _abrir(Usuario? persona) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          FichaPersonaPage(persona: persona, esAlumno: widget.alumnos),
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ctrl = Controladores.watch(context);
    final base = widget.alumnos
        ? ctrl.personas.alumnos
        : ctrl.personas.personal;
    final lista = base.where(_coincide).toList();
    final carreras = [for (final e in ctrl.academico.escuelas) e.nombre]
      ..sort();
    final nuevo = widget.alumnos ? 'Agregar alumno' : 'Agregar personal';

    return ValueListenableBuilder<Set<String>?>(
      valueListenable: RostrosEnrolados.dnis,
      builder: (context, rostros, _) {
        return CuerpoPagina(
          hijos: [
            BarraListado(
              pista: 'Buscar por nombre, DNI o código',
              onBuscar: (v) => setState(() => _busqueda = v),
              filtros: [
                if (widget.alumnos && carreras.length > 1)
                  _Filtro<String>(
                    etiqueta: 'Todas las carreras',
                    valor: _carrera,
                    opciones: {for (final c in carreras) c: c},
                    onChanged: (v) => setState(() => _carrera = v),
                  ),
                if (!widget.alumnos && base.isNotEmpty)
                  _Filtro<Rol>(
                    etiqueta: 'Todos los cargos',
                    valor: _rol,
                    opciones: {
                      for (final r in Rol.values)
                        if (r != Rol.alumno) r: r.etiquetaCorta,
                    },
                    onChanged: (v) => setState(() => _rol = v),
                  ),
              ],
              accion: FilledButton.icon(
                onPressed: () => _abrir(null),
                icon: const Icon(Icons.add, size: 18),
                label: Text(nuevo),
              ),
            ),
            if (lista.isEmpty)
              EstadoVacio(
                icono: widget.alumnos
                    ? Icons.school_outlined
                    : Icons.badge_outlined,
                titulo: base.isEmpty
                    ? (widget.alumnos
                          ? 'Todavía no hay alumnos'
                          : 'Todavía no hay personal')
                    : 'No hay coincidencias',
                mensaje: base.isEmpty
                    ? (widget.alumnos
                          ? 'Agrega a cada alumno con su DNI y captura su rostro para que el kiosco lo reconozca.'
                          : 'Agrega docentes, administrativos y seguridad. A los docentes luego les asignas sus cursos.')
                    : 'Revisa lo que escribiste en la búsqueda.',
                textoAccion: base.isEmpty ? nuevo : null,
                onAccion: base.isEmpty ? () => _abrir(null) : null,
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    lista.length == base.length
                        ? '${base.length} ${widget.alumnos ? (base.length == 1 ? 'alumno' : 'alumnos') : (base.length == 1 ? 'persona' : 'personas')}'
                        : '${lista.length} de ${base.length}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppEspacio.sm),
                  _tabla(ctrl, lista, rostros),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _tabla(Controladores ctrl, List<Usuario> lista, Set<String>? rostros) {
    final alumnos = widget.alumnos;
    return TablaDatos(
      columnas: [
        const ColumnaTabla('Nombre', flex: 4),
        const ColumnaTabla('DNI', flex: 2),
        alumnos
            ? const ColumnaTabla('Carrera', flex: 3)
            : const ColumnaTabla('Cargo', flex: 2),
        ColumnaTabla('Cursos ${ctrl.academico.periodoActual}', flex: 2),
        const ColumnaTabla('Rostro', flex: 2),
      ],
      filas: [
        for (final p in lista)
          FilaTabla(onTap: () => _abrir(p), [
            Row(
              children: [
                AvatarPersona(usuario: p, radio: 15),
                const SizedBox(width: AppEspacio.md),
                Expanded(
                  child: CeldaTexto(
                    p.nombres,
                    secundario: p.codigo,
                    fuerte: true,
                  ),
                ),
              ],
            ),
            CeldaTexto(p.dni),
            alumnos
                ? CeldaTexto(p.escuela.isEmpty ? '—' : p.escuela)
                : Pastilla.rol(p.rol),
            _celdaCursos(ctrl, p),
            _celdaRostro(rostros, p),
          ]),
      ],
    );
  }

  Widget _celdaCursos(Controladores ctrl, Usuario p) {
    if (p.rol != Rol.alumno && p.rol != Rol.docente) {
      return const CeldaTexto('—');
    }
    final n = p.rol == Rol.alumno
        ? ctrl.academico.matriculasDeAlumno(p.id).length
        : ctrl.academico.seccionesDeDocente(p.id).length;
    return CeldaTexto(
      n == 0 ? 'Ninguno' : '$n',
      color: n == 0 ? Theme.of(context).colorScheme.onSurfaceVariant : null,
    );
  }

  Widget _celdaRostro(Set<String>? rostros, Usuario p) {
    if (rostros == null) return const CeldaTexto('…');
    final tiene = rostros.contains(p.dni);
    return Pastilla(
      tiene ? 'Registrado' : 'Falta',
      color: tiene ? AppColores.exito : AppColores.aviso,
      conPunto: true,
    );
  }
}

class _Filtro<T> extends StatelessWidget {
  const _Filtro({
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.onChanged,
  });

  final String etiqueta;
  final T? valor;
  final Map<T, String> opciones;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<T?>(
        initialValue: valor,
        isExpanded: true,
        items: [
          DropdownMenuItem<T?>(value: null, child: Text(etiqueta)),
          for (final e in opciones.entries)
            DropdownMenuItem<T?>(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Ficha (alta / edición) de una persona
// -----------------------------------------------------------------------------

class FichaPersonaPage extends StatefulWidget {
  const FichaPersonaPage({super.key, this.persona, required this.esAlumno});

  final Usuario? persona;
  final bool esAlumno;

  @override
  State<FichaPersonaPage> createState() => _FichaPersonaPageState();
}

class _FichaPersonaPageState extends State<FichaPersonaPage> {
  final _form = GlobalKey<FormState>();
  late final Controladores _ctrl = Controladores.of(context);
  late String? _id = widget.persona?.id;

  late final _dni = TextEditingController(text: widget.persona?.dni ?? '');
  late final _nombres = TextEditingController(
    text: widget.persona?.nombres ?? '',
  );
  late final _correo = TextEditingController(
    text: widget.persona?.correo.endsWith('@sin-correo.local') ?? false
        ? ''
        : widget.persona?.correo ?? '',
  );
  late final _telefono = TextEditingController(
    text: widget.persona?.telefono ?? '',
  );
  late final _codigo = TextEditingController(
    text:
        widget.persona == null || widget.persona!.codigo == widget.persona!.dni
        ? ''
        : widget.persona!.codigo,
  );
  final _password = TextEditingController();

  late Rol _rol =
      widget.persona?.rol ?? (widget.esAlumno ? Rol.alumno : Rol.docente);
  late String _carrera =
      widget.persona?.escuela ??
      (_ctrl.academico.escuelas.length == 1
          ? _ctrl.academico.escuelas.first.nombre
          : '');
  late String _sedeId = _sedeInicial();
  late bool _acceso = widget.persona?.acceso ?? false;
  late Set<String> _cursos = _cursosActuales();
  bool _guardando = false;
  String? _error;

  /// Paso visible y el más lejano al que ya se llegó (en edición, todos).
  int _paso = 0;
  late int _alcanzado = widget.persona == null ? 0 : 99;

  Usuario? get _persona =>
      _id == null ? null : _ctrl.personas.usuarioPorId(_id!);

  bool get _llevaCursos => _rol == Rol.alumno || _rol == Rol.docente;

  /// Alumnos y docentes deben tener filial: solo pueden estar en una.
  bool get _filialObligatoria => _llevaCursos;

  List<String> get _pasos => [
    'Datos personales',
    widget.esAlumno ? 'Filial y carrera' : 'Cargo y filial',
    if (_llevaCursos) 'Cursos',
    'Rostro y acceso',
  ];

  String _sedeInicial() {
    final p = widget.persona;
    if (p != null) return _ctrl.academico.sedeDePersona(p);
    if (_ctrl.academico.sedes.length == 1) {
      return _ctrl.academico.sedes.first.id;
    }
    return '';
  }

  Set<String> _cursosActuales() {
    final p = widget.persona;
    if (p == null) return {};
    if (p.rol == Rol.alumno) {
      return _ctrl.academico.matriculasDeAlumno(p.id).map((s) => s.id).toSet();
    }
    if (p.rol == Rol.docente) {
      return _ctrl.academico.seccionesDeDocente(p.id).map((s) => s.id).toSet();
    }
    return {};
  }

  @override
  void initState() {
    super.initState();
    _dni.addListener(_revisarDni);
  }

  /// Persona que ya tiene el DNI escrito (otra que la de esta ficha).
  Usuario? _duenoDni;

  void _revisarDni() {
    final dni = _dni.text.trim();
    Usuario? dueno;
    if (dni.length == 8) {
      for (final u in _ctrl.personas.usuarios) {
        if (u.dni == dni && u.id != _id) {
          dueno = u;
          break;
        }
      }
    }
    if (dueno?.id == _duenoDni?.id) return;
    setState(() {
      _duenoDni = dueno;
      // El aviso de abajo explica el choque mejor que el error de guardar.
      if (dueno != null) _error = null;
    });
  }

  /// Abre la ficha de quien ya tiene ese DNI, con sus datos cargados, para
  /// actualizarla en lugar de crear (o pisar) otra.
  void _abrirFichaDe(Usuario persona) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => FichaPersonaPage(
          persona: persona,
          esAlumno: persona.rol == Rol.alumno,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _dni.removeListener(_revisarDni);
    for (final c in [_dni, _nombres, _correo, _telefono, _codigo, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Cambia la filial y descarta la carrera y los cursos de otra filial.
  void _cambiarFilial(String sedeId) {
    setState(() {
      _sedeId = sedeId;
      final sedeCarrera = _ctrl.academico.sedeDeCarrera(_carrera);
      if (sedeCarrera.isNotEmpty && sedeCarrera != sedeId) _carrera = '';
      _cursos.removeWhere((id) {
        final s = _ctrl.academico.seccionPorId(id);
        if (s == null) return true;
        final delCurso = _ctrl.academico.sedeDeSeccion(s);
        return delCurso.isNotEmpty && delCurso != sedeId;
      });
    });
  }

  void _irA(int destino) {
    if (destino == _paso) return;
    if (destino > _paso) {
      if (!_form.currentState!.validate()) return;
      if (destino > _alcanzado + 1 && widget.persona == null) return;
    }
    setState(() {
      _paso = destino;
      if (_paso > _alcanzado) _alcanzado = _paso;
      _error = null;
    });
  }

  Future<bool> _guardar({bool cerrar = true}) async {
    if (!_form.currentState!.validate()) return false;
    if (_filialObligatoria && _sedeId.isEmpty) {
      setState(() {
        _error = 'Elige la filial en el paso "${_pasos[1]}".';
      });
      return false;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final anterior = _persona;
    final quiereClave =
        _acceso &&
        (anterior == null || !anterior.acceso || _password.text.isNotEmpty);
    final r = await _ctrl.personas.guardarPersona(
      id: _id,
      dni: _dni.text,
      nombres: _nombres.text,
      correo: _correo.text,
      codigo: _codigo.text.trim().isEmpty ? _dni.text.trim() : _codigo.text,
      rol: _rol,
      escuela: _carrera,
      telefono: _telefono.text,
      sedeId: _sedeId,
      password: quiereClave ? _password.text : null,
    );
    if (r.error != null) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = r.error;
        });
      }
      return false;
    }
    _id = r.id;
    if (!_acceso && (anterior?.acceso ?? false)) {
      await _ctrl.personas.quitarAcceso(_id!);
    }
    String? errorCursos;
    if (_rol == Rol.alumno) {
      errorCursos = await _ctrl.academico.matricularAlumno(
        _id!,
        _cursos.toList(),
      );
    } else if (_rol == Rol.docente) {
      errorCursos = await _ctrl.academico.asignarCursosDocente(
        _id!,
        _cursos.toList(),
      );
    }
    if (!mounted) return true;
    setState(() {
      _guardando = false;
      _password.clear();
      _error = errorCursos;
    });
    if (errorCursos != null) return false;
    if (!cerrar) return true;

    // Alta nueva: ofrecer el siguiente paso natural, capturar el rostro.
    final sinRostro =
        !(RostrosEnrolados.dnis.value?.contains(_dni.text.trim()) ?? false);
    if (anterior == null && sinRostro) {
      final ahora = await confirmarAccion(
        context,
        titulo: 'Registro guardado',
        mensaje:
            '¿Quieres capturar ahora el rostro de ${_nombres.text.trim().split(' ').first}? '
            'Así el kiosco podrá reconocerlo.',
        confirmar: 'Capturar rostro',
      );
      if (ahora && mounted && _persona != null) {
        await enrolarRostro(context, _persona!);
      }
    }
    if (!mounted) return true;
    Navigator.of(context).pop();
    avisar(
      context,
      anterior == null ? 'Registro guardado.' : 'Cambios guardados.',
    );
    return true;
  }

  Future<void> _rostro() async {
    if (_persona == null || _dni.text.trim() != _persona!.dni) {
      final ok = await _guardar(cerrar: false);
      if (!ok || !mounted) return;
    }
    final persona = _persona;
    if (persona == null) return;
    final enrolado = await enrolarRostro(context, persona);
    if (enrolado && mounted) avisar(context, 'Rostro registrado.');
  }

  Future<void> _eliminar() async {
    final persona = _persona;
    if (persona == null) return;
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar a ${persona.nombres}',
      mensaje: 'Esta acción no se puede deshacer.',
      confirmar: 'Eliminar',
      peligroso: true,
    );
    if (!ok) return;
    final error = await _ctrl.personas.eliminarPersona(persona.id);
    if (!mounted) return;
    if (error != null) {
      avisar(context, error, error: true);
      return;
    }
    Navigator.of(context).pop();
    avisar(context, 'Registro eliminado.');
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Controladores.watch(context);
    final nuevo = _id == null;
    final titulo = nuevo
        ? (widget.esAlumno ? 'Nuevo alumno' : 'Nuevo personal')
        : (_persona?.nombres ?? 'Ficha');
    final esquema = Theme.of(context).colorScheme;
    final pasos = _pasos;
    if (_paso >= pasos.length) _paso = pasos.length - 1;
    final amplio = MediaQuery.sizeOf(context).width >= 1000;

    final tarjeta = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: esquema.outlineVariant),
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pasos[_paso],
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              _descripcionPaso(pasos[_paso]),
              style: TextStyle(color: esquema.onSurfaceVariant, fontSize: 14),
            ),
            const SizedBox(height: 18),
            if (_duenoDni case final dueno?) ...[
              BannerNota(
                icono: Icons.person_search_outlined,
                texto:
                    'El DNI ${dueno.dni} ya está registrado a nombre de '
                    '${dueno.nombres} (${dueno.rol.etiqueta}). Carga su ficha '
                    'para ver y actualizar sus datos.',
                color: esquema.primary,
                accion: FilledButton.tonalIcon(
                  onPressed: () => _abrirFichaDe(dueno),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Cargar sus datos'),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (_error != null) ...[
              BannerNota(
                icono: Icons.error_outline,
                texto: _error!,
                color: esquema.error,
              ),
              const SizedBox(height: 14),
            ],
            _contenidoPaso(ctrl, pasos[_paso]),
            const SizedBox(height: 20),
            Divider(color: esquema.outlineVariant),
            const SizedBox(height: 14),
            _botones(pasos, nuevo),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: Text(titulo),
        actions: [
          if (!nuevo)
            TextButton(
              onPressed: _guardando ? null : _eliminar,
              style: TextButton.styleFrom(foregroundColor: esquema.error),
              child: const Text('Eliminar'),
            ),
          const SizedBox(width: AppEspacio.sm),
        ],
      ),
      body: SizedBox.expand(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: amplio ? 28 : 16,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                children: [
                  _IndicadorPasos(
                    pasos: pasos,
                    actual: _paso,
                    alcanzado: _alcanzado,
                    onTap: _irA,
                  ),
                  const SizedBox(height: 18),
                  if (amplio)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: tarjeta),
                        const SizedBox(width: 20),
                        SizedBox(width: 300, child: _vistaPrevia(ctrl)),
                      ],
                    )
                  else
                    tarjeta,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _descripcionPaso(String paso) => switch (paso) {
    'Datos personales' => 'Identificación y contacto.',
    'Filial y carrera' =>
      'El alumno pertenece a una sola filial y lleva cursos de su carrera.',
    'Cargo y filial' => 'El cargo define qué podrá hacer en AsisteU. Docentes y personal pertenecen a una sola filial.',
    'Cursos' =>
      _rol == Rol.alumno
          ? 'Solo se muestran los cursos de su filial y carrera en ${_ctrl.academico.periodoActual}.'
          : 'Solo se muestran los cursos de su filial en ${_ctrl.academico.periodoActual}.',
    _ => 'Último paso: rostro para el kiosco y acceso al sistema.',
  };

  Widget _contenidoPaso(Controladores ctrl, String paso) => switch (paso) {
    'Datos personales' => _seccionDatos(),
    'Cursos' => _seccionCursos(ctrl),
    'Rostro y acceso' => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _seccionRostro(),
        const SizedBox(height: 22),
        _seccionAcceso(),
      ],
    ),
    _ => _seccionInstitucional(ctrl),
  };

  Widget _botones(List<String> pasos, bool nuevo) {
    final ultimo = _paso == pasos.length - 1;
    final guardar = FilledButton.icon(
      onPressed: _guardando ? null : () => _guardar(),
      icon: _guardando
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check, size: 18),
      label: Text(
        nuevo
            ? (widget.esAlumno ? 'Guardar alumno' : 'Guardar personal')
            : 'Guardar cambios',
      ),
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: 10,
      children: [
        _paso == 0
            ? TextButton(
                onPressed: _guardando ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              )
            : OutlinedButton.icon(
                onPressed: _guardando ? null : () => _irA(_paso - 1),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Atrás'),
              ),
        Wrap(
          spacing: 10,
          children: [
            if (!nuevo && !ultimo)
              OutlinedButton(
                onPressed: _guardando ? null : () => _guardar(),
                child: const Text('Guardar cambios'),
              ),
            if (ultimo)
              guardar
            else
              FilledButton(
                onPressed: _guardando ? null : () => _irA(_paso + 1),
                child: Text('Siguiente: ${pasos[_paso + 1].toLowerCase()}'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _vistaPrevia(Controladores ctrl) {
    final esquema = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([_dni, _nombres, _telefono, _codigo]),
      builder: (context, _) {
        final nombre = _nombres.text.trim();
        final iniciales = nombre.isEmpty
            ? '?'
            : nombre
                  .split(' ')
                  .where((p) => p.isNotEmpty && !p.endsWith('.'))
                  .take(2)
                  .map((p) => p[0].toUpperCase())
                  .join();
        final sede = _primeraSede(ctrl, _sedeId);
        final datos = [
          ('DNI', _dni.text.trim()),
          ('Celular', _telefono.text.trim()),
          ('Filial', sede),
          ('Carrera', _carrera),
          (
            'Código',
            _codigo.text.trim().isEmpty ? _dni.text.trim() : _codigo.text,
          ),
          if (_llevaCursos)
            ('Cursos', _cursos.isEmpty ? '' : '${_cursos.length}'),
        ];
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: esquema.outlineVariant),
          ),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'VISTA PREVIA',
                  style: TextStyle(
                    color: esquema.onSurfaceVariant,
                    fontSize: 11.5,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              CircleAvatar(
                radius: 32,
                backgroundColor: colorDeTexto(
                  _dni.text.isEmpty ? nombre : _dni.text,
                ),
                child: Text(
                  iniciales.isEmpty ? '?' : iniciales,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                nombre.isEmpty ? 'Sin nombre' : nombre,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Center(child: Pastilla.rol(_rol)),
              const SizedBox(height: 14),
              for (final (etiqueta, valor) in datos)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: esquema.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        etiqueta,
                        style: TextStyle(
                          color: esquema.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          valor.isEmpty ? '—' : valor,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _primeraSede(Controladores ctrl, String id) {
    for (final s in ctrl.academico.sedes) {
      if (s.id == id) return s.nombre;
    }
    return '';
  }

  Widget _seccionDatos() => Column(
    children: [
      FilaCampos(
        [
          Campo(
            etiqueta: 'DNI',
            obligatorio: true,
            child: TextFormField(
              controller: _dni,
              autofocus: _id == null,
              keyboardType: TextInputType.number,
              inputFormatters: soloDigitos(8),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: '8 dígitos',
                prefixIcon: Icon(Icons.badge_outlined, size: 19),
              ),
              validator: (v) => v == null || v.trim().length != 8
                  ? 'El DNI tiene 8 dígitos'
                  : null,
            ),
          ),
          Campo(
            etiqueta: 'Nombres y apellidos',
            obligatorio: true,
            child: TextFormField(
              controller: _nombres,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_outline, size: 19),
              ),
              validator: (v) => v == null || v.trim().length < 3
                  ? 'Escribe el nombre completo'
                  : null,
            ),
          ),
        ],
        flex: const [1, 2],
      ),
      const SizedBox(height: AppEspacio.base),
      FilaCampos(
        [
          Campo(
            etiqueta: 'Celular',
            child: TextFormField(
              controller: _telefono,
              keyboardType: TextInputType.phone,
              inputFormatters: soloDigitos(9),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.smartphone_outlined, size: 19),
              ),
            ),
          ),
          Campo(
            etiqueta: 'Correo',
            child: TextFormField(
              controller: _correo,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'nombre@utea.edu.pe',
                prefixIcon: Icon(Icons.mail_outline, size: 19),
              ),
              validator: (v) {
                final correo = (v ?? '').trim();
                return correo.isEmpty || correoValido(correo)
                    ? null
                    : 'Correo no válido (ej. nombre@utea.edu.pe)';
              },
            ),
          ),
        ],
        flex: const [1, 2],
      ),
    ],
  );

  Widget _seccionInstitucional(Controladores ctrl) {
    // Carreras de la filial elegida (la carrera define la filial del curso).
    final carreras = [
      for (final e in ctrl.academico.escuelas)
        if (_sedeId.isEmpty || e.sedeId == _sedeId) e.nombre,
    ]..sort();
    if (_carrera.isNotEmpty && !carreras.contains(_carrera)) {
      carreras.add(_carrera);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.esAlumno) ...[
          LayoutBuilder(
            builder: (context, c) {
              final columnas = c.maxWidth >= 640 ? 3 : 2;
              final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (r, detalle) in const [
                    (Rol.docente, 'Dicta cursos'),
                    (Rol.administrativo, 'Justificaciones y aulas'),
                    (Rol.director, 'Reportes institucionales'),
                    (Rol.seguridad, 'Puesto de control'),
                    (Rol.admin, 'Todo el sistema'),
                  ])
                    SizedBox(
                      width: ancho,
                      child: _TarjetaOpcion(
                        icono: r.icono,
                        titulo: r.etiquetaCorta,
                        detalle: detalle,
                        elegida: _rol == r,
                        onTap: () => setState(() {
                          _rol = r;
                          if (_rol != Rol.docente) _cursos = {};
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
        ],
        FilaCampos(
          [
            Campo(
              etiqueta: 'Filial',
              obligatorio: _filialObligatoria,
              ayuda: ctrl.academico.sedes.isEmpty
                  ? 'Primero crea una filial en su pestaña.'
                  : 'Solo puede pertenecer a una.',
              child: DropdownButtonFormField<String>(
                initialValue: _sedeId.isEmpty ? null : _sedeId,
                isExpanded: true,
                hint: const Text('Elegir'),
                items: [
                  for (final s in ctrl.academico.sedes)
                    DropdownMenuItem(value: s.id, child: Text(s.nombre)),
                ],
                onChanged: (v) => _cambiarFilial(v ?? ''),
                validator: (v) => _filialObligatoria && (v == null || v.isEmpty)
                    ? 'Elige la filial'
                    : null,
              ),
            ),
            Campo(
              etiqueta: 'Carrera',
              obligatorio: widget.esAlumno,
              ayuda: carreras.isEmpty
                  ? (_sedeId.isEmpty
                        ? 'Primero crea una carrera en la pestaña Carreras.'
                        : 'Esta filial aún no tiene carreras.')
                  : null,
              child: DropdownButtonFormField<String>(
                key: ValueKey('carrera-$_sedeId'),
                initialValue: _carrera.isEmpty ? null : _carrera,
                isExpanded: true,
                hint: const Text('Elegir'),
                items: [
                  for (final c in carreras)
                    DropdownMenuItem(
                      value: c,
                      child: Text(c, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  final carrera = v ?? '';
                  if (_sedeId.isEmpty) {
                    _cambiarFilial(ctrl.academico.sedeDeCarrera(carrera));
                  }
                  setState(() => _carrera = carrera);
                },
                validator: (v) => widget.esAlumno && (v == null || v.isEmpty)
                    ? 'Elige la carrera'
                    : null,
              ),
            ),
          ],
          flex: const [2, 3],
        ),
        const SizedBox(height: AppEspacio.base),
        FilaCampos([
          Campo(
            etiqueta: widget.esAlumno
                ? 'Código de alumno'
                : 'Código de personal',
            ayuda: 'Opcional. Si lo dejas vacío se usa el DNI.',
            child: TextFormField(
              controller: _codigo,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox.shrink(),
        ]),
      ],
    );
  }

  Widget _seccionRostro() {
    return ValueListenableBuilder<Set<String>?>(
      valueListenable: RostrosEnrolados.dnis,
      builder: (context, rostros, _) {
        final dni = _persona?.dni;
        final registrado = dni != null && (rostros?.contains(dni) ?? false);
        return TarjetaSeccion(
          titulo: 'Rostro',
          accion: OutlinedButton.icon(
            onPressed: _guardando ? null : _rostro,
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: Text(registrado ? 'Volver a capturar' : 'Capturar rostro'),
          ),
          hijo: Text(
            rostros == null
                ? 'Consultando…'
                : registrado
                ? 'Registrado. El kiosco lo reconoce.'
                : 'Sin registrar. Sin rostro no podrá marcar en el kiosco.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: registrado ? AppColores.exito : null),
          ),
        );
      },
    );
  }

  Widget _seccionAcceso() {
    final yaTiene = _persona?.acceso ?? false;
    return TarjetaSeccion(
      titulo: 'Acceso al sistema',
      accion: Switch(
        value: _acceso,
        onChanged: (v) => setState(() => _acceso = v),
      ),
      hijo: _acceso
          ? FilaCampos([
              Campo(
                etiqueta: yaTiene ? 'Nueva contraseña' : 'Contraseña',
                obligatorio: !yaTiene,
                ayuda: yaTiene
                    ? 'Déjala vacía para mantener la actual.'
                    : 'Mínimo 6 caracteres. Inicia sesión con su DNI.',
                child: TextFormField(
                  controller: _password,
                  obscureText: true,
                  validator: (v) {
                    final t = v ?? '';
                    if (!yaTiene && t.length < 6) return 'Mínimo 6 caracteres';
                    if (yaTiene && t.isNotEmpty && t.length < 6) {
                      return 'Mínimo 6 caracteres';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox.shrink(),
            ])
          : Text(
              'No puede iniciar sesión. Actívalo solo si esta persona usará el sistema.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
    );
  }

  Widget _seccionCursos(Controladores ctrl) {
    final esAlumno = _rol == Rol.alumno;
    final todas = ctrl.academico.seccionesDelPeriodo;
    final propias = todas.where((s) {
      if (_cursos.contains(s.id)) return true;
      final delCurso = ctrl.academico.sedeDeSeccion(s);
      if (_sedeId.isNotEmpty && delCurso.isNotEmpty && delCurso != _sedeId) {
        return false;
      }
      if (esAlumno && _carrera.isNotEmpty) {
        return ctrl.academico.cursoPorId(s.cursoId)?.escuela == _carrera;
      }
      return true;
    }).toList();
    propias.sort(
      (a, b) => (ctrl.academico.cursoPorId(a.cursoId)?.nombre ?? '').compareTo(
        ctrl.academico.cursoPorId(b.cursoId)?.nombre ?? '',
      ),
    );
    final t = Theme.of(context).textTheme;
    if (propias.isEmpty) {
      return Text(
        todas.isEmpty
            ? 'Aún no hay cursos en este semestre. Créalos en la sección Cursos y vuelve aquí.'
            : 'No hay cursos de esta filial${esAlumno ? ' y carrera' : ''} en el semestre.',
        style: t.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${_cursos.length} ${_cursos.length == 1 ? 'curso marcado' : 'cursos marcados'}',
          style: t.labelLarge?.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final columnas = c.maxWidth >= 640 ? 2 : 1;
            final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final s in propias)
                  SizedBox(
                    width: ancho,
                    child: _OpcionCurso(
                      seccion: s,
                      ctrl: ctrl,
                      marcado: _cursos.contains(s.id),
                      docenteActual: esAlumno ? null : s.docenteId,
                      personaId: _id,
                      onChanged: (v) => setState(() {
                        v ? _cursos.add(s.id) : _cursos.remove(s.id);
                      }),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Barra inferior fija con Cancelar / Guardar.
class BarraGuardar extends StatelessWidget {
  const BarraGuardar({
    super.key,
    required this.guardando,
    required this.textoGuardar,
    required this.onGuardar,
    this.resumen,
  });

  final bool guardando;
  final String textoGuardar;
  final VoidCallback onGuardar;
  final String? resumen;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppEspacio.lg,
            vertical: AppEspacio.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  resumen ?? '',
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: guardando ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              const SizedBox(width: AppEspacio.sm),
              FilledButton(
                onPressed: guardando ? null : onGuardar,
                child: guardando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(textoGuardar),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Curso seleccionable: muestra cada día con su horario y su aula.
class _OpcionCurso extends StatelessWidget {
  const _OpcionCurso({
    required this.seccion,
    required this.ctrl,
    required this.marcado,
    required this.onChanged,
    this.docenteActual,
    this.personaId,
  });

  final Seccion seccion;
  final Controladores ctrl;
  final bool marcado;
  final ValueChanged<bool> onChanged;
  final String? docenteActual;
  final String? personaId;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final curso = ctrl.academico.cursoPorId(seccion.cursoId);
    final bloques = ctrl.academico.bloquesDeSeccion(seccion.id);
    final otroDocente =
        docenteActual != null &&
            docenteActual!.isNotEmpty &&
            docenteActual != personaId
        ? ctrl.personas.usuarioPorId(docenteActual!)?.nombres
        : null;
    final tenue = TextStyle(color: esquema.onSurfaceVariant, fontSize: 12);
    return Material(
      color: marcado ? const Color(0xFFF5F8FC) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: marcado ? esquema.primary : esquema.outlineVariant,
          width: marcado ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChanged(!marcado),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(value: marcado, onChanged: (v) => onChanged(v ?? false)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${curso?.nombre ?? 'Curso'}${seccion.nombre == 'A' ? '' : ' (sección ${seccion.nombre})'}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final b in bloques)
                        Text(
                          '${diasCortos[b.diaSemana]} ${b.horaInicio}–${b.horaFin}  ·  '
                          '${b.aulaPorConfirmar ? 'Aula por asignar' : ubicacionAula(b)}',
                          style: tenue,
                        ),
                      if (bloques.isEmpty) Text('Sin horario', style: tenue),
                      if (otroDocente != null && !marcado)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Hoy lo dicta $otroDocente',
                            style: tenue.copyWith(color: AppColores.aviso),
                          ),
                        ),
                    ],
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

/// Tarjeta elegible con ícono, título y detalle (cargo).
class _TarjetaOpcion extends StatelessWidget {
  const _TarjetaOpcion({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.elegida,
    required this.onTap,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Material(
      color: elegida ? const Color(0xFFF5F8FC) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: elegida ? esquema.primary : esquema.outlineVariant,
          width: elegida ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: elegida ? esquema.primary : esquema.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icono,
                  size: 19,
                  color: elegida ? Colors.white : esquema.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detalle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: esquema.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Indicador de pasos: círculo con número (o check) y nombre de cada paso.
class _IndicadorPasos extends StatelessWidget {
  const _IndicadorPasos({
    required this.pasos,
    required this.actual,
    required this.alcanzado,
    required this.onTap,
  });

  final List<String> pasos;
  final int actual;
  final int alcanzado;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        for (var i = 0; i < pasos.length; i++) ...[
          if (i > 0)
            Container(
              width: 56,
              height: 2,
              color: i <= actual ? AppColores.exito : esquema.outlineVariant,
            ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: i <= alcanzado + 1 ? () => onTap(i) : null,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Circulo(
                    numero: i + 1,
                    hecho: i < actual,
                    actual: i == actual,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    pasos[i],
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: i == actual
                          ? esquema.primary
                          : i < actual
                          ? AppColores.exito
                          : esquema.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Circulo extends StatelessWidget {
  const _Circulo({
    required this.numero,
    required this.hecho,
    required this.actual,
  });

  final int numero;
  final bool hecho;
  final bool actual;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final fondo = hecho
        ? AppColores.exito
        : actual
        ? esquema.primary
        : Colors.white;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: fondo,
        shape: BoxShape.circle,
        border: Border.all(
          color: hecho || actual ? fondo : esquema.outline,
          width: 2,
        ),
      ),
      child: Center(
        child: hecho
            ? const Icon(Icons.check, size: 16, color: Colors.white)
            : Text(
                '$numero',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: actual ? Colors.white : esquema.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}
