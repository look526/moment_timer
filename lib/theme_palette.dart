import 'package:flutter/material.dart';

import 'theme_preferences.dart';

@immutable
class AccentColors {
  const AccentColors(this.light, this.dark, this.companion);

  final Color light;
  final Color dark;
  final Color companion;
}

const accentColors = {
  ThemeAccent.jade: AccentColors(
    Color(0xFF147A65),
    Color(0xFF80D7B9),
    Color(0xFF2495A3),
  ),
  ThemeAccent.sky: AccentColors(
    Color(0xFF2467AC),
    Color(0xFF8AC5FF),
    Color(0xFF27A9B0),
  ),
  ThemeAccent.rose: AccentColors(
    Color(0xFFAD4664),
    Color(0xFFFFADC2),
    Color(0xFFD58D5E),
  ),
  ThemeAccent.iris: AccentColors(
    Color(0xFF7050AA),
    Color(0xFFCAB1FF),
    Color(0xFF799BD1),
  ),
  ThemeAccent.gold: AccentColors(
    Color(0xFF916316),
    Color(0xFFF1CB79),
    Color(0xFFAC9651),
  ),
};

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({required this.scheme, required this.companion});

  factory AppPalette.create(ThemeAccent accent, Brightness brightness) {
    final colors = accentColors[accent]!;
    final dark = brightness == Brightness.dark;
    final primary = dark ? colors.dark : colors.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.light,
      brightness: brightness,
      primary: primary,
      onPrimary: dark ? const Color(0xFF17191B) : Colors.white,
      primaryContainer: Color.alphaBlend(
        primary.withValues(alpha: dark ? .16 : .10),
        dark ? const Color(0xFF1D2023) : Colors.white,
      ),
      onPrimaryContainer: primary,
      surface: dark ? const Color(0xFF151719) : const Color(0xFFF7F9F8),
      surfaceContainerLowest: dark ? const Color(0xFF1D2023) : Colors.white,
      surfaceContainerLow: dark
          ? const Color(0xFF24272B)
          : const Color(0xFFEFF2F1),
      onSurface: dark ? const Color(0xFFF0F2F2) : const Color(0xFF202B2B),
      onSurfaceVariant: dark
          ? const Color(0xFFACB4B5)
          : const Color(0xFF626E6C),
      outline: dark ? const Color(0xFF727C7D) : const Color(0xFF788482),
      outlineVariant: dark ? const Color(0xFF373D40) : const Color(0xFFE0E7E3),
      error: dark ? const Color(0xFFFFB4A9) : const Color(0xFFAC413B),
    );
    return AppPalette(scheme: scheme, companion: colors.companion);
  }

  final ColorScheme scheme;
  final Color companion;
  bool get isDark => scheme.brightness == Brightness.dark;
  Color get ink => scheme.onSurface;
  Color get muted => scheme.onSurfaceVariant;
  Color get primary => scheme.primary;
  Color get onPrimary => scheme.onPrimary;
  Color get soft => scheme.primaryContainer;
  Color get canvas => scheme.surface;
  Color get surface => scheme.surfaceContainerLowest;
  Color get field => scheme.surfaceContainerLow;
  Color get line => scheme.outlineVariant;
  Color get amber => isDark ? const Color(0xFFE4BB74) : const Color(0xFF96651F);
  Color get red => scheme.error;
  Color get action =>
      isDark ? const Color(0xFFDDE3E1) : const Color(0xFF202B2B);
  Color get onAction => isDark ? const Color(0xFF202B2B) : Colors.white;
  List<Color> get planColors => [
    primary,
    amber,
    isDark ? const Color(0xFFA7B9E3) : const Color(0xFF526A9D),
  ];
  List<Color> get dialGradient => [
    Color.lerp(primary, isDark ? Colors.white : const Color(0xFFBDE9DA), .42)!,
    primary,
    Color.lerp(companion, isDark ? Colors.white : companion, .25)!,
    Color.lerp(primary, Colors.white, .48)!,
  ];

  @override
  AppPalette copyWith({ColorScheme? scheme, Color? companion}) => AppPalette(
    scheme: scheme ?? this.scheme,
    companion: companion ?? this.companion,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      scheme: ColorScheme.lerp(scheme, other.scheme, t),
      companion: Color.lerp(companion, other.companion, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ??
      AppPalette.create(ThemeAccent.jade, Theme.of(this).brightness);
}
