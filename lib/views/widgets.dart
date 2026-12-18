import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/helpers.dart';
import '../core/theme.dart';
import '../models/models.dart';

// -----------------------------------------------------------------------------
// Sistema de diseño de AsisteU — minimalista
//
// Principios: superficies planas, jerarquía por tipografía y espacio (no por
// cajas), líneas finas para separar, color solo como acento semántico.
// -----------------------------------------------------------------------------

/// Contenedor estándar de página: ocupa todo el ancho disponible.
class CuerpoPagina extends StatelessWidget {
  final List<Widget> hijos;
  final EdgeInsets? padding;

  const CuerpoPagina({super.key, required this.hijos, this.padding});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final lateral = c.maxWidth >= 1100 ? AppEspacio.xl : AppEspacio.base;
        return ListView.separated(
          padding:
              padding ??
              EdgeInsets.fromLTRB(
                lateral,
                AppEspacio.lg,
                lateral,
                AppEspacio.xl,
              ),
          itemCount: hijos.length,
          itemBuilder: (_, i) => hijos[i],
          separatorBuilder: (_, _) => const SizedBox(height: AppEspacio.lg),
        );
      },
    );
  }
}

/// Reparte los elementos en tantas columnas como quepan (mín. [anchoMinimo]).
class RejillaAdaptable extends StatelessWidget {
  final List<Widget> hijos;
  final double anchoMinimo;
  final int columnasMax;
  final double separacion;

  const RejillaAdaptable({
    super.key,
    required this.hijos,
    this.anchoMinimo = 420,
    this.columnasMax = 4,
    this.separacion = AppEspacio.lg,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final sep = separacion;
        final columnas = ((c.maxWidth + sep) / (anchoMinimo + sep))
            .floor()
            .clamp(1, columnasMax);
        final ancho = (c.maxWidth - sep * (columnas - 1)) / columnas;
        return Wrap(
          spacing: sep,
          runSpacing: AppEspacio.md,
          children: [for (final h in hijos) SizedBox(width: ancho, child: h)],
        );
      },
    );
  }
}

/// Cabecera de página o módulo: título, descripción y acciones a la derecha.
class EncabezadoModulo extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final List<Widget> acciones;

  const EncabezadoModulo({
    super.key,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    this.acciones = const [],
  });

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final bloque = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titulo, style: texto.headlineSmall),
        if (descripcion.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(descripcion, style: texto.bodySmall),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (acciones.isEmpty) return bloque;
        if (c.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bloque,
              const SizedBox(height: AppEspacio.md),
              Wrap(
                spacing: AppEspacio.sm,
                runSpacing: AppEspacio.sm,
                children: acciones,
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: bloque),
            const SizedBox(width: AppEspacio.base),
            Wrap(spacing: AppEspacio.sm, children: acciones),
          ],
        );
      },
    );
  }
}

/// Barra de herramientas para listados: búsqueda, filtros y acción principal.
class BarraListado extends StatelessWidget {
  final String pista;
  final ValueChanged<String> onBuscar;
  final List<Widget> filtros;
  final Widget? accion;

  const BarraListado({
    super.key,
    required this.pista,
    required this.onBuscar,
    this.filtros = const [],
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final buscador = TextField(
          onChanged: onBuscar,
          decoration: InputDecoration(
            hintText: pista,
            prefixIcon: const Icon(Icons.search, size: 18),
          ),
        );
        if (c.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buscador,
              if (filtros.isNotEmpty) ...[
                const SizedBox(height: AppEspacio.sm),
                Wrap(
                  spacing: AppEspacio.sm,
                  runSpacing: AppEspacio.sm,
                  children: filtros,
                ),
              ],
              if (accion != null) ...[
                const SizedBox(height: AppEspacio.sm),
                Align(alignment: Alignment.centerRight, child: accion!),
              ],
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: buscador),
            for (final f in filtros) ...[
              const SizedBox(width: AppEspacio.sm),
              f,
            ],
            if (accion != null) ...[
              const SizedBox(width: AppEspacio.base),
              accion!,
            ],
          ],
        );
      },
    );
  }
}

/// Etiqueta de estado discreta: punto de color + texto.
class Etiqueta extends StatelessWidget {
  final String texto;
  final Color color;
  final IconData? icono;

  const Etiqueta(this.texto, {super.key, required this.color, this.icono});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Etiqueta redondeada con fondo suave (cargo, estado del rostro…).
class Pastilla extends StatelessWidget {
  final String texto;
  final Color color;
  final bool conPunto;

  const Pastilla(
    this.texto, {
    super.key,
    required this.color,
    this.conPunto = false,
  });

  /// Pastilla con el color propio de cada rol.
  factory Pastilla.rol(Rol rol) =>
      Pastilla(rol.etiquetaCorta, color: colorRol(rol));

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (conPunto) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                texto,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color colorRol(Rol rol) => switch (rol) {
  Rol.docente => const Color(0xFF1F4E8C),
  Rol.admin => const Color(0xFF5B3F8C),
  Rol.director => AppColores.exito,
  Rol.seguridad => const Color(0xFF7A5A1F),
  Rol.administrativo => const Color(0xFF4A5560),
  Rol.alumno => const Color(0xFF3F7A72),
};

Color colorDeTexto(String texto) =>
    AppColores.paleta[texto.codeUnits.fold<int>(0, (a, c) => a + c) %
        AppColores.paleta.length];

/// Avatar sobrio con iniciales.
class AvatarPersona extends StatelessWidget {
  final Usuario usuario;
  final double radio;
  final bool conRostro;

  const AvatarPersona({
    super.key,
    required this.usuario,
    this.radio = 18,
    this.conRostro = false,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radio,
          backgroundColor: colorDeTexto(usuario.dni),
          child: Text(
            usuario.iniciales,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: radio * 0.62,
            ),
          ),
        ),
        if (conRostro)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radio * 0.5,
              height: radio * 0.5,
              decoration: BoxDecoration(
                color: AppColores.exito,
                shape: BoxShape.circle,
                border: Border.all(color: esquema.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Lista de filas separadas por líneas finas (estilo tabla).
class ListaFilas extends StatelessWidget {
  final List<Widget> hijos;

  const ListaFilas({super.key, required this.hijos});

  @override
  Widget build(BuildContext context) {
    final linea = Theme.of(context).colorScheme.outlineVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: linea),
          bottom: BorderSide(color: linea),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < hijos.length; i++) ...[
            if (i > 0) const Divider(),
            hijos[i],
          ],
        ],
      ),
    );
  }
}

/// Fila interactiva de listado (persona, curso, filial…). En pantallas anchas
/// las etiquetas se alinean en columna a la derecha del título.
class TarjetaItem extends StatelessWidget {
  final Widget inicio;
  final String titulo;
  final String? subtitulo;
  final List<Widget> etiquetas;
  final Widget? fin;
  final VoidCallback? onTap;

  const TarjetaItem({
    super.key,
    required this.inicio,
    required this.titulo,
    this.subtitulo,
    this.etiquetas = const [],
    this.fin,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final esquema = Theme.of(context).colorScheme;
    final principal = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titulo, style: texto.titleSmall, overflow: TextOverflow.ellipsis),
        if (subtitulo != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitulo!,
            style: texto.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
    final marcas = Wrap(
      spacing: AppEspacio.base,
      runSpacing: AppEspacio.xs,
      children: etiquetas,
    );
    return InkWell(
      onTap: onTap,
      hoverColor: esquema.primary.withValues(alpha: 0.03),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppEspacio.sm,
          vertical: AppEspacio.md,
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final ancho = c.maxWidth >= 880 && etiquetas.isNotEmpty;
            return Row(
              children: [
                inicio,
                const SizedBox(width: AppEspacio.md),
                if (ancho) ...[
                  Expanded(flex: 4, child: principal),
                  const SizedBox(width: AppEspacio.base),
                  Expanded(flex: 5, child: marcas),
                ] else
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        principal,
                        if (etiquetas.isNotEmpty) ...[
                          const SizedBox(height: AppEspacio.sm),
                          marcas,
                        ],
                      ],
                    ),
                  ),
                if (fin != null) ...[
                  const SizedBox(width: AppEspacio.sm),
                  fin!,
                ],
                if (onTap != null && fin == null)
                  Icon(Icons.chevron_right, size: 18, color: esquema.outline),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Estado vacío con llamado a la acción.
class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String mensaje;
  final String? textoAccion;
  final VoidCallback? onAccion;

  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.textoAccion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppEspacio.xl * 1.5,
        horizontal: AppEspacio.lg,
      ),
      child: Column(
        children: [
          Icon(icono, size: 32, color: esquema.outline),
          const SizedBox(height: AppEspacio.md),
          Text(titulo, style: texto.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppEspacio.xs),
          Text(mensaje, style: texto.bodySmall, textAlign: TextAlign.center),
          if (textoAccion != null && onAccion != null) ...[
            const SizedBox(height: AppEspacio.lg),
            FilledButton(onPressed: onAccion, child: Text(textoAccion!)),
          ],
        ],
      ),
    );
  }
}

/// Título de grupo dentro de un formulario o listado.
class TituloGrupo extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final Widget? accion;

  const TituloGrupo(this.texto, {super.key, this.icono, this.accion});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppEspacio.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(texto, style: Theme.of(context).textTheme.titleSmall),
          ),
          ?accion,
        ],
      ),
    );
  }
}

/// Columna de una [TablaDatos].
class ColumnaTabla {
  final String titulo;
  final int flex;
  final bool numerica;

  const ColumnaTabla(this.titulo, {this.flex = 2, this.numerica = false});
}

/// Fila de una [TablaDatos]: una celda por columna.
class FilaTabla {
  final List<Widget> celdas;
  final VoidCallback? onTap;

  const FilaTabla(this.celdas, {this.onTap});
}

/// Tabla simple con encabezados de columna. En pantallas angostas cada fila se
/// muestra apilada (encabezado: valor) para que siga siendo legible.
class TablaDatos extends StatelessWidget {
  final List<ColumnaTabla> columnas;
  final List<FilaTabla> filas;

  const TablaDatos({super.key, required this.columnas, required this.filas});

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        final angosta = c.maxWidth < 760;
        Widget fila(FilaTabla f) {
          final contenido = angosta
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    f.celdas.first,
                    for (var i = 1; i < f.celdas.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 110,
                              child: Text(
                                columnas[i].titulo,
                                style: texto.bodySmall,
                              ),
                            ),
                            Expanded(child: f.celdas[i]),
                          ],
                        ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    for (var i = 0; i < columnas.length; i++)
                      Expanded(
                        flex: columnas[i].flex,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: AppEspacio.base,
                          ),
                          child: Align(
                            alignment: columnas[i].numerica
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: f.celdas[i],
                          ),
                        ),
                      ),
                    SizedBox(
                      width: 20,
                      child: f.onTap == null
                          ? null
                          : Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: esquema.outline,
                            ),
                    ),
                  ],
                );
          return InkWell(
            onTap: f.onTap,
            hoverColor: esquema.primary.withValues(alpha: 0.035),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppEspacio.sm,
                vertical: 10,
              ),
              child: contenido,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!angosta)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppEspacio.sm,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: esquema.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    for (final col in columnas)
                      Expanded(
                        flex: col.flex,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: AppEspacio.base,
                          ),
                          child: Text(
                            col.titulo,
                            textAlign: col.numerica
                                ? TextAlign.right
                                : TextAlign.left,
                            style: texto.labelMedium?.copyWith(
                              color: esquema.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 20),
                  ],
                ),
              ),
            for (var i = 0; i < filas.length; i++) ...[
              if (i > 0) const Divider(),
              fila(filas[i]),
            ],
            const Divider(),
          ],
        );
      },
    );
  }
}

/// Texto de celda: principal (oscuro) con secundario opcional debajo.
class CeldaTexto extends StatelessWidget {
  final String texto;
  final String? secundario;
  final Color? color;
  final bool fuerte;

  const CeldaTexto(
    this.texto, {
    super.key,
    this.secundario,
    this.color,
    this.fuerte = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          texto,
          overflow: TextOverflow.ellipsis,
          style: (fuerte ? t.titleSmall : t.bodyMedium)?.copyWith(
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (secundario != null && secundario!.isNotEmpty)
          Text(
            secundario!,
            overflow: TextOverflow.ellipsis,
            style: t.bodySmall,
          ),
      ],
    );
  }
}

/// Campo de formulario con la etiqueta encima (más fácil de leer y llenar).
class Campo extends StatelessWidget {
  final String etiqueta;
  final Widget child;
  final bool obligatorio;
  final String? ayuda;

  const Campo({
    super.key,
    required this.etiqueta,
    required this.child,
    this.obligatorio = false,
    this.ayuda,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final esquema = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: etiqueta,
            children: [
              if (obligatorio)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: esquema.error),
                ),
            ],
          ),
          style: t.labelLarge?.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 6),
        child,
        if (ayuda != null) ...[
          const SizedBox(height: 4),
          Text(ayuda!, style: t.bodySmall),
        ],
      ],
    );
  }
}

/// Coloca campos en columnas que se apilan en pantallas angostas.
class FilaCampos extends StatelessWidget {
  final List<Widget> campos;
  final List<int>? flex;

  const FilaCampos(this.campos, {super.key, this.flex});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < campos.length; i++) ...[
                if (i > 0) const SizedBox(height: AppEspacio.base),
                campos[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < campos.length; i++) ...[
              if (i > 0) const SizedBox(width: AppEspacio.base),
              Expanded(flex: flex?[i] ?? 1, child: campos[i]),
            ],
          ],
        );
      },
    );
  }
}

/// Solo dígitos, con longitud máxima opcional (DNI, teléfono).
List<TextInputFormatter> soloDigitos([int? max]) => [
  FilteringTextInputFormatter.digitsOnly,
  if (max != null) LengthLimitingTextInputFormatter(max),
];

/// Formato de hora HH:MM mientras se escribe (p. ej. "0730" → "07:30").
class FormatoHora extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue nuevo,
  ) {
    final digitos = nuevo.text.replaceAll(RegExp(r'\D'), '');
    final recorte = digitos.length > 4 ? digitos.substring(0, 4) : digitos;
    final texto = recorte.length <= 2
        ? recorte
        : '${recorte.substring(0, 2)}:${recorte.substring(2)}';
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// Valida "HH:MM" en 24 h. Devuelve null si es válida.
String? validarHora(String? v) {
  final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(v ?? '');
  if (m == null) return 'Usa HH:MM';
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return 'Hora inválida';
  return null;
}

void avisar(BuildContext context, String mensaje, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(mensaje),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ),
  );
}

/// Indicador numérico: etiqueta, valor y detalle, con una línea de acento.
class StatCard extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;
  final Color? color;
  final String? detalle;

  const StatCard({
    super.key,
    required this.icono,
    required this.etiqueta,
    required this.valor,
    this.color,
    this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final esquema = Theme.of(context).colorScheme;
    final destacar = color == AppColores.aviso || color == AppColores.peligro;
    final tono = color ?? esquema.primary;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: esquema.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tono.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 21, color: tono),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  valor,
                  style: texto.headlineSmall?.copyWith(
                    fontSize: 28,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    color: destacar ? color : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  etiqueta,
                  style: texto.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
                if (detalle != null)
                  Text(
                    detalle!,
                    style: texto.labelSmall?.copyWith(color: AppColores.aviso),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Sección de contenido: título, subtítulo y acción, sin caja contenedora.
class TarjetaSeccion extends StatelessWidget {
  final String titulo;
  final Widget hijo;
  final Widget? accion;
  final String? subtitulo;

  const TarjetaSeccion({
    super.key,
    required this.titulo,
    required this.hijo,
    this.accion,
    this.subtitulo,
  });

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: texto.titleMedium),
                  if (subtitulo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitulo!, style: texto.bodySmall),
                    ),
                ],
              ),
            ),
            if (accion != null) ...[
              const SizedBox(width: AppEspacio.md),
              accion!,
            ],
          ],
        ),
        const SizedBox(height: AppEspacio.sm),
        const Divider(),
        const SizedBox(height: AppEspacio.md),
        hijo,
      ],
    );
  }
}

class PaginaDetalle extends StatelessWidget {
  final String titulo;
  final Widget child;

  const PaginaDetalle({super.key, required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: child,
    );
  }
}

class ListaVacia extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String mensaje;

  const ListaVacia({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EstadoVacio(icono: icono, titulo: titulo, mensaje: mensaje),
    );
  }
}

/// Nota informativa discreta con línea lateral de color.
class BannerNota extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Color? color;
  final Widget? accion;

  const BannerNota({
    super.key,
    required this.icono,
    required this.texto,
    this.color,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final tono = color ?? esquema.primary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppEspacio.md,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: tono.withValues(alpha: 0.045),
        border: Border(left: BorderSide(color: tono, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: tono, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: esquema.onSurface.withValues(alpha: 0.82)),
            ),
          ),
          if (accion != null) ...[
            const SizedBox(width: AppEspacio.sm),
            accion!,
          ],
        ],
      ),
    );
  }
}

class ChipSugerencia extends StatelessWidget {
  const ChipSugerencia({super.key});

  @override
  Widget build(BuildContext context) {
    return const Etiqueta(
      'Destino probable · sugerencia',
      color: AppColores.aviso,
    );
  }
}

class InfoAula extends StatelessWidget {
  final BloqueHorario bloque;
  final bool mostrarSugerencia;

  const InfoAula({
    super.key,
    required this.bloque,
    this.mostrarSugerencia = true,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 16,
              color: esquema.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ubicacionAula(bloque),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        if (bloque.aulaPorConfirmar && mostrarSugerencia) ...[
          const SizedBox(height: 6),
          const ChipSugerencia(),
        ],
      ],
    );
  }
}

class EstadoJustificacionChip extends StatelessWidget {
  final EstadoJustificacion estado;

  const EstadoJustificacionChip({super.key, required this.estado});

  @override
  Widget build(BuildContext context) {
    return Etiqueta(estado.etiqueta, color: colorEstadoJustificacion(estado));
  }
}

class MetodoChip extends StatelessWidget {
  final MetodoMarcado metodo;

  const MetodoChip({super.key, required this.metodo});

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(metodo.icono, size: 14, color: esquema.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(metodo.etiqueta, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

/// Primer nombre sin títulos como "Ing." o "Dra." ("Ing. Juan Tapia" → "Juan").
String _primerNombre(String nombres) {
  final partes = nombres.split(' ').where((p) => p.isNotEmpty);
  return partes.firstWhere((p) => !p.endsWith('.'), orElse: () => nombres);
}

class CabeceraUsuario extends StatelessWidget {
  final Usuario usuario;

  const CabeceraUsuario({super.key, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppEspacio.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${saludoDelDia()}, ${_primerNombre(usuario.nombres)}',
            style: texto.headlineSmall?.copyWith(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            fechaLarga(DateTime.now()),
            style: texto.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Acceso directo: fila con borde fino, icono y flecha.
class AccionRapida extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final VoidCallback onTap;

  const AccionRapida({
    super.key,
    required this.icono,
    required this.titulo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final radio = BorderRadius.circular(10);
    return Material(
      color: Colors.white,
      borderRadius: radio,
      child: InkWell(
        onTap: onTap,
        borderRadius: radio,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: radio,
            border: Border.all(color: esquema.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: esquema.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icono, color: esquema.primary, size: 19),
              ),
              const SizedBox(width: AppEspacio.md),
              Expanded(
                child: Text(
                  titulo,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              Icon(Icons.arrow_forward, size: 16, color: esquema.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class DatoLinea extends StatelessWidget {
  final String etiqueta;
  final String valor;

  const DatoLinea({super.key, required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(etiqueta, style: texto.bodySmall)),
          Expanded(child: Text(valor, style: texto.bodyMedium)),
        ],
      ),
    );
  }
}

Future<bool> dialogoVerificacion(
  BuildContext context, {
  required IconData icono,
  required String titulo,
  required String descripcion,
  String boton = 'Verificar',
}) async {
  final resultado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(icono, size: 32),
      title: Text(titulo),
      content: Text(descripcion),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(boton),
        ),
      ],
    ),
  );
  return resultado ?? false;
}

Future<bool> confirmarAccion(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String confirmar = 'Confirmar',
  bool peligroso = false,
}) async {
  final resultado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: peligroso
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                  foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmar),
        ),
      ],
    ),
  );
  return resultado ?? false;
}

Future<void> exportarCsv(
  BuildContext context,
  String nombre,
  String contenido,
) async {
  final filas = contenido.trim().isEmpty
      ? 0
      : contenido.trim().split('\n').length;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final esquema = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: Text('Exportar $nombre'),
        content: SizedBox(
          width: 640,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$filas filas · CSV con separador ";"',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(maxHeight: 320),
                width: double.maxFinite,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: esquema.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: esquema.outlineVariant),
                ),
                child: Scrollbar(
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SelectableText(
                        contenido,
                        style: const TextStyle(
                          fontFamily: 'Consolas',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: contenido));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('CSV de $nombre copiado al portapapeles.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_all_outlined, size: 18),
            label: const Text('Copiar CSV'),
          ),
        ],
      );
    },
  );
}
