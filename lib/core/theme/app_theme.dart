import 'package:material_ui/material_ui.dart';

/// Palette dello Stretto e della Sicilia: blu mare profondo, ciano delle
/// acque basse, ambra del sole e terracotta delle ceramiche.
abstract final class AppColors {
  static const strait = Color(0xFF1D5FD1); // blu dello Stretto
  static const sea = Color(0xFF4C9BFF); // azzurro mare
  static const deepSea = Color(0xFF0B3D91); // blu mare profondo
  static const cyan = Color(0xFF22B5D8); // acqua bassa sulla sabbia
  static const amber = Color(0xFFF4A62A); // sole e agrumi

  /// Accento caldo terracotta (il nome resta per compatibilità con il resto
  /// del codice). Il testo bianco sopra ha contrasto 4,9:1.
  static const citrus = Color(0xFFC2491F);

  /// Ambra chiara, leggibile su foto scure e fondi notturni (11:1).
  static const violetLight = Color(0xFFFFC56B);
  static const messinaRed = Color(0xFFE5484D); // rosso Messina
  static const heart = Color(0xFFFF5A5F);

  // Tema chiaro.
  static const background = Color(0xFFF3F6FA);
  static const ink = Color(0xFF121826);
  static const muted = Color(0xFF5E6779);
  static const outline = Color(0xFFE2E6EF);

  // Tema scuro.
  static const nightBackground = Color(0xFF060A12);
  static const nightCard = Color(0xFF0F1520);
  static const nightCardHigh = Color(0xFF16202E);
  static const nightOutline = Color(0xFF223047);
  static const nightInk = Color(0xFFF1F3F9);
  static const nightMuted = Color(0xFF9AA6BA);
  static const nightPrimary = Color(0xFF7DB4FF);
  static const nightRed = Color(0xFFFF8A80);

  /// Dal blu profondo al ciano: il mare dello Stretto.
  static const seaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepSea, strait, cyan],
  );

  /// Tramonto sullo Stretto: per i richiami caldi (premi, Messinesi).
  static const sunsetGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [citrus, Color(0xFFE07A2F), amber],
  );

  /// Riempimento delle card: una luce appena accennata dall'alto.
  static const nightCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [nightCardHigh, nightCard],
  );

  /// Velo scuro sulle foto, per leggere il testo bianco sopra.
  static const photoScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.35, 1],
    colors: [Colors.transparent, Color(0xE6000000)],
  );
}

/// Stile grafico del tema: in modalità ipovedenti le decorazioni (gradienti,
/// onde, ombre) si spengono e restano colori pieni ad alto contrasto.
@immutable
class HubStyle extends ThemeExtension<HubStyle> {
  const HubStyle({required this.decorative});

  final bool decorative;

  @override
  HubStyle copyWith({bool? decorative}) =>
      HubStyle(decorative: decorative ?? this.decorative);

  @override
  HubStyle lerp(HubStyle? other, double t) => t < 0.5 ? this : other ?? this;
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
  Color get outline => _scheme.outlineVariant;
  bool get isDark => _scheme.brightness == Brightness.dark;

  /// Falso in modalità ipovedenti: niente gradienti, onde e ombre.
  bool get decorative =>
      Theme.of(this).extension<HubStyle>()?.decorative ?? true;

  /// Accento caldo leggibile come testo o icona (ambra in alto contrasto).
  Color get warm => decorative
      ? (isDark ? AppColors.violetLight : AppColors.citrus)
      : _scheme.primary;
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
      onTertiary: Colors.white,
      error: AppColors.messinaRed,
      onError: Colors.white,
      surface: AppColors.background,
      surfaceContainerLow: Colors.white,
      surfaceContainerHigh: const Color(0xFFE9EDF5),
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
      onPrimary: const Color(0xFF00214A),
      secondary: AppColors.sea,
      tertiary: AppColors.citrus,
      onTertiary: Colors.white,
      error: AppColors.nightRed,
      onError: AppColors.ink,
      surface: AppColors.nightBackground,
      surfaceContainerLow: AppColors.nightCard,
      surfaceContainerHigh: AppColors.nightCardHigh,
      onSurface: AppColors.nightInk,
      onSurfaceVariant: AppColors.nightMuted,
      outlineVariant: AppColors.nightOutline,
    ),
  );

  /// Modalità ipovedenti: nero, bianco e giallo, con contrasto molto alto
  /// (oltre 15:1) e bordi spessi.
  static final ThemeData highContrast = _build(
    const ColorScheme.dark(
      primary: Color(0xFFFFE066),
      onPrimary: Colors.black,
      secondary: Color(0xFFFFE066),
      tertiary: Color(0xFFFFE066),
      onTertiary: Colors.black,
      error: Color(0xFFFF8A80),
      surface: Colors.black,
      surfaceContainerLow: Color(0xFF0D0D0D),
      surfaceContainerHigh: Color(0xFF1A1A1A),
      onSurface: Colors.white,
      onSurfaceVariant: Color(0xFFE6E6E6),
      outlineVariant: Colors.white,
    ),
    decorative: false,
  );

  static ThemeData _build(ColorScheme scheme, {bool decorative = true}) {
    final isDark = scheme.brightness == Brightness.dark;
    final card = scheme.surfaceContainerLow;
    final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    final base = ThemeData(
      brightness: scheme.brightness,
      fontFamily: 'Manrope',
    ).textTheme;
    TextStyle? title(TextStyle? style) =>
        style?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w700);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    return ThemeData(
      colorScheme: scheme,
      extensions: [HubStyle(decorative: decorative)],
      fontFamily: 'Manrope',
      textTheme: base
          .copyWith(
            displaySmall: title(base.displaySmall),
            headlineMedium: title(base.headlineMedium),
            headlineSmall: title(base.headlineSmall),
            titleLarge: title(base.titleLarge),
            titleMedium: title(base.titleMedium),
          )
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
      scaffoldBackgroundColor: scheme.surface,
      // Effetto tocco senza shader: permette di eseguire i test ovunque.
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Sora',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 0.6,
        shadowColor: Colors.black12,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: scheme.primary.withValues(alpha: 0.18),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: TextStyle(color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(color: scheme.primary),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: card,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Blu pieno anche di notte, con testo bianco ben leggibile.
          backgroundColor: isDark ? const Color(0xFF2468E0) : scheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 54),
          shape: pill,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: pill,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary.withValues(alpha: 0.2),
          selectedForegroundColor: scheme.primary,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (decorative ? AppColors.citrus : scheme.primary)
              : null,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : null,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Icona in un cerchio colorato, come nei riquadri del template.
class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.color, this.size = 46});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint.withValues(alpha: 0.16),
        border: Border.all(color: tint.withValues(alpha: 0.35)),
      ),
      child: Icon(icon, color: tint, size: size * 0.48),
    );
  }
}
