import 'package:flutter/material.dart';

/// Tema minimalista y profesional de AsisteU: superficies planas, bordes
/// finos, tipografía Segoe UI y el color institucional solo como acento.
class AppTheme {
  static const Color semilla = Color(0xFF1F4E8C);
  static const Color oro = Color(0xFFF2B705);

  static const String fuente = 'Segoe UI';
  static const List<String> fuentesRespaldo = [
    'Segoe UI Variable Text',
    'Inter',
    'Roboto',
    'Arial',
  ];

  static ThemeData get claro => _construir(Brightness.light);

  static ThemeData get oscuro => _construir(Brightness.dark);

  static ThemeData _construir(Brightness brillo) {
    final claro = brillo == Brightness.light;
    final base = ColorScheme.fromSeed(seedColor: semilla, brightness: brillo);
    final esquema = base.copyWith(
      primary: claro ? semilla : base.primary,
      surface: claro ? Colors.white : const Color(0xFF15171A),
      onSurface: claro ? const Color(0xFF1A1C1E) : const Color(0xFFE6E7E9),
      onSurfaceVariant: claro
          ? const Color(0xFF6B7178)
          : const Color(0xFF9EA4AB),
      outline: claro ? const Color(0xFFB9BEC4) : const Color(0xFF5A6067),
      outlineVariant: claro ? const Color(0xFFE6E8EB) : const Color(0xFF2C3035),
      surfaceContainerLowest: claro ? Colors.white : const Color(0xFF111315),
      surfaceContainerLow: claro
          ? const Color(0xFFFAFAFB)
          : const Color(0xFF1A1C1F),
      surfaceContainer: claro
          ? const Color(0xFFF5F6F7)
          : const Color(0xFF1E2024),
      surfaceContainerHigh: claro
          ? const Color(0xFFF0F1F3)
          : const Color(0xFF24272B),
      surfaceContainerHighest: claro
          ? const Color(0xFFEBEDEF)
          : const Color(0xFF2A2D31),
      primaryContainer: claro ? const Color(0xFFE8EEF7) : base.primaryContainer,
      onPrimaryContainer: claro ? semilla : base.onPrimaryContainer,
    );
    final fondo = esquema.surface;
    final linea = esquema.outlineVariant;
    final radio = BorderRadius.circular(6);

    final tipografia =
        (claro ? Typography.blackMountainView : Typography.whiteMountainView)
            .apply(
              fontFamily: fuente,
              fontFamilyFallback: fuentesRespaldo,
              bodyColor: esquema.onSurface,
              displayColor: esquema.onSurface,
            );
    final textos = tipografia.copyWith(
      headlineSmall: tipografia.headlineSmall?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleLarge: tipografia.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      titleMedium: tipografia.titleMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: tipografia.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: tipografia.bodyLarge?.copyWith(fontSize: 14.5, height: 1.4),
      bodyMedium: tipografia.bodyMedium?.copyWith(fontSize: 14, height: 1.4),
      bodySmall: tipografia.bodySmall?.copyWith(
        fontSize: 12.5,
        height: 1.35,
        color: esquema.onSurfaceVariant,
      ),
      labelLarge: tipografia.labelLarge?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: tipografia.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: tipografia.labelSmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: esquema.onSurfaceVariant,
        letterSpacing: 0.1,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      fontFamily: fuente,
      fontFamilyFallback: fuentesRespaldo,
      textTheme: textos,
      scaffoldBackgroundColor: fondo,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: esquema.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: linea)),
        titleTextStyle: textos.titleLarge,
      ),
      // Tarjetas planas: sin relleno, sin sombra ni borde. La estructura se
      // marca con espacio y líneas divisorias, no con cajas.
      cardTheme: const CardThemeData(
        elevation: 0,
        color: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: esquema.onSurfaceVariant, fontSize: 13.5),
        floatingLabelStyle: TextStyle(color: esquema.primary, fontSize: 13.5),
        hintStyle: TextStyle(color: esquema.outline, fontSize: 13.5),
        prefixIconColor: esquema.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: radio,
          borderSide: BorderSide(color: linea),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radio,
          borderSide: BorderSide(color: esquema.outline.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radio,
          borderSide: BorderSide(color: esquema.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radio,
          borderSide: BorderSide(color: esquema.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: radio),
          textStyle: textos.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          foregroundColor: esquema.onSurface,
          side: BorderSide(color: esquema.outline.withValues(alpha: 0.7)),
          shape: RoundedRectangleBorder(borderRadius: radio),
          textStyle: textos.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radio),
          textStyle: textos.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: esquema.onSurfaceVariant,
          shape: RoundedRectangleBorder(borderRadius: radio),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        // Aviso compacto (no de lado a lado) y con su botón para cerrarlo.
        width: 440,
        showCloseIcon: true,
        closeIconColor: esquema.surface,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: esquema.onSurface,
        contentTextStyle: TextStyle(color: esquema.surface, fontFamily: fuente),
        shape: RoundedRectangleBorder(borderRadius: radio),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: fondo,
        surfaceTintColor: Colors.transparent,
        indicatorColor: esquema.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 64,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: esquema.surfaceContainerLow,
        indicatorColor: esquema.primaryContainer,
        indicatorShape: RoundedRectangleBorder(borderRadius: radio),
        selectedIconTheme: IconThemeData(color: esquema.primary, size: 20),
        unselectedIconTheme: IconThemeData(
          color: esquema.onSurfaceVariant,
          size: 20,
        ),
        selectedLabelTextStyle: textos.labelLarge?.copyWith(
          color: esquema.primary,
        ),
        unselectedLabelTextStyle: textos.labelLarge?.copyWith(
          color: esquema.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: DividerThemeData(color: linea, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: fondo,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        titleTextStyle: textos.titleLarge,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: fondo,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: radio,
          side: BorderSide(color: linea),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: esquema.onSurface,
        unselectedLabelColor: esquema.onSurfaceVariant,
        indicatorColor: esquema.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: linea,
        overlayColor: WidgetStatePropertyAll(
          esquema.primary.withValues(alpha: 0.04),
        ),
        labelStyle: TextStyle(
          fontFamily: fuente,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fuente,
          fontWeight: FontWeight.w500,
          fontSize: 13.5,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: fondo,
        selectedColor: esquema.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: radio),
        side: BorderSide(color: linea),
        labelStyle: TextStyle(
          color: esquema.onSurface,
          fontSize: 12.5,
          fontFamily: fuente,
        ),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: esquema.onSurfaceVariant,
        titleTextStyle: textos.bodyMedium,
        subtitleTextStyle: textos.bodySmall,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        side: BorderSide(color: esquema.outline, width: 1.4),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStatePropertyAll(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radio),
          side: BorderSide(color: linea),
          selectedBackgroundColor: esquema.primaryContainer,
          textStyle: textos.labelLarge,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: esquema.primary,
        linearTrackColor: esquema.surfaceContainerHigh,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: esquema.onSurface,
          borderRadius: radio,
        ),
        textStyle: TextStyle(
          color: esquema.surface,
          fontSize: 12,
          fontFamily: fuente,
        ),
      ),
    );
  }
}

/// Escala de espaciado (rejilla de 4 dp) usada en todas las pantallas.
abstract class AppEspacio {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double base = 16;
  static const double lg = 24;
  static const double xl = 32;
}

/// Colores semánticos sobrios (estados de asistencia, avisos).
abstract class AppColores {
  static const Color exito = Color(0xFF2F7D4F);
  static const Color aviso = Color(0xFFB7791F);
  static const Color peligro = Color(0xFFB4372F);
  static const Color info = Color(0xFF2F5F9E);

  /// Tonos apagados para avatares e identificadores.
  static const List<Color> paleta = [
    Color(0xFF3B5B85),
    Color(0xFF3F7A72),
    Color(0xFF6A5A8C),
    Color(0xFF8A5A6B),
    Color(0xFF8A6A3F),
    Color(0xFF4F7A4F),
    Color(0xFF5A6570),
  ];
}
