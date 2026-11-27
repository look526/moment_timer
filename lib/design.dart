import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'theme_palette.dart';
import 'theme_preferences.dart';

export 'theme_palette.dart';

const planIcons = [LucideIcons.sprout, LucideIcons.flame, LucideIcons.moon];

SystemUiOverlayStyle systemBars(AppPalette colors) => SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: colors.isDark ? Brightness.light : Brightness.dark,
  statusBarBrightness: colors.scheme.brightness,
  systemNavigationBarColor: colors.surface,
  systemNavigationBarIconBrightness: colors.isDark
      ? Brightness.light
      : Brightness.dark,
);

ThemeData appTheme({
  ThemeAccent accent = ThemeAccent.jade,
  Brightness brightness = Brightness.light,
}) {
  final colors = AppPalette.create(accent, brightness);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: colors.canvas,
    colorScheme: colors.scheme,
    extensions: [colors],
    fontFamily: 'Inter',
    fontFamilyFallback: const ['PingFang SC', 'Noto Sans SC', 'sans-serif'],
    textTheme: TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w600,
        color: colors.ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: colors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: colors.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colors.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: colors.ink),
      bodyMedium: TextStyle(fontSize: 14, color: colors.ink),
      bodySmall: TextStyle(fontSize: 12, color: colors.muted),
      labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    dividerTheme: DividerThemeData(color: colors.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(size: 22, color: colors.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.canvas,
      foregroundColor: colors.ink,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: systemBars(colors),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(color: colors.surface),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colors.action,
        borderRadius: BorderRadius.circular(4),
      ),
      textStyle: TextStyle(
        fontSize: 12,
        color: colors.onAction,
        fontFamily: 'Inter',
        fontFamilyFallback: const ['Noto Sans SC'],
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(48, 54),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Inter',
          fontFamilyFallback: ['PingFang SC', 'Noto Sans SC', 'sans-serif'],
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 52),
        side: BorderSide(color: colors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: colors.primary),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.field,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: TextStyle(color: colors.muted),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.onPrimary
            : colors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.primary
            : colors.line,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.action,
      contentTextStyle: TextStyle(
        color: colors.onAction,
        fontFamily: 'Inter',
        fontFamilyFallback: const ['Noto Sans SC'],
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {this.trailing, super.key});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?trailing,
      ],
    ),
  );
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {this.color, this.size = 44, super.key});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: (color ?? context.colors.primary).withValues(alpha: .12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Icon(icon, size: size * .47, color: color ?? context.colors.primary),
  );
}

class QuietEmpty extends StatelessWidget {
  const QuietEmpty({
    required this.title,
    required this.icon,
    this.action,
    super.key,
  });
  final String title;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        Icon(
          icon,
          size: 32,
          color: context.colors.muted.withValues(alpha: .65),
        ),
        const SizedBox(height: 14),
        Text(title, style: TextStyle(color: context.colors.muted)),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    ),
  );
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = '确认',
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: destructive
                  ? context.colors.red
                  : context.colors.primary,
            ),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;
