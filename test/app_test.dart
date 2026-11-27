import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moment_timer/app.dart';
import 'package:moment_timer/controller.dart';
import 'package:moment_timer/duration_picker.dart';
import 'package:moment_timer/models.dart';
import 'package:moment_timer/platform_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppController> setup(
    WidgetTester tester,
    Size size, {
    PlatformServices? services,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    SharedPreferences.setMockInitialValues({});
    final c = AppController(
      await SharedPreferences.getInstance(),
      autoTick: false,
    );
    await c.load();
    await tester.pumpWidget(MomentApp(controller: c, services: services));
    await tester.pumpAndSettle();
    addTearDown(() {
      c.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    return c;
  }

  testWidgets('single timer start, pause, resume, completion and restart', (
    tester,
  ) async {
    final c = await setup(tester, const Size(390, 844));
    await tester.tap(find.byKey(const Key('preset-1')));
    await tester.pumpAndSettle();
    expect(find.text('01:00'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('start-single')));
    await tester.tap(find.byKey(const Key('start-single')));
    await tester.pumpAndSettle();
    expect(c.session!.running, isTrue);
    expect(find.byKey(const Key('next-stage')), findsNothing);
    await tester.tap(find.byKey(const Key('pause-timer')));
    await tester.pumpAndSettle();
    expect(c.session!.status, SessionStatus.paused);
    expect(find.text('已暂停'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pause-timer')));
    await tester.pumpAndSettle();
    expect(c.session!.running, isTrue);
    c.tick(c.session!.lastTickAt.add(const Duration(seconds: 61)));
    await tester.pumpAndSettle();
    expect(find.text('完成这一刻'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restart-timer')));
    await tester.pumpAndSettle();
    expect(c.session!.running, isTrue);
    expect(c.history.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('create, persist and start a group', (tester) async {
    final c = await setup(tester, const Size(390, 760));
    await tester.tap(find.byKey(const Key('tab-分组训练')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-plan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('plan-name')), '晨间训练');
    await tester.tap(find.byKey(const Key('add-stage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-plan')));
    await tester.pumpAndSettle();
    expect(c.plans.last.name, '晨间训练');
    expect(c.plans.last.steps.length, 2);
    await tester.scrollUntilVisible(
      find.byKey(Key('start-plan-${c.plans.last.id}')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(
      find.byKey(Key('start-plan-${c.plans.last.id}')),
    );
    await tester.pumpAndSettle();
    double pageOffset() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    expect(pageOffset(), greaterThan(0));
    await tester.tap(find.byKey(Key('start-plan-${c.plans.last.id}')));
    await tester.pumpAndSettle();
    expect(c.session!.plan!.name, '晨间训练');
    expect(pageOffset(), 0);
    expect(find.byKey(const Key('next-stage')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('group preview follows rest, pause, skip and the final stage', (
    tester,
  ) async {
    final c = await setup(tester, const Size(390, 760));
    const plan = TimerPlan(
      id: 'intervals',
      name: '间歇训练',
      rounds: 2,
      steps: [
        TimerStep(name: '开合跳', workSeconds: 40, restSeconds: 20),
        TimerStep(name: '深蹲', workSeconds: 40),
      ],
    );
    final preview = find.byKey(const Key('next-stage'));
    final pause = find.byKey(const Key('pause-timer'));
    final skip = find.byKey(const Key('skip-phase'));
    Finder previewText(String text) =>
        find.descendant(of: preview, matching: find.text(text));

    await c.startPlan(plan);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timer-value')).hitTestable(), findsOneWidget);
    expect(preview.hitTestable(), findsOneWidget);
    expect(pause.hitTestable(), findsOneWidget);
    expect(find.text('计时进程'), findsOneWidget);
    expect(previewText('休息 · 第 1 轮'), findsOneWidget);
    expect(previewText('20 秒'), findsOneWidget);

    c.tick(c.session!.lastTickAt.add(const Duration(seconds: 40)));
    await tester.pumpAndSettle();
    expect(previewText('深蹲 · 第 1 轮'), findsOneWidget);
    expect(previewText('40 秒'), findsOneWidget);
    await tester.tap(pause);
    await tester.pumpAndSettle();
    expect(c.session!.running, isFalse);
    expect(previewText('深蹲 · 第 1 轮'), findsOneWidget);
    await tester.tap(pause);
    await tester.pumpAndSettle();
    expect(c.session!.running, isTrue);
    await tester.tap(skip);
    await tester.pumpAndSettle();
    expect(previewText('开合跳 · 第 2 轮'), findsOneWidget);

    c.tick(c.session!.lastTickAt.add(const Duration(seconds: 100)));
    await tester.pumpAndSettle();
    expect(previewText('本组结束'), findsOneWidget);
    expect(previewText('40 秒'), findsNothing);
    c.tick(c.session!.lastTickAt.add(const Duration(seconds: 40)));
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press a group row to drag and reset order', (tester) async {
    final c = await setup(tester, const Size(320, 568));
    await tester.tap(find.byKey(const Key('tab-分组训练')));
    await tester.pumpAndSettle();
    final sort = find.byKey(const Key('sort-plans'));
    await tester.tap(sort);
    await tester.pumpAndSettle();

    final middle = find.byKey(const Key('move-plan-hiit'));
    final last = find.byKey(const Key('move-plan-stretch'));
    final hint = find.text('长按拖动排序');
    expect(hint, findsOneWidget);
    expect(
      tester.getTopLeft(hint).dy,
      greaterThan(tester.getRect(last).bottom),
    );
    expect(find.byTooltip('上移 睡前舒展'), findsNothing);
    expect(find.byTooltip('下移 轻量 HIIT'), findsNothing);
    final rowDistance =
        tester.getTopLeft(last).dy - tester.getTopLeft(middle).dy;
    final drag = await tester.startGesture(tester.getCenter(find.text('睡前舒展')));
    await tester.pump(const Duration(milliseconds: 650));
    await drag.moveBy(Offset(0, 10 - rowDistance));
    await tester.pump(const Duration(milliseconds: 300));
    await drag.up();
    await tester.pumpAndSettle();

    expect(c.plans.map((p) => p.id), ['focus', 'stretch', 'hiit']);
    expect(tester.getTopLeft(last).dy, lessThan(tester.getTopLeft(middle).dy));
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('睡前舒展')).dy,
      lessThan(tester.getTopLeft(find.text('轻量 HIIT')).dy),
    );

    await tester.tap(sort);
    await tester.pumpAndSettle();
    await tester.tap(find.text('按创建时间'));
    await tester.pumpAndSettle();
    expect(c.plans.map((p) => p.id), ['focus', 'hiit', 'stretch']);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(390, 720),
    const Size(768, 1024),
    const Size(1024, 768),
    const Size(1366, 1024),
  ]) {
    testWidgets('all screens fit ${size.width}x${size.height}', (tester) async {
      final c = await setup(tester, size);
      expect(tester.takeException(), isNull);
      final button = find.byKey(const Key('start-single'));
      expect(button.hitTestable(), findsOneWidget);
      expect(tester.getRect(button).bottom, lessThan(size.height - 72));
      await tester.tap(find.byKey(const Key('tab-分组训练')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('nav-1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('nav-2')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('nav-0')));
      await c.startPlan(starterPlans[1]);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('next-stage')).hitTestable(),
        size.width < 800 ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const Key('pause-timer')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large text remains usable on a small phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetPadding);
    final c = await setup(tester, const Size(320, 568));
    expect(tester.takeException(), isNull);
    const longName = '抬起双臂向前伸展并保持平稳呼吸';
    await c.startPlan(
      const TimerPlan(
        id: 'long-stage-name',
        name: '小屏幕测试分组',
        steps: [
          TimerStep(name: '准备', workSeconds: 5),
          TimerStep(name: longName, workSeconds: 40),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.byKey(const Key('next-stage'));
    final pause = find.byKey(const Key('pause-timer'));
    expect(find.byKey(const Key('timer-value')).hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.text(longName)),
      findsOneWidget,
    );
    expect(preview.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(preview).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(ListView)).bottom),
    );
    expect(pause.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('nav-2')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('history switches from elapsed seconds to minutes at 60', (
    tester,
  ) async {
    final c = await setup(tester, const Size(390, 844));
    await tester.tap(find.byKey(const Key('nav-1')));
    await tester.pumpAndSettle();
    expect(find.text('0  秒', findRichText: true), findsOneWidget);

    for (final (seconds, total, count) in [
      (15, '15  秒', 1),
      (44, '59  秒', 2),
      (1, '1  分钟', 3),
    ]) {
      await c.startSingle(seconds);
      c.tick(c.session!.lastTickAt.add(Duration(seconds: seconds)));
      await tester.pumpAndSettle();
      expect(find.text(total, findRichText: true), findsOneWidget);
      expect(find.text('$count  次', findRichText: true), findsOneWidget);
    }
    await tester.tap(find.byTooltip('再次开始').first);
    await tester.pumpAndSettle();
    expect(c.session!.totalSeconds, 1);
    expect(c.session!.running, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zero-duration confirmation is disabled', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DurationPickerSheet(seconds: 0, title: '时长', allowZero: false),
        ),
      ),
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('confirm-duration')))
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('new alert preferences and tone selection work', (tester) async {
    final c = await setup(
      tester,
      const Size(320, 568),
      services: UnavailableServices(),
    );
    await tester.tap(find.byKey(const Key('nav-2')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('试听嘀嗒声'), findsNothing);
    await tester.tap(find.byKey(const Key('setting-countdown')));
    await tester.pumpAndSettle();
    expect(c.countdownSound, isFalse);
    await tester.tap(find.byKey(const Key('setting-finish-vibration')));
    await tester.pumpAndSettle();
    expect(c.finishVibration, isFalse);
    await tester.tap(find.text('结束铃声'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tone-digital')));
    await tester.pumpAndSettle();
    expect(c.toneId, 'digital');
    await tester.tap(find.byTooltip('关闭铃声选择'));
    await tester.pumpAndSettle();
    expect(find.text('电子提示'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reminder failures never repeat as start snackbars', (
    tester,
  ) async {
    final services = UnavailableServices();
    final c = await setup(tester, const Size(390, 844), services: services);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('start-single')));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      await c.stop();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('nav-2')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(services.warning),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(services.warning), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}

class UnavailableServices extends PlatformServices {
  @override
  String get warning => '系统提醒暂不可用，点击重试；应用内提醒正常。';

  @override
  String get notificationStatus => warning;

  @override
  Future<void> synchronize(AppController controller) async {}

  @override
  Future<void> stopAlerts() async {}
}
