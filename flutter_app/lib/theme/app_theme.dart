import 'package:flutter/material.dart';

/// Modos visuais disponíveis para acessibilidade PCD.
enum AppThemeMode { light, dark, contrast }

/// Escalas de fonte configuráveis na interface.
enum AppFontScale { normal, lg, xl }

/// Preferências de acessibilidade persistidas no dispositivo.
class A11ySettings {
  const A11ySettings({
    this.theme = AppThemeMode.light,
    this.font = AppFontScale.normal,
    this.tts = false,
    this.pcdRoute = false,
    this.reducedMotion = false,
  });

  final AppThemeMode theme;
  final AppFontScale font;
  final bool tts;
  final bool pcdRoute;
  final bool reducedMotion;

  double get textScaleFactor => switch (font) {
        AppFontScale.normal => 1.0,
        AppFontScale.lg => 1.14,
        AppFontScale.xl => 1.28,
      };

  A11ySettings copyWith({
    AppThemeMode? theme,
    AppFontScale? font,
    bool? tts,
    bool? pcdRoute,
    bool? reducedMotion,
  }) =>
      A11ySettings(
        theme: theme ?? this.theme,
        font: font ?? this.font,
        tts: tts ?? this.tts,
        pcdRoute: pcdRoute ?? this.pcdRoute,
        reducedMotion: reducedMotion ?? this.reducedMotion,
      );

  Map<String, dynamic> toJson() => {
        'theme': theme.name,
        'font': font.name,
        'tts': tts,
        'pcdRoute': pcdRoute,
        'reducedMotion': reducedMotion,
      };

  factory A11ySettings.fromJson(Map<String, dynamic> json) {
    final theme = AppThemeMode.values.firstWhere(
      (e) => e.name == json['theme'],
      orElse: () => AppThemeMode.light,
    );
    final font = AppFontScale.values.firstWhere(
      (e) => e.name == json['font'],
      orElse: () => AppFontScale.normal,
    );
    return A11ySettings(
      theme: theme,
      font: font,
      tts: json['tts'] == true,
      pcdRoute: json['pcdRoute'] == true,
      reducedMotion: json['reducedMotion'] == true,
    );
  }
}

/// Paleta de cores idêntica às variáveis CSS do mobile web.
class SrPalette {
  const SrPalette({
    required this.primary,
    required this.primaryDark,
    required this.onPrimary,
    required this.cyan,
    required this.bg,
    required this.card,
    required this.cardAlt,
    required this.text,
    required this.muted,
    required this.border,
    required this.danger,
    required this.dangerBg,
    required this.warn,
    required this.warnBg,
    required this.safe,
    required this.safeBg,
    required this.brightness,
  });

  final Color primary;
  final Color primaryDark;
  final Color onPrimary;
  final Color cyan;
  final Color bg;
  final Color card;
  final Color cardAlt;
  final Color text;
  final Color muted;
  final Color border;
  final Color danger;
  final Color dangerBg;
  final Color warn;
  final Color warnBg;
  final Color safe;
  final Color safeBg;
  final Brightness brightness;

  static const light = SrPalette(
    primary: Color(0xFF0A5C6B),
    primaryDark: Color(0xFF074450),
    onPrimary: Color(0xFFFFFFFF),
    cyan: Color(0xFF00B4D8),
    bg: Color(0xFFF1F5F9),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFF8FAFC),
    text: Color(0xFF0F172A),
    muted: Color(0xFF475569),
    border: Color(0xFFE2E8F0),
    danger: Color(0xFFDC2626),
    dangerBg: Color(0xFFFEF2F2),
    warn: Color(0xFFD97706),
    warnBg: Color(0xFFFFFBEB),
    safe: Color(0xFF059669),
    safeBg: Color(0xFFECFDF5),
    brightness: Brightness.light,
  );

  static const dark = SrPalette(
    primary: Color(0xFF00B4D8),
    primaryDark: Color(0xFF0096C7),
    onPrimary: Color(0xFF030712),
    cyan: Color(0xFF4CD6FB),
    bg: Color(0xFF0B090A),
    card: Color(0xFF161A1D),
    cardAlt: Color(0xFF212529),
    text: Color(0xFFF8F9FA),
    muted: Color(0xFFADB5BD),
    border: Color(0xFF2B3035),
    danger: Color(0xFFFF6B6B),
    dangerBg: Color(0x29E63946),
    warn: Color(0xFFFBBF24),
    warnBg: Color(0x29F4A261),
    safe: Color(0xFF40EFB7),
    safeBg: Color(0x2440EFB7),
    brightness: Brightness.dark,
  );

  static const contrast = SrPalette(
    primary: Color(0xFFFFFF00),
    primaryDark: Color(0xFFFFD60A),
    onPrimary: Color(0xFF030712),
    cyan: Color(0xFF00F5D4),
    bg: Color(0xFF000000),
    card: Color(0xFF0A0A0A),
    cardAlt: Color(0xFF141414),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFF1F5F9),
    border: Color(0xFFFFFFFF),
    danger: Color(0xFFFF4D4D),
    dangerBg: Color(0xFF3B0000),
    warn: Color(0xFFFFD60A),
    warnBg: Color(0xFF332900),
    safe: Color(0xFF00FF88),
    safeBg: Color(0xFF00331B),
    brightness: Brightness.dark,
  );

  static SrPalette of(AppThemeMode mode) => switch (mode) {
        AppThemeMode.light => light,
        AppThemeMode.dark => dark,
        AppThemeMode.contrast => contrast,
      };
}

/// Constrói o ThemeData Material 3 alinhado ao estilo Plus Jakarta Sans.
ThemeData buildSafeRouteTheme(SrPalette p) {
  final scheme = ColorScheme.fromSeed(
    seedColor: p.cyan,
    brightness: p.brightness,
    surface: p.bg,
    primary: p.primary,
    onPrimary: p.onPrimary,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Plus Jakarta Sans',
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    cardColor: p.card,
    dividerColor: p.border,
    textTheme: ThemeData(brightness: p.brightness)
        .textTheme
        .apply(fontFamily: 'Plus Jakarta Sans', bodyColor: p.text, displayColor: p.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.cardAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.cyan, width: 2),
      ),
    ),
  );
}
