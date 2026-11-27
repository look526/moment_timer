import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moment_timer/controller.dart';
import 'package:moment_timer/models.dart';
import 'package:moment_timer/theme_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppController c;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    c = AppController(await SharedPreferences.getInstance(), autoTick: false);
    await c.load();
  });

  tearDown(() => c.dispose());

  test('start, pause, restore and complete record exactly once', () async {
    await c.startSingle(5);
    final start = c.session!.startedAt;
    c.tick(start.add(const Duration(seconds: 2)));
    expect(c.session!.remainingSeconds, 3);
    await c.save();
    final restored = AppController(c.preferences, autoTick: false);
    await restored.load();
    restored.tick(start.add(const Duration(seconds: 6)));
    restored.tick(start.add(const Duration(seconds: 7)));
    expect(restored.history.length, 1);
    expect(restored.history.single.elapsedSeconds, 5);
    expect(
      restored.history.single.endedAt,
      start.add(const Duration(seconds: 5)),
    );
    expect(restored.history.single.finished, isTrue);
    restored.dispose();
  });

  test('stopping saves cancelled sessions and recent durations', () async {
    await c.startSingle(60);
    c.tick(c.session!.startedAt.add(const Duration(seconds: 10)));
    await c.stop();
    expect(c.session, isNull);
    expect(c.history.single.finished, isFalse);
    expect(c.recentDurations, [60]);
    await c.startSingle(60);
    expect(c.recentDurations, [60]);
  });

  test('cannot overwrite an active session', () async {
    await c.startSingle(60);
    await expectLater(c.startSingle(120), throwsStateError);
    expect(c.session!.totalSeconds, 60);
  });

  test(
    'plans and settings survive reload, history clear preserves plans',
    () async {
      const plan = TimerPlan(
        id: 'custom',
        name: 'Custom',
        steps: [TimerStep(name: 'A', workSeconds: 10)],
      );
      await c.savePlan(plan);
      await c.updateSettings(sound: false, vibration: false, keepAwake: false);
      await c.startPlan(plan);
      c.tick(c.session!.startedAt.add(const Duration(seconds: 10)));
      await c.save();
      final restored = AppController(c.preferences, autoTick: false);
      await restored.load();
      expect(restored.plans.last.name, 'Custom');
      expect(restored.sound, isFalse);
      expect(restored.vibration, isFalse);
      expect(restored.keepAwake, isFalse);
      expect(restored.history.length, 1);
      await restored.clearHistory();
      expect(restored.plans.last.id, 'custom');
      expect(restored.history, isEmpty);
      restored.dispose();
    },
  );

  test(
    'creation order survives edits and custom order can be restored',
    () async {
      const newPlan = TimerPlan(
        id: 'new',
        name: 'New',
        steps: [TimerStep(name: 'A', workSeconds: 10)],
      );
      await c.savePlan(newPlan);
      await c.savePlan(const TimerPlan(id: 'hiit', name: 'Edited', steps: []));
      List<String> ids(AppController controller) =>
          controller.plans.map((plan) => plan.id).toList();

      expect(ids(c), ['focus', 'hiit', 'stretch', 'new']);
      expect(c.hasCustomPlanOrder, isFalse);

      await c.movePlan(2, 0);
      await c.savePlan(const TimerPlan(id: 'copy', name: 'Copy', steps: []));
      await c.deletePlan('focus');
      expect(ids(c), ['stretch', 'hiit', 'new', 'copy']);
      expect(c.hasCustomPlanOrder, isTrue);

      final restored = AppController(c.preferences, autoTick: false);
      addTearDown(restored.dispose);
      await restored.load();
      expect(ids(restored), ids(c));
      expect(restored.plans[1].name, 'Edited');
      expect(restored.hasCustomPlanOrder, isTrue);

      await restored.resetPlanOrder();
      expect(ids(restored), ['hiit', 'stretch', 'new', 'copy']);
      expect(restored.hasCustomPlanOrder, isFalse);
      await c.load();
      expect(ids(c), ids(restored));
      expect(c.hasCustomPlanOrder, isFalse);
    },
  );

  test(
    'corrupt storage is backed up and usable defaults are restored',
    () async {
      await c.preferences.setString('moment.v1', jsonEncode({'bad': 1}));
      final restored = AppController(c.preferences, autoTick: false);
      await restored.load();
      expect(restored.storageError, isNotNull);
      expect(restored.plans.length, starterPlans.length);
      expect(c.preferences.getString('moment.recovery'), isNotNull);
      restored.dispose();
    },
  );

  test(
    'countdown ticks fire once per second from 10 to 1, never at zero',
    () async {
      final ticks = <int>[];
      var finishes = 0;
      c.onCountdownTick = ticks.add;
      c.onPhaseChanged = () => finishes++;
      await c.startSingle(11);
      final start = c.session!.startedAt;
      for (var ms = 40; ms <= 11200; ms += 40) {
        c.tick(start.add(Duration(milliseconds: ms)));
      }
      expect(ticks, [10, 9, 8, 7, 6, 5, 4, 3, 2, 1]);
      expect(finishes, 1);
    },
  );

  test(
    'countdown handles short timers, pause, resume and phase boundaries',
    () async {
      final ticks = <int>[];
      c.onCountdownTick = ticks.add;
      await c.startPlan(
        const TimerPlan(
          id: 'short',
          name: '短间歇',
          steps: [
            TimerStep(name: 'A', workSeconds: 3),
            TimerStep(name: 'B', workSeconds: 3),
          ],
        ),
      );
      expect(ticks, [3]);
      await c.togglePause();
      c.tick(DateTime.now().add(const Duration(milliseconds: 500)));
      expect(ticks, [3]);
      await c.togglePause();
      expect(ticks, [3]);
      await c.skipPhase();
      expect(ticks, [3, 3]);
      final start = c.session!.lastTickAt;
      c.tick(start.add(const Duration(seconds: 1)));
      c.tick(start.add(const Duration(seconds: 2)));
      c.tick(start.add(const Duration(seconds: 3)));
      expect(ticks, [3, 3, 2, 1]);
    },
  );

  test(
    'background catch-up does not replay skipped countdown sounds',
    () async {
      final ticks = <int>[];
      c.onCountdownTick = ticks.add;
      await c.startSingle(20);
      final start = c.session!.startedAt;
      c.tick(start.add(const Duration(seconds: 15)));
      expect(ticks, isEmpty);
      c.tick(start.add(const Duration(seconds: 16)));
      expect(ticks, [4]);
    },
  );

  test(
    'new alert preferences and system ringtone persist independently',
    () async {
      await c.updateSettings(
        vibration: false,
        finishVibration: true,
        countdownSound: false,
        toneId: 'system',
        systemToneUri: 'content://media/internal/audio/media/5',
        systemToneName: '晨光',
      );
      final restored = AppController(c.preferences, autoTick: false);
      await restored.load();
      expect(restored.vibration, isFalse);
      expect(restored.finishVibration, isTrue);
      expect(restored.countdownSound, isFalse);
      expect(restored.toneId, 'system');
      expect(restored.toneName, '晨光');
      expect(restored.systemToneUri, 'content://media/internal/audio/media/5');
      restored.dispose();
    },
  );

  test('1.0 data migrates without losing records or preferences', () async {
    await c.updateSettings(vibration: false);
    final data = jsonDecode(
      c.preferences.getString('moment.v1')!,
    ) as Map<String, dynamic>;
    for (final key in [
      'finishVibration',
      'countdownSound',
      'tone',
      'systemToneUri',
      'systemToneName',
      'planOrder',
    ]) {
      data.remove(key);
    }
    await c.preferences.setString('moment.v1', jsonEncode(data));
    final restored = AppController(c.preferences, autoTick: false);
    await restored.load();
    expect(restored.storageError, isNull);
    expect(restored.finishVibration, isFalse);
    expect(restored.countdownSound, isTrue);
    expect(restored.toneId, 'chime');
    expect(restored.plans.map((p) => p.id), ['focus', 'hiit', 'stretch']);
    expect(restored.hasCustomPlanOrder, isFalse);
    restored.dispose();
  });

  test(
    'theme preferences persist without touching the running timer',
    () async {
      await c.startSingle(300);
      final active = c.session;
      var serviceCalls = 0;
      c.onSessionChanged = () async => serviceCalls++;
      await c.updateTheme(
        appearance: AppearanceMode.dark,
        accent: ThemeAccent.rose,
      );
      expect(c.session, same(active));
      expect(c.session!.running, isTrue);
      expect(serviceCalls, 0);
      final restored = AppController(c.preferences, autoTick: false);
      await restored.load();
      expect(restored.appearance, AppearanceMode.dark);
      expect(restored.themeAccent, ThemeAccent.rose);
      expect(restored.session!.id, active!.id);
      expect(restored.storageError, isNull);
      restored.dispose();
    },
  );

  test(
    'missing or unknown theme preferences fall back without losing data',
    () async {
      await c.startSingle(5);
      c.tick(c.session!.startedAt.add(const Duration(seconds: 5)));
      await c.save();
      final data = jsonDecode(
        c.preferences.getString('moment.v1')!,
      ) as Map<String, dynamic>;
      for (final unknown in [false, true]) {
        if (unknown) {
          data['appearance'] = 'future-mode';
          data['themeAccent'] = 'future-accent';
        } else {
          data.remove('appearance');
          data.remove('themeAccent');
        }
        await c.preferences.setString('moment.v1', jsonEncode(data));
        final restored = AppController(c.preferences, autoTick: false);
        await restored.load();
        expect(restored.appearance, AppearanceMode.system);
        expect(restored.themeAccent, ThemeAccent.jade);
        expect(restored.history.length, 1);
        expect(restored.storageError, isNull);
        restored.dispose();
      }
    },
  );
}
