import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moment_timer/app.dart';
import 'package:moment_timer/controller.dart';
import 'package:moment_timer/design.dart';
import 'package:moment_timer/theme_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + .05) / (math.min(first, second) + .05);
}

void main() {
  Future<AppController> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(
      await SharedPreferences.getInstance(),
      autoTick: false,
    );
    await controller.load();
    await tester.pumpWidget(MomentApp(controller: controller));
    await tester.pumpAndSettle();
    addTearDown(() {
      controller.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });
    return controller;
  }

  Future<void> openTheme(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('nav-2')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('主题设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('主题设置'));
    await tester.pumpAndSettle();
  }

  AppPalette palette(WidgetTester tester, Finder finder) =>
      tester.element(finder).colors;

  for (final accent in ThemeAccent.values) {
    for (final brightness in Brightness.values) {
      test(
        '${accent.name} ${brightness.name} has readable text and controls',
        () {
          final colors = AppPalette.create(accent, brightness);
          expect(contrast(colors.ink, colors.canvas), greaterThanOrEqualTo(7));
          expect(
            contrast(colors.muted, colors.canvas),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(colors.muted, colors.field),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(colors.primary, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(colors.primary, colors.soft),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(colors.onPrimary, colors.primary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(colors.onAction, colors.action),
            greaterThanOrEqualTo(7),
          );
        },
      );

      testWidgets('${accent.name} ${brightness.name} colors all routes', (
        tester,
      ) async {
        final controller = await mount(tester);
        await controller.updateTheme(
          appearance: brightness == Brightness.dark
              ? AppearanceMode.dark
              : AppearanceMode.light,
          accent: accent,
        );
        await tester.pumpAndSettle();
        final start = find.byKey(const Key('start-single'));
        final colors = palette(tester, start);
        expect(colors.scheme.brightness, brightness);
        expect(
          tester.widget<IconButton>(start).style!.backgroundColor!.resolve({}),
          colors.primary,
        );
        expect(start.hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip('设置时长'));
        await tester.pumpAndSettle();
        expect(
          palette(tester, find.byKey(const Key('confirm-duration'))).primary,
          colors.primary,
        );
        await tester.tap(find.byTooltip('关闭'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tab-分组训练')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('new-plan')));
        await tester.pumpAndSettle();
        final editor = find.byKey(const Key('plan-name'));
        expect(palette(tester, editor).primary, colors.primary);
        expect(
          Theme.of(tester.element(editor)).scaffoldBackgroundColor,
          colors.canvas,
        );
        await tester.tap(find.byTooltip('返回'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('nav-1')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('nav-2')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('结束铃声'));
        await tester.pumpAndSettle();
        expect(
          palette(tester, find.byKey(const Key('tone-chime'))).primary,
          colors.primary,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'system appearance responds live and manual overrides are respected',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      final controller = await mount(tester);
      final start = find.byKey(const Key('start-single'));
      expect(palette(tester, start).isDark, isFalse);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(palette(tester, start).isDark, isTrue);
      await controller.updateTheme(appearance: AppearanceMode.light);
      await tester.pumpAndSettle();
      expect(palette(tester, start).isDark, isFalse);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await controller.updateTheme(appearance: AppearanceMode.dark);
      await tester.pumpAndSettle();
      expect(palette(tester, start).isDark, isTrue);
      await controller.updateTheme(appearance: AppearanceMode.system);
      await tester.pumpAndSettle();
      expect(palette(tester, start).isDark, isFalse);
    },
  );

  testWidgets('open sheets follow system brightness without stale surfaces', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await mount(tester);
    await tester.tap(find.byTooltip('设置时长'));
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final durationColors = palette(
      tester,
      find.byKey(const Key('confirm-duration')),
    );
    expect(durationColors.isDark, isTrue);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).backgroundColor,
      durationColors.surface,
    );
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('结束铃声'));
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    final toneColors = palette(tester, find.byKey(const Key('tone-chime')));
    expect(toneColors.isDark, isFalse);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).backgroundColor,
      toneColors.surface,
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(1194, 834)]) {
    testWidgets('theme picker works at $size with larger text', (tester) async {
      final controller = await mount(tester, size: size, textScale: 1.5);
      await controller.startSingle(600);
      final active = controller.session;
      await openTheme(tester);
      await tester.tap(find.byKey(const Key('appearance-dark')));
      await tester.pumpAndSettle();
      expect(controller.appearance, AppearanceMode.dark);
      for (final accent in ThemeAccent.values) {
        final swatch = find.byKey(Key('theme-accent-${accent.name}'));
        await tester.ensureVisible(swatch);
        await tester.tap(swatch);
        await tester.pumpAndSettle();
        expect(controller.themeAccent, accent);
        expect(tester.takeException(), isNull);
      }
      expect(controller.session, same(active));
      expect(controller.session!.running, isTrue);
      await tester.tap(find.byTooltip('返回设置'));
      await tester.pumpAndSettle();
      expect(find.text('深色 · 琥珀金'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
