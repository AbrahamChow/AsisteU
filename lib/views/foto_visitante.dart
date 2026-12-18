// Vista: miniatura con la foto de un visitante; al tocarla se agranda.
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/helpers.dart';
import '../models/models.dart';
import '../services/fotos_visitantes.dart';

class FotoVisitante extends StatefulWidget {
  const FotoVisitante({super.key, required this.visitante, this.radio = 24});

  final Visitante visitante;
  final double radio;

  @override
  State<FotoVisitante> createState() => _FotoVisitanteState();
}

class _FotoVisitanteState extends State<FotoVisitante> {
  late Future<File?> _archivo;

  @override
  void initState() {
    super.initState();
    _archivo = FotosVisitantes.instancia.archivo(widget.visitante.fotoArchivo);
  }

  @override
  void didUpdateWidget(covariant FotoVisitante oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visitante.fotoArchivo != widget.visitante.fotoArchivo) {
      _archivo = FotosVisitantes.instancia.archivo(
        widget.visitante.fotoArchivo,
      );
    }
  }

  void _ampliar(File archivo) {
    final v = widget.visitante;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(v.nombreCompleto),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(archivo, width: 360, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            Text(
              '${v.documento} · Ingreso ${fechaHoraCorta(v.fechaHoraEntrada)}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inicial = widget.visitante.nombres.isEmpty
        ? '?'
        : widget.visitante.nombres.substring(0, 1).toUpperCase();
    return FutureBuilder<File?>(
      future: _archivo,
      builder: (context, foto) {
        final archivo = foto.data;
        if (archivo == null) {
          return CircleAvatar(radius: widget.radio, child: Text(inicial));
        }
        return Tooltip(
          message: 'Ver foto',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _ampliar(archivo),
            child: CircleAvatar(
              radius: widget.radio,
              backgroundImage: FileImage(archivo),
            ),
          ),
        );
      },
    );
  }
}
