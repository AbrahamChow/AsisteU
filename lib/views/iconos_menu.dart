import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Íconos propios del menú de inicio, dibujados a mano con trazos suaves.
/// Cada uno usa un color principal y un acento.
enum IconoMenu { kiosco, visitante, reportes, administracion }

class IconoDibujado extends StatelessWidget {
  const IconoDibujado({
    super.key,
    required this.icono,
    required this.color,
    required this.acento,
    this.tamano = 64,
  });

  final IconoMenu icono;
  final Color color;
  final Color acento;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: tamano,
      child: CustomPaint(
        painter: switch (icono) {
          IconoMenu.kiosco => _KioscoPainter(color, acento),
          IconoMenu.visitante => _VisitantePainter(color, acento),
          IconoMenu.reportes => _ReportesPainter(color, acento),
          IconoMenu.administracion => _AdministracionPainter(color, acento),
        },
      ),
    );
  }
}

Paint _trazo(Color color, double ancho) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = ancho
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _relleno(Color color) => Paint()..color = color;

/// Pantalla de kiosco sobre su base, con un rostro enmarcado y la línea
/// de escaneo dorada.
class _KioscoPainter extends CustomPainter {
  _KioscoPainter(this.color, this.acento);

  final Color color;
  final Color acento;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);
    final linea = _trazo(color, 3.2);

    // Pantalla (relleno suave) y base.
    final pantalla = RRect.fromRectAndRadius(
      const Rect.fromLTWH(8, 6, 48, 38),
      const Radius.circular(7),
    );
    canvas.drawRRect(pantalla, linea);
    canvas.drawLine(const Offset(32, 44), const Offset(32, 52), linea);
    canvas.drawLine(const Offset(22, 56), const Offset(42, 56), linea);

    // Esquinas del encuadre.
    final esquina = _trazo(color, 2.6);
    const l = 6.0;
    for (final (x, y, dx, dy) in const [
      (16.0, 12.0, 1.0, 1.0),
      (48.0, 12.0, -1.0, 1.0),
      (16.0, 38.0, 1.0, -1.0),
      (48.0, 38.0, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + l * dx, y), esquina);
      canvas.drawLine(Offset(x, y), Offset(x, y + l * dy), esquina);
    }

    // Rostro.
    final cara = _trazo(color, 2.4);
    canvas.drawCircle(const Offset(32, 24), 7, cara);
    canvas.drawCircle(const Offset(29.5, 23), 1.1, _relleno(color));
    canvas.drawCircle(const Offset(34.5, 23), 1.1, _relleno(color));
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(32, 25), radius: 3),
      0.3,
      math.pi - 0.6,
      false,
      _trazo(color, 1.8),
    );

    // Línea de escaneo.
    canvas.drawLine(
      const Offset(19, 33.5),
      const Offset(45, 33.5),
      _trazo(acento, 3),
    );
  }

  @override
  bool shouldRepaint(covariant _KioscoPainter old) =>
      old.color != color || old.acento != acento;
}

/// Credencial de visita colgando de su cinta, con foto y líneas de datos.
class _VisitantePainter extends CustomPainter {
  _VisitantePainter(this.color, this.acento);

  final Color color;
  final Color acento;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);
    final linea = _trazo(color, 3.2);

    // Cinta dorada que sostiene la credencial.
    final cinta = _trazo(acento, 3);
    canvas.drawLine(const Offset(22, 4), const Offset(29, 16), cinta);
    canvas.drawLine(const Offset(42, 4), const Offset(35, 16), cinta);

    // Credencial.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 16, 40, 44),
        const Radius.circular(7),
      ),
      linea,
    );
    canvas.drawLine(
      const Offset(27, 22),
      const Offset(37, 22),
      _trazo(color, 2.6),
    );

    // Foto: busto dentro de un recuadro.
    final foto = _trazo(color, 2.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(19, 28, 16, 18),
        const Radius.circular(3),
      ),
      foto,
    );
    canvas.drawCircle(const Offset(27, 35), 3.4, foto);
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(27, 46), radius: 6),
      math.pi,
      math.pi,
      false,
      foto,
    );

    // Datos.
    final datos = _trazo(color, 2.4);
    canvas.drawLine(const Offset(39, 31), const Offset(45, 31), datos);
    canvas.drawLine(const Offset(39, 37), const Offset(45, 37), datos);
    canvas.drawLine(
      const Offset(19, 53),
      const Offset(45, 53),
      _trazo(acento, 2.6),
    );
  }

  @override
  bool shouldRepaint(covariant _VisitantePainter old) =>
      old.color != color || old.acento != acento;
}

/// Hoja con barras ascendentes y una línea de tendencia con su punto.
class _ReportesPainter extends CustomPainter {
  _ReportesPainter(this.color, this.acento);

  final Color color;
  final Color acento;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);
    final linea = _trazo(color, 3.2);

    // Hoja con esquina doblada.
    final hoja = Path()
      ..moveTo(14, 6)
      ..lineTo(40, 6)
      ..lineTo(52, 18)
      ..lineTo(52, 54)
      ..quadraticBezierTo(52, 58, 48, 58)
      ..lineTo(16, 58)
      ..quadraticBezierTo(12, 58, 12, 54)
      ..lineTo(12, 10)
      ..quadraticBezierTo(12, 6, 16, 6)
      ..close();
    canvas.drawPath(hoja, linea);
    final pliegue = Path()
      ..moveTo(40, 6)
      ..lineTo(40, 15)
      ..quadraticBezierTo(40, 18, 43, 18)
      ..lineTo(52, 18);
    canvas.drawPath(pliegue, linea);

    // Barras.
    final barra = _relleno(color);
    for (final (x, alto) in const [(19.0, 8.0), (28.0, 14.0), (37.0, 20.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 50 - alto, 6, alto),
          const Radius.circular(2),
        ),
        barra,
      );
    }

    // Tendencia.
    final tendencia = Path()
      ..moveTo(18, 33)
      ..lineTo(27, 27)
      ..lineTo(34, 30)
      ..lineTo(44, 22);
    canvas.drawPath(tendencia, _trazo(acento, 2.6));
    canvas.drawCircle(const Offset(44, 22), 3.2, _relleno(acento));
  }

  @override
  bool shouldRepaint(covariant _ReportesPainter old) =>
      old.color != color || old.acento != acento;
}

/// Escudo con un engranaje al centro y un pequeño visto de acento.
class _AdministracionPainter extends CustomPainter {
  _AdministracionPainter(this.color, this.acento);

  final Color color;
  final Color acento;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    canvas.scale(s);
    final linea = _trazo(color, 3.2);

    final escudo = Path()
      ..moveTo(32, 5)
      ..lineTo(52, 12)
      ..lineTo(52, 29)
      ..cubicTo(52, 44, 43, 54, 32, 59)
      ..cubicTo(21, 54, 12, 44, 12, 29)
      ..lineTo(12, 12)
      ..close();
    canvas.drawPath(escudo, linea);

    // Engranaje.
    const centro = Offset(32, 30);
    final diente = _trazo(color, 3.4)..strokeCap = StrokeCap.butt;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        centro + Offset(math.cos(a), math.sin(a)) * 9,
        centro + Offset(math.cos(a), math.sin(a)) * 13,
        diente,
      );
    }
    canvas.drawCircle(centro, 9.5, _trazo(color, 3));
    canvas.drawCircle(centro, 3.6, _relleno(acento));
  }

  @override
  bool shouldRepaint(covariant _AdministracionPainter old) =>
      old.color != color || old.acento != acento;
}
