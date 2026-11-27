import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'controller.dart';
import 'design.dart';
import 'theme_preferences.dart';
import 'timer_widgets.dart';

class ThemeSettingsPage extends StatelessWidget {
  const ThemeSettingsPage({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final colors = context.colors;
      final controls = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading('明暗模式'),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<AppearanceMode>(
              segments: [
                for (final mode in AppearanceMode.values)
                  ButtonSegment(
                    value: mode,
                    label: Text(
                      mode.label,
                      key: Key('appearance-${mode.name}'),
                    ),
                  ),
              ],
              selected: {controller.appearance},
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              style: SegmentedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                backgroundColor: colors.surface,
                foregroundColor: colors.muted,
                selectedBackgroundColor: colors.soft,
                selectedForegroundColor: colors.primary,
                side: BorderSide(color: colors.line),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                  fontFamilyFallback: ['Noto Sans SC'],
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onSelectionChanged: (selection) =>
                  controller.updateTheme(appearance: selection.single),
            ),
          ),
          const SizedBox(height: 32),
          const SectionHeading('主题色彩'),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 400 ? 5 : 3;
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final accent in ThemeAccent.values)
                    SizedBox(
                      width: width,
                      child: _AccentSwatch(
                        accent: accent,
                        selected: controller.themeAccent == accent,
                        onTap: () => controller.updateTheme(accent: accent),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
      final preview = Column(
        children: [
          SectionHeading(
            '当前外观',
            trailing: Icon(
              colors.isDark ? LucideIcons.moon : LucideIcons.sun,
              size: 18,
              color: colors.muted,
            ),
          ),
          ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: TimerDial(
                key: const Key('theme-preview'),
                seconds: 1500,
                progress: .18,
                action: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.primary,
                  ),
                  child: Icon(
                    LucideIcons.play,
                    size: 24,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
      return Scaffold(
        appBar: AppBar(
          title: const Text('主题设置'),
          centerTitle: true,
          leading: IconButton(
            tooltip: '返回设置',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(LucideIcons.arrowLeft),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: constraints.maxWidth >= 800
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: controls),
                            const SizedBox(width: 64),
                            Expanded(child: preview),
                          ],
                        )
                      : Column(
                          children: [
                            controls,
                            const SizedBox(height: 36),
                            preview,
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final ThemeAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final swatch = accentColors[accent]!;
    final primary = colors.isDark ? swatch.dark : swatch.light;
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      label: accent.label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: accent.label,
        child: InkWell(
          key: Key('theme-accent-${accent.name}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: const BoxConstraints(minHeight: 100),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? colors.soft : colors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? colors.primary : colors.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                  ),
                  child: selected
                      ? Icon(
                          LucideIcons.check,
                          color: colors.isDark
                              ? const Color(0xFF17191B)
                              : Colors.white,
                          size: 18,
                        )
                      : null,
                ),
                const SizedBox(height: 10),
                ExcludeSemantics(
                  child: Text(
                    accent.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? colors.primary : colors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
