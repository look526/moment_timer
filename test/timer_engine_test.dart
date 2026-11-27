import 'package:flutter_test/flutter_test.dart';
import 'package:moment_timer/models.dart';

void main() {
  final epoch = DateTime(2026, 11, 11, 10);
  TimerSession single(int seconds) => TimerSession(
    id: 'test',
    name: 'test',
    phases: [TimerPhase(name: 'focus', seconds: seconds)],
    startedAt: epoch,
  );

  test('clock formatting supports seconds and 23:59:59', () {
    expect(clockTime(1), '00:01');
    expect(clockTime(1500), '25:00');
    expect(clockTime(86399), '23:59:59');
    expect(clockTime(-1), '00:00');
  });

  test('wall-clock elapsed time does not depend on ticker count', () {
    final s = single(60);
    s.advance(epoch.add(const Duration(milliseconds: 12550)));
    expect(s.remainingSeconds, 48);
    expect(s.elapsedMs, 12550);
    s.advance(epoch.add(const Duration(seconds: 60)));
    expect(s.completed, isTrue);
    expect(s.elapsedMs, 60000);
    expect(s.remainingSeconds, 0);
  });

  test('pause and resume exclude paused time', () {
    final s = single(60);
    s.pause(epoch.add(const Duration(seconds: 10)));
    s.advance(epoch.add(const Duration(hours: 1)));
    expect(s.remainingSeconds, 50);
    s.resume(epoch.add(const Duration(hours: 1)));
    s.advance(epoch.add(const Duration(hours: 1, seconds: 5)));
    expect(s.remainingSeconds, 45);
    expect(s.elapsedMs, 15000);
  });

  test('group expands rounds and omits only the final rest', () {
    const plan = TimerPlan(
      id: 'plan',
      name: 'Workout',
      rounds: 2,
      steps: [
        TimerStep(name: 'A', workSeconds: 10, restSeconds: 5),
        TimerStep(name: 'B', workSeconds: 20, restSeconds: 5),
      ],
    );
    expect(plan.phases.length, 7);
    expect(plan.totalSeconds, 75);
    expect(plan.phases.last.name, 'B');
    expect(plan.phases.last.round, 2);
    expect(plan.phases.last.isRest, isFalse);
  });

  test('restoration catches up across multiple phase boundaries', () {
    final s = TimerSession(
      id: 'group',
      name: 'group',
      startedAt: epoch,
      phases: [
        const TimerPhase(name: 'A', seconds: 10),
        const TimerPhase(name: 'rest', seconds: 5, isRest: true),
        const TimerPhase(name: 'B', seconds: 20),
      ],
    );
    s.advance(epoch.add(const Duration(seconds: 8)));
    final restored = TimerSession.fromJson(s.toJson());
    restored.advance(epoch.add(const Duration(seconds: 23)));
    expect(restored.index, 2);
    expect(restored.remainingSeconds, 12);
    restored.advance(epoch.add(const Duration(days: 1)));
    expect(restored.completed, isTrue);
    expect(restored.elapsedMs, 35000);
  });

  test('skipping keeps real elapsed time and preserves paused state', () {
    final s = TimerSession(
      id: 'group',
      name: 'group',
      startedAt: epoch,
      phases: [
        const TimerPhase(name: 'A', seconds: 10),
        const TimerPhase(name: 'B', seconds: 20),
      ],
    );
    s.pause(epoch.add(const Duration(seconds: 3)));
    s.skip(epoch.add(const Duration(seconds: 50)));
    expect(s.index, 1);
    expect(s.status, SessionStatus.paused);
    expect(s.elapsedMs, 3000);
    expect(s.remainingSeconds, 20);
  });

  test('completion is idempotent', () {
    final s = single(1);
    s.advance(epoch.add(const Duration(seconds: 1)));
    s.advance(epoch.add(const Duration(days: 1)));
    s.skip(epoch.add(const Duration(days: 2)));
    expect(s.elapsedMs, 1000);
    expect(s.completed, isTrue);
  });
}
