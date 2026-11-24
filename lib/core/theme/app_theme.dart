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

  static const seaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [strait, Color(0xFF0077B6), sea],
  );
}

/// Tema Hub-ME (Material 3, sfondo chiaro e card bianche).
abstract final class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.strait).copyWith(
      primary: AppColors.strait,
      onPrimary: Colors.white,
      secondary: AppColors.sea,
      // Testo scuro sull'oro: il bianco avrebbe un contrasto insufficiente.
      tertiary: AppColors.citrus,
      onTertiary: AppColors.ink,
      error: AppColors.messinaRed,
      onError: Colors.white,
      surface: AppColors.background,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outlineVariant: AppColors.outline,
    );
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      // Effetto tocco senza shader: permette di eseguire i test ovunque.
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0.5,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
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
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color(0x330096C7),
        height: 68,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
