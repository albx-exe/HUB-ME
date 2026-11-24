import 'package:material_ui/material_ui.dart';

/// Palette ispirata a Messina.
abstract final class AppColors {
  static const strait = Color(0xFF004E89); // blu dello Stretto
  static const sea = Color(0xFF0096C7); // azzurro mare
  static const citrus = Color(0xFFF4A261); // giallo/oro agrumi
  static const messinaRed = Color(0xFFD62828); // rosso Messina
  static const background = Color(0xFFF8F9FA);
  static const ink = Color(0xFF14213D);
  static const muted = Color(0xFF5C677D);
  static const outline = Color(0xFFE3E8EF);

  // Notte sullo Stretto.
  static const nightBackground = Color(0xFF05080D);
  static const nightCard = Color(0xFF0C1219);
  static const nightOutline = Color(0xFF303B49);
  static const nightInk = Color(0xFFEAF1F8);
  static const nightMuted = Color(0xFF9FB2C6);
  static const nightPrimary = Color(0xFF6FC7F2);
  static const nightRed = Color(0xFFFF8A80);

  static const seaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [strait, Color(0xFF0077B6), sea],
  );
}

/// Colori che cambiano tra tema chiaro e scuro.
extension HubColors on BuildContext {
  ColorScheme get _scheme => Theme.of(this).colorScheme;

  Color get ink => _scheme.onSurface;
  Color get muted => _scheme.onSurfaceVariant;

  /// Blu leggibile come testo o icona.
  Color get accent => _scheme.primary;

  /// Rosso leggibile come testo o icona.
  Color get alert => _scheme.error;
  Color get card => _scheme.surfaceContainerLow;
  bool get isDark => _scheme.brightness == Brightness.dark;
}

/// Tema Hub-ME (Material 3), chiaro e scuro.
abstract final class AppTheme {
  static final ThemeData light = _build(
    ColorScheme.fromSeed(seedColor: AppColors.strait).copyWith(
      primary: AppColors.strait,
      onPrimary: Colors.white,
      secondary: AppColors.sea,
      // Testo scuro sull'oro: il bianco avrebbe un contrasto insufficiente.
      tertiary: AppColors.citrus,
      onTertiary: AppColors.ink,
      error: AppColors.messinaRed,
      onError: Colors.white,
      surface: AppColors.background,
      surfaceContainerLow: Colors.white,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outlineVariant: AppColors.outline,
    ),
  );

  static final ThemeData dark = _build(
    ColorScheme.fromSeed(
      seedColor: AppColors.strait,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.nightPrimary,
      onPrimary: const Color(0xFF00263F),
      secondary: AppColors.sea,
      tertiary: AppColors.citrus,
      onTertiary: AppColors.ink,
      error: AppColors.nightRed,
      onError: AppColors.ink,
      surface: AppColors.nightBackground,
      surfaceContainerLow: AppColors.nightCard,
      onSurface: AppColors.nightInk,
      onSurfaceVariant: AppColors.nightMuted,
      outlineVariant: AppColors.nightOutline,
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    final card = scheme.surfaceContainerLow;
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    final isDark = scheme.brightness == Brightness.dark;
    final base =
        ThemeData(brightness: scheme.brightness, fontFamily: 'Manrope')
            .textTheme;
    TextStyle? title(TextStyle? style) =>
        style?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w700);

    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Manrope',
      textTheme: base.copyWith(
        displaySmall: title(base.displaySmall),
        headlineMedium: title(base.headlineMedium),
        headlineSmall: title(base.headlineSmall),
        titleLarge: title(base.titleLarge),
        titleMedium: title(base.titleMedium),
      ).apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      scaffoldBackgroundColor: scheme.surface,
      // Effetto tocco senza shader: permette di eseguire i test ovunque.
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: card,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0.5,
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1.5,
        shadowColor: Colors.black26,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        side: BorderSide(color: scheme.outlineVariant),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Blu pieno anche di notte, con testo bianco ben leggibile.
          backgroundColor: isDark ? const Color(0xFF1766B5) : scheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          shape: rounded,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: rounded,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.sea.withValues(alpha: 0.22),
        height: 68,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
