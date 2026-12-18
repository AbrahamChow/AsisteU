// Controlador (MVC): control de puerta.
import 'dart:async';
import 'dart:typed_data';

import '../core/fechas.dart';
import '../models/base_datos.dart';
import '../models/models.dart';
import '../services/face_service.dart';
import '../services/fotos_visitantes.dart';

/// Controlador del campus: ingresos y visitantes.
class CampusController {
  CampusController(this.db, {FotosVisitantes? fotos, this.rostros})
    : fotos = fotos ?? FotosVisitantes.instancia;

  /// Modelo con los datos; al guardar avisa a las vistas.
  final BaseDatos db;

  /// Dónde se guardan las fotos de los visitantes.
  final FotosVisitantes fotos;

  /// Motor facial para reconocer al visitante cuando sale. Sin él, la salida
  /// se registra solo con el documento.
  final FaceService? rostros;

  /// Los rostros de visitantes se guardan en el motor con este prefijo, en un
  /// grupo aparte del de alumnos y personal.
  static const prefijoRostro = 'VISITA';

  static String claveRostro(String numero) =>
      '$prefijoRostro${numero.trim().toUpperCase()}';

  /// Número de documento a partir de la clave que devolvió el motor.
  static String? documentoDeClave(String? clave) {
    if (clave == null) return null;
    final mayus = clave.toUpperCase();
    if (!mayus.startsWith(prefijoRostro)) return null;
    final numero = mayus.substring(prefijoRostro.length);
    return numero.isEmpty ? null : numero;
  }

  /// Guarda el rostro del visitante para reconocerlo al salir. Devuelve si
  /// el motor aceptó al menos una de las [muestras].
  Future<bool> registrarRostroVisitante(
    String numero,
    List<Uint8List> muestras,
  ) async {
    final servicio = rostros;
    if (servicio == null || muestras.isEmpty) return false;
    if (!await servicio.iniciar()) return false;
    final clave = claveRostro(numero);
    // Quita lo que hubiera quedado de una visita anterior.
    await servicio.olvidar(clave);
    var guardadas = 0;
    for (var i = 0; i < muestras.length; i++) {
      final resultado = await servicio.registrarMuestra(
        dni: clave,
        jpeg: muestras[i],
        indice: i,
      );
      if (resultado.ok) guardadas++;
    }
    return guardadas > 0;
  }

  List<IngresoCampus> get ingresos => db.ingresos;
  List<Visitante> get visitantes => db.visitantes;

  Future<ResultadoOperacion> registrarIngreso(
    Usuario usuario,
    MetodoMarcado metodo, {
    DateTime? momento,
  }) async {
    final ahora = momento ?? DateTime.now();
    db.ingresos.add(
      IngresoCampus(
        id: db.nuevoId('ing'),
        usuarioId: usuario.id,
        fechaHora: ahora,
        metodo: metodo,
      ),
    );
    await db.guardar();
    return ResultadoOperacion(
      true,
      'Ingreso de ${usuario.nombres} registrado a las ${hhmm(ahora)}. Guardado localmente para sincronización.',
    );
  }

  List<IngresoCampus> ingresosDelDia(DateTime dia) {
    final lista = db.ingresos
        .where((i) => claveFecha(i.fechaHora) == claveFecha(dia))
        .toList();
    lista.sort((a, b) => b.fechaHora.compareTo(a.fechaHora));
    return lista;
  }

  List<IngresoCampus> ingresosRecientes({int limite = 30}) {
    final lista = [...ingresos];
    lista.sort((a, b) => b.fechaHora.compareTo(a.fechaHora));
    return lista.take(limite).toList();
  }

  int ingresosHoy() => ingresosDelDia(DateTime.now()).length;

  /// Revisa el número según el tipo de documento; devuelve el error o null.
  static String? validarDocumento(String tipo, String numero) {
    if (tipo == 'DNI') {
      return RegExp(r'^\d{8}$').hasMatch(numero)
          ? null
          : 'El DNI debe tener 8 dígitos numéricos.';
    }
    return RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch(numero)
        ? null
        : 'El número de $tipo debe tener entre 6 y 12 letras o números.';
  }

  /// Registra el ingreso de un visitante. Sin [registradoPor] se toma como
  /// autorregistro en el terminal de visitas. Con [foto] (JPEG) la guarda.
  Future<ResultadoOperacion> registrarVisitante({
    String tipoDocumento = 'DNI',
    required String dni,
    required String nombres,
    String apellidos = '',
    required String motivo,
    String areaDestino = '',
    bool fotoCapturada = false,
    Uint8List? foto,
    Usuario? registradoPor,
  }) async {
    final numero = dni.trim().toUpperCase();
    final errorDocumento = validarDocumento(tipoDocumento, numero);
    if (errorDocumento != null) {
      return ResultadoOperacion(false, errorDocumento);
    }
    if ('${nombres.trim()} ${apellidos.trim()}'.trim().length < 5) {
      return const ResultadoOperacion(
        false,
        'Ingresa el nombre completo del visitante.',
      );
    }
    if (motivo.trim().isEmpty) {
      return const ResultadoOperacion(false, 'Indica el motivo de la visita.');
    }
    final activo = primero(db.visitantes, (v) => v.dni == numero && v.dentro);
    if (activo != null) {
      return ResultadoOperacion(
        false,
        '${activo.nombreCompleto} ya tiene un ingreso activo desde las ${hhmm(activo.fechaHoraEntrada)}. Registra su salida primero.',
      );
    }
    final id = db.nuevoId('vis');
    final archivo = foto == null ? null : await fotos.guardar(id, foto);
    final ahora = DateTime.now();
    db.visitantes.add(
      Visitante(
        id: id,
        tipoDocumento: tipoDocumento,
        dni: numero,
        nombres: nombres.trim(),
        apellidos: apellidos.trim(),
        motivo: motivo.trim(),
        areaDestino: areaDestino.trim(),
        fotoArchivo: archivo,
        fotoCapturada: archivo != null || fotoCapturada,
        fechaHoraEntrada: ahora,
        registradoPor: registradoPor?.id ?? Visitante.autorregistro,
      ),
    );
    await db.guardar();
    return ResultadoOperacion(
      true,
      'Ingreso de ${nombres.trim()} registrado a las ${hhmm(ahora)}.',
    );
  }

  /// Salida registrada por el propio visitante con su número de documento.
  Future<ResultadoOperacion> registrarSalidaPorDocumento(String numero) async {
    final buscado = numero.trim().toUpperCase();
    final visitante = primero(
      db.visitantes,
      (v) => v.dni == buscado && v.dentro,
    );
    if (visitante == null) {
      return const ResultadoOperacion(
        false,
        'No hay un ingreso activo con ese número de documento.',
      );
    }
    return registrarSalidaVisitante(visitante.id);
  }

  Future<ResultadoOperacion> registrarSalidaVisitante(
    String visitanteId,
  ) async {
    final indice = db.visitantes.indexWhere((v) => v.id == visitanteId);
    if (indice < 0) {
      return const ResultadoOperacion(
        false,
        'No se encontró el registro del visitante.',
      );
    }
    final visitante = db.visitantes[indice];
    if (!visitante.dentro) {
      return const ResultadoOperacion(
        false,
        'La salida de este visitante ya fue registrada.',
      );
    }
    db.visitantes[indice] = visitante.copyWith(fechaHoraSalida: DateTime.now());
    await db.guardar();
    // Ya salió: su rostro deja de estar en el motor.
    final servicio = rostros;
    if (servicio != null) {
      unawaited(servicio.olvidar(claveRostro(visitante.dni)));
    }
    return ResultadoOperacion(
      true,
      'Salida de ${visitante.nombreCompleto} registrada a las ${hhmm(DateTime.now())}.',
    );
  }

  List<Visitante> get visitantesDentroLista {
    final lista = db.visitantes.where((v) => v.dentro).toList();
    lista.sort((a, b) => a.fechaHoraEntrada.compareTo(b.fechaHoraEntrada));
    return lista;
  }

  List<Visitante> get visitantesRecientes {
    final lista = [...visitantes];
    lista.sort((a, b) => b.fechaHoraEntrada.compareTo(a.fechaHoraEntrada));
    return lista;
  }

  int visitantesDentro() => db.visitantes.where((v) => v.dentro).length;

  int visitantesHoy() => db.visitantes
      .where(
        (v) => claveFecha(v.fechaHoraEntrada) == claveFecha(DateTime.now()),
      )
      .length;
}
