// Vista: terminal de visitantes (sin cuenta).
//
// Mismo diseño que el terminal de Asistencia: cabecera con el logo, la cámara
// (o el paso actual) en un marco grande a la izquierda, la hora y las
// indicaciones a la derecha, y el aviso de privacidad al pie.
//
// El visitante se toma una foto, completa sus datos y queda registrado su
// ingreso. Al irse, vuelve al terminal y registra su salida con su documento.
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../controllers/controladores.dart';
import '../core/helpers.dart';
import '../models/models.dart';
import '../services/face_service.dart';
import '../services/foto_temporal.dart';

// Paleta del terminal de Asistencia.
const _oro = Color(0xFFF2B705);
const _papel = Color(0xFFF4F6F8);
const _noche = Color(0xFF0C1520);
const _pizarra = Color(0xFF1B2836);
const _lineaOscura = Color(0xFF24364A);
const _lineaClara = Color(0xFF2F465E);
const _textoClaro = Color(0xFFC9D6E3);
const _textoSuave = Color(0xFF9FB0C2);
const _textoTenue = Color(0xFF7F93A8);
const _verdeLuz = Color(0xFF3DDC84);
const _rojoLuz = Color(0xFFFF9B8C);

/// Motivos frecuentes, para elegir con un toque.
const _motivosFrecuentes = [
  'Trámite',
  'Reunión',
  'Entrega de documentos',
  'Evento',
  'Visita a un alumno',
];

enum _Paso { inicio, foto, datos, listo, salida }

class VisitanteScreen extends StatefulWidget {
  const VisitanteScreen({super.key});

  @override
  State<VisitanteScreen> createState() => _VisitanteScreenState();
}

class _VisitanteScreenState extends State<VisitanteScreen> {
  final _hora = DateFormat('HH:mm');
  final _fecha = DateFormat("EEEE d 'de' MMMM", 'es');

  _Paso _paso = _Paso.inicio;
  late Timer _reloj;
  Timer? _volver;
  DateTime _ahora = DateTime.now();

  // Cámara y foto.
  CameraController? _camara;
  bool _abriendoCamara = false;
  bool _tomando = false;
  String? _errorCamara;
  Uint8List? _foto;

  // Rostro: muestras para reconocer al visitante cuando salga.
  List<Uint8List> _muestras = const [];
  bool? _rostroVisible; // null mientras no se verifica
  bool _rostroGuardado = false;

  // Salida por reconocimiento facial.
  Timer? _escaneo;
  bool _escaneando = false;
  bool _motorListo = false;
  String? _avisoSalida;

  // Datos.
  final _formulario = GlobalKey<FormState>();
  String _tipoDocumento = tiposDocumento.first;
  final _numero = TextEditingController();
  final _nombres = TextEditingController();
  final _apellidos = TextEditingController();
  final _motivo = TextEditingController();
  final _numeroSalida = TextEditingController();
  bool _guardando = false;
  String? _error;

  // Resultado.
  String? _mensajeFinal;
  bool _salidaRegistrada = false;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      final ahora = DateTime.now();
      if (mounted && ahora.minute != _ahora.minute) {
        setState(() => _ahora = ahora);
      }
    });
  }

  @override
  void dispose() {
    _reloj.cancel();
    _volver?.cancel();
    _escaneo?.cancel();
    _camara?.dispose();
    for (final c in [_numero, _nombres, _apellidos, _motivo, _numeroSalida]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- pasos

  FaceService? get _motor => Controladores.of(context).campus.rostros;

  /// La cámara se usa para la foto de ingreso y para reconocer la salida.
  bool get _usaCamara =>
      (_paso == _Paso.foto && _foto == null) || _paso == _Paso.salida;

  void _irA(_Paso paso) {
    _volver?.cancel();
    unawaited(_cerrarCamara());
    setState(() {
      _paso = paso;
      _error = null;
      _errorCamara = null;
      _avisoSalida = null;
    });
    if (_usaCamara) unawaited(_abrirCamara());
  }

  /// Deja el terminal listo para el siguiente visitante.
  void _reiniciar() {
    _volver?.cancel();
    unawaited(_cerrarCamara());
    for (final c in [_numero, _nombres, _apellidos, _motivo, _numeroSalida]) {
      c.clear();
    }
    setState(() {
      _paso = _Paso.inicio;
      _tipoDocumento = tiposDocumento.first;
      _foto = null;
      _muestras = const [];
      _rostroVisible = null;
      _rostroGuardado = false;
      _avisoSalida = null;
      _error = null;
      _errorCamara = null;
      _mensajeFinal = null;
    });
  }

  void _volverSolo() {
    _volver?.cancel();
    _volver = Timer(const Duration(seconds: 10), () {
      if (mounted) _reiniciar();
    });
  }

  // ---------------------------------------------------------------- cámara

  Future<void> _abrirCamara() async {
    if (_abriendoCamara) return;
    setState(() {
      _abriendoCamara = true;
      _errorCamara = null;
    });
    try {
      final camaras = await availableCameras();
      if (camaras.isEmpty) throw CameraException('sin_camara', '');
      final descripcion = camaras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => camaras.first,
      );
      final controlador = CameraController(
        descripcion,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controlador.initialize();
      if (!mounted || !_usaCamara || _camara != null) {
        await controlador.dispose();
        return;
      }
      setState(() => _camara = controlador);
      unawaited(_prepararMotor());
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _errorCamara =
            error is CameraException && error.code == 'sin_camara'
            ? 'No hay una cámara conectada a este terminal.'
            : 'No se pudo encender la cámara.',
      );
    } finally {
      if (mounted) setState(() => _abriendoCamara = false);
    }
  }

  /// Enciende el motor facial (solo cuando ya hay cámara) y, en la salida,
  /// empieza a buscar el rostro del visitante.
  Future<void> _prepararMotor() async {
    final motor = _motor;
    if (motor == null) return;
    final listo = await motor.iniciar();
    if (!mounted) return;
    setState(() => _motorListo = listo);
    if (listo && _paso == _Paso.salida && _camara != null) _iniciarEscaneo();
  }

  void _iniciarEscaneo() {
    _escaneo?.cancel();
    _escaneo = Timer.periodic(
      const Duration(milliseconds: 1500),
      (_) => unawaited(_escanearSalida()),
    );
  }

  Future<void> _escanearSalida() async {
    if (!mounted) return;
    final camara = _camara;
    final motor = _motor;
    if (!mounted ||
        _paso != _Paso.salida ||
        _escaneando ||
        _guardando ||
        motor == null ||
        camara == null ||
        !camara.value.isInitialized) {
      return;
    }
    _escaneando = true;
    try {
      final bytes = await leerYDescartar(await camara.takePicture());
      final resultado = await motor.reconocer(
        bytes,
        grupo: FaceService.grupoVisitantes,
      );
      if (!mounted || _paso != _Paso.salida || _guardando) return;
      final numero = CampusController.documentoDeClave(
        resultado.reconocido ? resultado.dni : null,
      );
      if (numero != null) {
        await _registrarSalida(reconocido: numero);
        return;
      }
      final aviso = switch (resultado.motivo) {
        'desconocido' =>
          'No te reconocemos. Acércate a la cámara o escribe tu documento.',
        'sin_modelo' =>
          'Ningún visitante tiene su rostro registrado. Escribe tu documento.',
        _ => null,
      };
      if (aviso != _avisoSalida) setState(() => _avisoSalida = aviso);
    } catch (_) {
      // Un cuadro que falla no detiene la búsqueda.
    } finally {
      _escaneando = false;
    }
  }

  Future<void> _cerrarCamara() async {
    _escaneo?.cancel();
    _escaneo = null;
    final camara = _camara;
    _camara = null;
    if (camara != null) {
      try {
        await camara.dispose();
      } catch (_) {}
    }
  }

  Future<void> _tomarFoto() async {
    final camara = _camara;
    if (camara == null || !camara.value.isInitialized || _tomando) return;
    setState(() => _tomando = true);
    try {
      final principal = await leerYDescartar(await camara.takePicture());
      // Dos cuadros más, para que el terminal reconozca mejor al visitante
      // cuando salga.
      final muestras = [principal];
      for (var i = 0; i < 2; i++) {
        try {
          muestras.add(await leerYDescartar(await camara.takePicture()));
        } catch (_) {
          break;
        }
      }
      if (!mounted) return;
      await _cerrarCamara();
      setState(() {
        _foto = principal;
        _muestras = muestras;
        _rostroVisible = null;
      });
      unawaited(_verificarRostro(principal));
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorCamara = 'No se pudo tomar la foto. Intenta otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => _tomando = false);
    }
  }

  /// Avisa si en la foto no se ve un rostro (no podría reconocerse al salir).
  Future<void> _verificarRostro(Uint8List foto) async {
    final motor = _motor;
    if (motor == null || !await motor.iniciar()) return;
    final rostros = await motor.detectar(foto);
    if (!mounted || !identical(_foto, foto)) return;
    setState(() => _rostroVisible = rostros == null ? null : rostros > 0);
  }

  void _repetirFoto() {
    setState(() {
      _foto = null;
      _muestras = const [];
      _rostroVisible = null;
      _errorCamara = null;
    });
    unawaited(_abrirCamara());
  }

  // ---------------------------------------------------------------- acciones

  Future<void> _registrar() async {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final ctrl = Controladores.of(context);
    final resultado = await ctrl.campus.registrarVisitante(
      tipoDocumento: _tipoDocumento,
      dni: _numero.text,
      nombres: _nombres.text,
      apellidos: _apellidos.text,
      motivo: _motivo.text,
      foto: _foto,
    );
    if (!mounted) return;
    if (!resultado.exito) {
      setState(() {
        _guardando = false;
        _error = resultado.mensaje;
      });
      return;
    }
    final conRostro = _muestras.isNotEmpty && _rostroVisible != false
        ? await ctrl.campus.registrarRostroVisitante(_numero.text, _muestras)
        : false;
    if (!mounted) return;
    setState(() {
      _guardando = false;
      _rostroGuardado = conRostro;
      _salidaRegistrada = false;
      _mensajeFinal = resultado.mensaje;
      _paso = _Paso.listo;
    });
    _volverSolo();
  }

  /// Registra la salida con el documento escrito o, si viene [reconocido],
  /// con el documento del rostro que encontró la cámara.
  Future<void> _registrarSalida({String? reconocido}) async {
    final numero = (reconocido ?? _numeroSalida.text).trim().toUpperCase();
    if (numero.isEmpty) {
      setState(() => _error = 'Escribe tu número de documento.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final campus = Controladores.of(context).campus;
    Visitante? visitante;
    for (final v in campus.visitantesDentroLista) {
      if (v.dni == numero) visitante = v;
    }
    final resultado = await campus.registrarSalidaPorDocumento(numero);
    if (!mounted) return;
    if (!resultado.exito) {
      setState(() => _guardando = false);
      if (reconocido != null) {
        // Rostro de una visita que ya terminó: se quita y se sigue buscando.
        unawaited(
          campus.rostros?.olvidar(CampusController.claveRostro(numero)) ??
              Future<void>.value(),
        );
      } else {
        setState(() => _error = resultado.mensaje);
      }
      return;
    }
    final foto = await campus.fotos.leer(visitante?.fotoArchivo);
    if (!mounted) return;
    await _cerrarCamara();
    setState(() {
      _guardando = false;
      _foto = foto;
      _salidaRegistrada = true;
      _mensajeFinal = resultado.mensaje;
      _paso = _Paso.listo;
    });
    _volverSolo();
  }

  // ---------------------------------------------------------------- vista

  @override
  Widget build(BuildContext context) {
    final amplio = MediaQuery.sizeOf(context).width >= 960;
    return Scaffold(
      backgroundColor: _noche,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            amplio ? 32 : 18,
            amplio ? 22 : 16,
            amplio ? 32 : 18,
            amplio ? 18 : 16,
          ),
          child: Column(
            children: [
              _Cabecera(compacta: !amplio),
              SizedBox(height: amplio ? 16 : 14),
              Expanded(
                child: amplio
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _marco()),
                          const SizedBox(width: 32),
                          SizedBox(width: 330, child: _panelInformacion()),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(child: _marco()),
                          const SizedBox(height: 14),
                          _panelInformacion(compacto: true),
                        ],
                      ),
              ),
              if (amplio) ...[const SizedBox(height: 14), const _Pie()],
            ],
          ),
        ),
      ),
    );
  }

  /// Marco grande de la izquierda: cámara, formulario o resultado.
  Widget _marco() {
    final (estado, color) = _estado();
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _lineaOscura),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: ColoredBox(
          color: _pizarra,
          child: Stack(
            fit: StackFit.expand,
            children: [
              switch (_paso) {
                _Paso.inicio => _contenidoInicio(),
                _Paso.foto => _contenidoFoto(),
                _Paso.datos => _contenidoDatos(),
                _Paso.salida => _contenidoSalida(),
                _Paso.listo => _contenidoListo(),
              },
              Positioned(
                top: 18,
                left: 18,
                child: _EtiquetaSistema(color: color, texto: estado),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (String, Color) _estado() => switch (_paso) {
    _Paso.inicio => ('Terminal de visitantes', _verdeLuz),
    _Paso.foto when _foto != null && _rostroVisible == false => (
      'No se detectó tu rostro',
      _rojoLuz,
    ),
    _Paso.foto when _foto != null => ('Paso 1 de 2 · Foto tomada', _verdeLuz),
    _Paso.foto when _errorCamara != null => ('Cámara no disponible', _rojoLuz),
    _Paso.foto when _camara == null => ('Encendiendo la cámara', _oro),
    _Paso.foto => ('Paso 1 de 2 · Foto', _oro),
    _Paso.datos => ('Paso 2 de 2 · Datos', _oro),
    _Paso.salida when _errorCamara != null => (
      'Cámara no disponible',
      _rojoLuz,
    ),
    _Paso.salida when _camara == null => ('Encendiendo la cámara', _oro),
    _Paso.salida when !_motorListo => ('Preparando el reconocimiento', _oro),
    _Paso.salida => ('Buscando tu rostro', _verdeLuz),
    _Paso.listo => (
      _salidaRegistrada ? 'Salida registrada' : 'Ingreso registrado',
      _verdeLuz,
    ),
  };

  // -------- contenido del marco

  Widget _contenidoInicio() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 70, 28, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: LayoutBuilder(
            builder: (context, c) {
              final opciones = [
                _BotonGrande(
                  icono: Icons.login_rounded,
                  titulo: 'Registrar ingreso',
                  detalle: 'Foto y datos, en dos pasos',
                  principal: true,
                  onTap: () => _irA(_Paso.foto),
                ),
                _BotonGrande(
                  icono: Icons.logout_rounded,
                  titulo: 'Registrar salida',
                  detalle: 'Mira a la cámara o usa tu documento',
                  onTap: () => _irA(_Paso.salida),
                ),
              ];
              final dentro = Controladores.watch(context).campus
                  .visitantesDentro();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (c.maxWidth >= 520)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: opciones[0]),
                          const SizedBox(width: 16),
                          Expanded(child: opciones[1]),
                        ],
                      ),
                    )
                  else ...[
                    opciones[0],
                    const SizedBox(height: 12),
                    opciones[1],
                  ],
                  const SizedBox(height: 20),
                  _VisitantesDentro(cantidad: dentro),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _contenidoFoto() {
    final foto = _foto;
    if (foto != null) {
      return Image.memory(foto, fit: BoxFit.cover);
    }
    return _vistaCamara(siFalla: 'Puedes reintentar o continuar sin foto.');
  }

  /// Vista de la cámara con el óvalo guía, o su estado si aún no está lista.
  Widget _vistaCamara({required String siFalla}) {
    final camara = _camara;
    if (_errorCamara != null) {
      return _CentroMarco(
        icono: Icons.videocam_off_outlined,
        titulo: 'Cámara no disponible',
        mensaje: '${_errorCamara!} $siFalla',
        color: _rojoLuz,
      );
    }
    if (camara == null || !camara.value.isInitialized) {
      return const _CentroMarco(
        icono: Icons.photo_camera_outlined,
        titulo: 'Encendiendo la cámara',
        mensaje: 'Un momento…',
        hijo: Padding(
          padding: EdgeInsets.only(top: 18),
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: _oro),
          ),
        ),
      );
    }
    // Igual que en Asistencia: se respeta la proporción real de la cámara y
    // se recorta lo que sobra, sin estirar la imagen.
    final proporcion = camara.value.aspectRatio <= 0
        ? 4 / 3
        : camara.value.aspectRatio;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: 1280,
              height: 1280 / proporcion,
              child: CameraPreview(camara),
            ),
          ),
        ),
        const IgnorePointer(child: _GuiaRostro()),
      ],
    );
  }

  Widget _contenidoDatos() {
    final tema = Theme.of(context);
    final temaOscuro = tema.copyWith(
      brightness: Brightness.dark,
      colorScheme: tema.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: _oro,
        onPrimary: _noche,
        surface: _pizarra,
        onSurface: _papel,
        onSurfaceVariant: _textoSuave,
        error: _rojoLuz,
      ),
      textTheme: tema.textTheme.apply(bodyColor: _papel, displayColor: _papel),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: _oro),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _noche.withValues(alpha: 0.6),
        hintStyle: TextStyle(color: _textoTenue.withValues(alpha: 0.8)),
        prefixIconColor: WidgetStateColor.resolveWith(
          (estados) =>
              estados.contains(WidgetState.focused) ? _oro : _textoTenue,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 20,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _lineaClara),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _oro, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _rojoLuz),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _rojoLuz, width: 2),
        ),
        errorStyle: const TextStyle(color: _rojoLuz, fontSize: 12.5),
      ),
    );
    const estiloCampo = TextStyle(
      color: _papel,
      fontSize: 17,
      fontWeight: FontWeight.w600,
    );

    final formulario = Form(
      key: _formulario,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Datos del visitante',
            style: TextStyle(
              color: _papel,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Todos los campos son obligatorios.',
            style: TextStyle(color: _textoSuave, fontSize: 14),
          ),
          const SizedBox(height: 26),
          const _Rotulo('Documento de identidad'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 210,
                child: DropdownButtonFormField<String>(
                  initialValue: _tipoDocumento,
                  isExpanded: true,
                  dropdownColor: _pizarra,
                  borderRadius: BorderRadius.circular(12),
                  style: estiloCampo,
                  iconEnabledColor: _textoSuave,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  items: [
                    for (final tipo in tiposDocumento)
                      DropdownMenuItem(
                        value: tipo,
                        child: Text(tipo, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (valor) => setState(() {
                    _tipoDocumento = valor ?? tiposDocumento.first;
                    _numero.clear();
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _numero,
                  style: estiloCampo.copyWith(letterSpacing: 1.5),
                  maxLength: _tipoDocumento == 'DNI' ? 8 : 12,
                  keyboardType: _tipoDocumento == 'DNI'
                      ? TextInputType.number
                      : TextInputType.text,
                  inputFormatters: [
                    _tipoDocumento == 'DNI'
                        ? FilteringTextInputFormatter.digitsOnly
                        : FilteringTextInputFormatter.allow(
                            RegExp('[A-Za-z0-9]'),
                          ),
                  ],
                  decoration: InputDecoration(
                    hintText: _tipoDocumento == 'DNI'
                        ? '8 dígitos'
                        : 'Número del documento',
                    prefixIcon: const Icon(Icons.pin_outlined),
                    counterText: '',
                  ),
                  validator: (v) => CampusController.validarDocumento(
                    _tipoDocumento,
                    (v ?? '').trim().toUpperCase(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Rotulo('Nombre completo'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _nombres,
                  style: estiloCampo,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Nombres',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'Escribe tus nombres.'
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _apellidos,
                  style: estiloCampo,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Apellidos',
                    prefixIcon: Icon(Icons.people_outline),
                  ),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'Escribe tus apellidos.'
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Rotulo('Motivo de la visita'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final motivo in _motivosFrecuentes)
                _OpcionMotivo(
                  texto: motivo,
                  elegido: _motivo.text == motivo,
                  onTap: () => setState(() => _motivo.text = motivo),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _motivo,
            style: estiloCampo,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'O escribe el motivo aquí',
              prefixIcon: Icon(Icons.edit_note_outlined),
            ),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Elige o escribe el motivo de tu visita.'
                : null,
          ),
        ],
      ),
    );

    return Theme(
      data: temaOscuro,
      child: LayoutBuilder(
        builder: (context, c) {
          final conFoto = c.maxWidth >= 880;
          final cuerpo = Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                conFoto ? 44 : 28,
                72,
                conFoto ? 44 : 28,
                32,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: formulario,
              ),
            ),
          );
          if (!conFoto) return cuerpo;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: c.maxWidth * 0.36,
                child: _FotoDelFormulario(
                  foto: _foto,
                  onRepetir: _guardando ? null : () => _irA(_Paso.foto),
                ),
              ),
              Expanded(child: cuerpo),
            ],
          );
        },
      ),
    );
  }

  Widget _contenidoSalida() {
    return _vistaCamara(
      siFalla: 'Escribe tu número de documento para registrar tu salida.',
    );
  }

  /// Campo del documento para salir sin reconocimiento facial.
  Widget _campoSalida() {
    return TextField(
      controller: _numeroSalida,
      autofocus: true,
      maxLength: 12,
      textAlign: TextAlign.center,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
      ],
      onSubmitted: (_) => _registrarSalida(),
      cursorColor: _oro,
      style: const TextStyle(
        color: _papel,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: 3,
      ),
      decoration: InputDecoration(
        hintText: 'O escribe tu documento',
        hintStyle: TextStyle(
          color: _textoTenue.withValues(alpha: 0.8),
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        counterText: '',
        filled: true,
        fillColor: _noche.withValues(alpha: 0.55),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _lineaClara),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _oro, width: 2),
        ),
      ),
    );
  }

  Widget _contenidoListo() {
    final foto = _foto;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (foto != null)
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _verdeLuz, width: 4),
                ),
                child: ClipOval(
                  child: Image.memory(
                    foto,
                    width: 170,
                    height: 170,
                    fit: BoxFit.cover,
                  ),
                ),
              )
            else
              Icon(
                _salidaRegistrada
                    ? Icons.waving_hand_outlined
                    : Icons.check_circle_outline,
                color: _verdeLuz,
                size: 96,
              ),
            const SizedBox(height: 22),
            Text(
              _salidaRegistrada ? '¡Hasta pronto!' : '¡Bienvenido!',
              style: const TextStyle(
                color: _papel,
                fontSize: 40,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _mensajeFinal ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textoClaro, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }

  // -------- panel de la derecha

  String _titulo() => switch (_paso) {
    _Paso.inicio => 'Registra tu visita.',
    _Paso.foto when _foto != null => '¿Salió bien la foto?',
    _Paso.foto when _errorCamara != null => 'La cámara no responde.',
    _Paso.foto => 'Mira a la cámara.',
    _Paso.datos => 'Completa tus datos.',
    _Paso.salida when _errorCamara != null => '¿Ya te vas?',
    _Paso.salida => 'Mira a la cámara.',
    _Paso.listo =>
      _salidaRegistrada ? 'Gracias por tu visita.' : 'Ya puedes pasar.',
  };

  String _detalle() => switch (_paso) {
    _Paso.inicio => 'Si no eres alumno ni trabajador de la universidad, registra aquí tu ingreso y, al irte, tu salida.',
    _Paso.foto when _foto != null => 'Si no se te ve bien la cara, repítela. Si está bien, continúa con tus datos.',
    _Paso.foto when _errorCamara != null =>
      'Puedes reintentar o continuar sin foto.',
    _Paso.foto => 'Ubica tu rostro dentro del óvalo y toca "Tomar foto".',
    _Paso.datos => 'Escríbelos tal como figuran en tu documento de identidad.',
    _Paso.salida when _errorCamara != null =>
      'Escribe el número del documento con el que ingresaste.',
    _Paso.salida => 'Te reconoceremos y registraremos tu salida. Si no, escribe el número del documento con el que ingresaste.',
    _Paso.listo when _salidaRegistrada => 'Tu salida quedó registrada.',
    _Paso.listo when _rostroGuardado => 'Al retirarte, toca "Registrar salida" en este terminal y mira a la cámara.',
    _Paso.listo => 'Al retirarte, vuelve a este terminal, toca "Registrar salida" y escribe tu documento.',
  };

  List<Widget> _acciones() {
    final camara = _camara;
    return switch (_paso) {
      _Paso.inicio => const [],
      _Paso.foto when _foto != null => [
        _BotonPrincipal(
          icono: Icons.arrow_forward,
          texto: 'Continuar',
          onPressed: () => _irA(_Paso.datos),
        ),
        _BotonSecundario(
          icono: Icons.refresh,
          texto: 'Repetir foto',
          onPressed: _repetirFoto,
        ),
      ],
      _Paso.foto when _errorCamara != null => [
        _BotonPrincipal(
          icono: Icons.refresh,
          texto: 'Reintentar',
          onPressed: _repetirFoto,
        ),
        _BotonSecundario(
          icono: Icons.arrow_forward,
          texto: 'Continuar sin foto',
          onPressed: () => _irA(_Paso.datos),
        ),
      ],
      _Paso.foto => [
        _BotonPrincipal(
          icono: Icons.photo_camera,
          texto: _tomando ? 'Tomando…' : 'Tomar foto',
          onPressed: camara == null || _tomando ? null : _tomarFoto,
        ),
      ],
      _Paso.datos => [
        _BotonPrincipal(
          icono: Icons.how_to_reg,
          texto: _guardando ? 'Registrando…' : 'Registrar ingreso',
          onPressed: _guardando ? null : _registrar,
        ),
        _BotonSecundario(
          icono: Icons.arrow_back,
          texto: 'Volver a la foto',
          onPressed: _guardando ? null : () => _irA(_Paso.foto),
        ),
      ],
      _Paso.salida => [
        _campoSalida(),
        _BotonPrincipal(
          icono: Icons.logout,
          texto: _guardando ? 'Registrando…' : 'Registrar salida',
          onPressed: _guardando ? null : () => _registrarSalida(),
        ),
      ],
      _Paso.listo => [
        _BotonPrincipal(
          icono: Icons.done,
          texto: 'Terminar',
          onPressed: _reiniciar,
        ),
      ],
    };
  }

  /// Aviso dorado bajo las indicaciones, cuando hace falta.
  String? _nota() => switch (_paso) {
    _Paso.foto when _foto != null && _rostroVisible == false => 'No se ve tu rostro en la foto. Repítela para que el terminal te reconozca al salir.',
    _Paso.salida => _avisoSalida,
    _ => null,
  };

  Widget _panelInformacion({bool compacto = false}) {
    final acciones = _acciones();
    final textoNota = _nota();
    final nota = textoNota == null
        ? null
        : Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: _oro.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _oro.withValues(alpha: 0.35)),
            ),
            child: Text(
              textoNota,
              style: const TextStyle(color: _oro, fontSize: 13, height: 1.45),
            ),
          );
    final cancelar = _paso != _Paso.inicio && _paso != _Paso.listo;
    final error = _error == null
        ? null
        : Text(
            _error!,
            style: const TextStyle(
              color: _rojoLuz,
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          );

    if (compacto) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _titulo(),
            style: const TextStyle(
              color: _papel,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _detalle(),
            style: const TextStyle(color: _textoSuave, fontSize: 12.5),
          ),
          if (nota != null) ...[const SizedBox(height: 8), nota],
          if (error != null) ...[const SizedBox(height: 6), error],
          if (acciones.isNotEmpty || cancelar) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final accion in acciones)
                  accion is TextField
                      ? SizedBox(width: 260, child: accion)
                      : accion,
                if (cancelar)
                  _BotonSecundario(
                    icono: Icons.close,
                    texto: 'Cancelar',
                    onPressed: _guardando ? null : _reiniciar,
                  ),
              ],
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _hora.format(_ahora),
            style: const TextStyle(
              color: _papel,
              fontSize: 84,
              height: 0.95,
              fontWeight: FontWeight.w700,
              letterSpacing: -3,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          capitalizar(_fecha.format(_ahora)),
          style: const TextStyle(color: _textoSuave, fontSize: 16),
        ),
        const SizedBox(height: 32),
        Container(
          width: 48,
          height: 4,
          decoration: BoxDecoration(
            color: _oro,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _titulo(),
          style: const TextStyle(
            color: _papel,
            fontSize: 30,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _detalle(),
          style: const TextStyle(color: _textoSuave, fontSize: 15, height: 1.5),
        ),
        if (nota != null) ...[const SizedBox(height: 18), nota],
        if (error != null) ...[const SizedBox(height: 16), error],
        if (acciones.isNotEmpty) ...[
          const SizedBox(height: 26),
          for (final accion in acciones) ...[
            SizedBox(width: double.infinity, child: accion),
            const SizedBox(height: 10),
          ],
        ],
        if (cancelar)
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _guardando ? null : _reiniciar,
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Cancelar'),
              style: TextButton.styleFrom(foregroundColor: _textoSuave),
            ),
          ),
      ],
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.compacta});

  final bool compacta;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Image.asset(
            'assets/logo/asisteu_mark.png',
            height: compacta ? 20 : 24,
            filterQuality: FilterQuality.high,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'AsisteU',
          style: TextStyle(
            color: _papel,
            fontSize: compacta ? 16 : 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '· Visitantes',
          style: TextStyle(
            color: _textoSuave,
            fontSize: compacta ? 14 : 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        TextButton.icon(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.grid_view_rounded, size: 18),
          label: Text(compacta ? 'Menú' : 'Volver al menú'),
          style: TextButton.styleFrom(
            foregroundColor: _textoClaro,
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Aviso de la finalidad del registro (Ley N.° 29733), al pie como en
/// Asistencia.
class _Pie extends StatelessWidget {
  const _Pie();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Icon(Icons.lock_outline, size: 14, color: _textoTenue),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            'Tu foto y tus datos se usan solo para el control de ingreso al campus (Ley N.° 29733). Solo el personal autorizado puede consultarlos.',
            style: TextStyle(color: _textoTenue, fontSize: 11.5),
          ),
        ),
        SizedBox(width: 20),
        Text(
          'Terminal de visitantes de UTEA Cusco',
          style: TextStyle(color: _textoTenue, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _EtiquetaSistema extends StatelessWidget {
  const _EtiquetaSistema({required this.color, required this.texto});

  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _noche.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _lineaClara),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            texto,
            style: const TextStyle(
              color: _papel,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Óvalo dorado que indica dónde ubicar el rostro (igual que en Asistencia).
class _GuiaRostro extends StatelessWidget {
  const _GuiaRostro();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final alto = constraints.maxHeight * 0.55;
        return Center(
          child: Container(
            width: alto * 0.78,
            height: alto,
            decoration: ShapeDecoration(
              shape: OvalBorder(
                side: BorderSide(color: _oro.withValues(alpha: 0.9), width: 3),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CentroMarco extends StatelessWidget {
  const _CentroMarco({
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.color = _oro,
    this.hijo,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final Color color;
  final Widget? hijo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 44, color: color),
            const SizedBox(height: 14),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _papel,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _papel.withValues(alpha: 0.66),
                fontSize: 13,
                height: 1.5,
              ),
            ),
            ?hijo,
          ],
        ),
      ),
    );
  }
}

/// Opción grande de la pantalla inicial.
class _BotonGrande extends StatelessWidget {
  const _BotonGrande({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.onTap,
    this.principal = false,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback onTap;
  final bool principal;

  @override
  Widget build(BuildContext context) {
    final texto = principal ? _noche : _papel;
    return Material(
      color: principal ? _oro : _noche.withValues(alpha: 0.6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: principal
            ? BorderSide.none
            : const BorderSide(color: _lineaClara, width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, size: 44, color: texto),
              const SizedBox(height: 28),
              Text(
                titulo,
                style: TextStyle(
                  color: texto,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detalle,
                style: TextStyle(
                  color: texto.withValues(alpha: 0.72),
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonPrincipal extends StatelessWidget {
  const _BotonPrincipal({
    required this.icono,
    required this.texto,
    required this.onPressed,
  });

  final IconData icono;
  final String texto;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icono, size: 20),
      label: Text(texto),
      style: FilledButton.styleFrom(
        backgroundColor: _oro,
        foregroundColor: _noche,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _BotonSecundario extends StatelessWidget {
  const _BotonSecundario({
    required this.icono,
    required this.texto,
    required this.onPressed,
  });

  final IconData icono;
  final String texto;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icono, size: 18),
      label: Text(texto),
      style: OutlinedButton.styleFrom(
        foregroundColor: _papel,
        side: const BorderSide(color: _lineaClara, width: 1.5),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// Título pequeño sobre un grupo de campos.
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        texto.toUpperCase(),
        style: const TextStyle(
          color: _textoSuave,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Motivo frecuente que se marca en dorado al elegirlo.
class _OpcionMotivo extends StatelessWidget {
  const _OpcionMotivo({
    required this.texto,
    required this.elegido,
    required this.onTap,
  });

  final String texto;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: elegido ? _oro : _noche.withValues(alpha: 0.6),
      shape: StadiumBorder(
        side: BorderSide(color: elegido ? _oro : _lineaClara, width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (elegido) ...[
                const Icon(Icons.check, size: 16, color: _noche),
                const SizedBox(width: 6),
              ],
              Text(
                texto,
                style: TextStyle(
                  color: elegido ? _noche : _textoClaro,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Foto del visitante a lo alto, a la izquierda del formulario.
class _FotoDelFormulario extends StatelessWidget {
  const _FotoDelFormulario({required this.foto, required this.onRepetir});

  final Uint8List? foto;
  final VoidCallback? onRepetir;

  @override
  Widget build(BuildContext context) {
    final imagen = foto;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _noche,
        border: Border(right: BorderSide(color: _lineaOscura)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imagen != null)
            Image.memory(imagen, fit: BoxFit.cover)
          else
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.no_photography_outlined,
                    color: _textoTenue,
                    size: 54,
                  ),
                  SizedBox(height: 10),
                  Text('Sin foto', style: TextStyle(color: _textoSuave)),
                ],
              ),
            ),
          // Degradado inferior para que el botón se lea sobre la foto.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 140,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000C1520), Color(0xE60C1520)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: OutlinedButton.icon(
              onPressed: onRepetir,
              icon: Icon(
                imagen == null ? Icons.photo_camera_outlined : Icons.refresh,
                size: 18,
              ),
              label: Text(imagen == null ? 'Tomar foto' : 'Repetir foto'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _papel,
                backgroundColor: _noche.withValues(alpha: 0.55),
                side: BorderSide(color: _papel.withValues(alpha: 0.35)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cuántos visitantes siguen dentro del campus.
class _VisitantesDentro extends StatelessWidget {
  const _VisitantesDentro({required this.cantidad});

  final int cantidad;

  @override
  Widget build(BuildContext context) {
    final texto = switch (cantidad) {
      0 => 'No hay visitantes dentro del campus',
      1 => 'visitante dentro del campus ahora',
      _ => 'visitantes dentro del campus ahora',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: _noche.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _lineaOscura),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (cantidad == 0 ? _textoTenue : _verdeLuz).withValues(
                alpha: 0.14,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.groups_2_outlined,
              color: cantidad == 0 ? _textoTenue : _verdeLuz,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          if (cantidad > 0) ...[
            Text(
              '$cantidad',
              style: const TextStyle(
                color: _papel,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                height: 1,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: cantidad == 0 ? _textoSuave : _textoClaro,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
