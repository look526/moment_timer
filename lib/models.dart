import 'dart:math' as math;

String clockTime(int seconds) {
  final safe = math.max(0, seconds);
  final h = safe ~/ 3600;
  final m = (safe % 3600) ~/ 60;
  final s = safe % 60;
  return h > 0
      ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
      : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String durationLabel(int seconds) {
  if (seconds < 60) return '$seconds 秒';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  return [if (h > 0) '$h 小时', if (m > 0) '$m 分钟', if (s > 0) '$s 秒'].join(' ');
}

String shortDuration(int seconds) {
  if (seconds < 60) return '$seconds 秒';
  if (seconds % 60 == 0) return '${seconds ~/ 60} 分钟';
  return '${seconds ~/ 60}分${seconds % 60}秒';
}

class TimerStep {
  const TimerStep({
    required this.name,
    required this.workSeconds,
    this.restSeconds = 0,
  });

  final String name;
  final int workSeconds;
  final int restSeconds;

  Map<String, dynamic> toJson() => {
    'name': name,
    'work': workSeconds,
    'rest': restSeconds,
  };

  factory TimerStep.fromJson(Map<String, dynamic> json) => TimerStep(
    name: json['name'] as String,
    workSeconds: json['work'] as int,
    restSeconds: json['rest'] as int,
  );
}

class TimerPlan {
  const TimerPlan({
    required this.id,
    required this.name,
    required this.steps,
    this.rounds = 1,
    this.color = 0,
  });

  final String id;
  final String name;
  final List<TimerStep> steps;
  final int rounds;
  final int color;

  List<TimerPhase> get phases {
    final result = <TimerPhase>[];
    for (var round = 1; round <= rounds; round++) {
      for (var i = 0; i < steps.length; i++) {
        final step = steps[i];
        result.add(
          TimerPhase(
            name: step.name,
            seconds: step.workSeconds,
            round: round,
            step: i,
          ),
        );
        // The final stage ends the session; it has no trailing rest.
        if (step.restSeconds > 0 &&
            !(round == rounds && i == steps.length - 1)) {
          result.add(
            TimerPhase(
              name: '休息',
              seconds: step.restSeconds,
              isRest: true,
              round: round,
              step: i,
            ),
          );
        }
      }
    }
    return result;
  }

  int get totalSeconds => phases.fold(0, (sum, p) => sum + p.seconds);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'steps': steps.map((s) => s.toJson()).toList(),
    'rounds': rounds,
    'color': color,
  };

  factory TimerPlan.fromJson(Map<String, dynamic> json) => TimerPlan(
    id: json['id'] as String,
    name: json['name'] as String,
    steps: (json['steps'] as List)
        .map((s) => TimerStep.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList(),
    rounds: json['rounds'] as int,
    color: json['color'] as int? ?? 0,
  );
}

const starterPlans = [
  TimerPlan(
    id: 'focus',
    name: '番茄专注',
    rounds: 4,
    steps: [TimerStep(name: '专注', workSeconds: 1500, restSeconds: 300)],
  ),
  TimerPlan(
    id: 'hiit',
    name: '轻量 HIIT',
    color: 1,
    rounds: 4,
    steps: [
      TimerStep(name: '开合跳', workSeconds: 40, restSeconds: 20),
      TimerStep(name: '深蹲', workSeconds: 40, restSeconds: 20),
      TimerStep(name: '平板支撑', workSeconds: 30, restSeconds: 30),
    ],
  ),
  TimerPlan(
    id: 'stretch',
    name: '睡前舒展',
    color: 2,
    steps: [
      TimerStep(name: '肩颈放松', workSeconds: 120, restSeconds: 15),
      TimerStep(name: '背部拉伸', workSeconds: 120, restSeconds: 15),
      TimerStep(name: '深呼吸', workSeconds: 60),
    ],
  ),
];

class TimerPhase {
  const TimerPhase({
    required this.name,
    required this.seconds,
    this.isRest = false,
    this.round = 1,
    this.step = 0,
  });

  final String name;
  final int seconds;
  final bool isRest;
  final int round;
  final int step;

  Map<String, dynamic> toJson() => {
    'name': name,
    'seconds': seconds,
    'rest': isRest,
    'round': round,
    'step': step,
  };

  factory TimerPhase.fromJson(Map<String, dynamic> json) => TimerPhase(
    name: json['name'] as String,
    seconds: json['seconds'] as int,
    isRest: json['rest'] as bool,
    round: json['round'] as int,
    step: json['step'] as int,
  );
}

enum SessionStatus { running, paused, completed }

/// Progress is derived from wall time, not from the number of ticker callbacks.
class TimerSession {
  TimerSession({
    required this.id,
    required this.name,
    required this.phases,
    required this.startedAt,
    this.plan,
    this.index = 0,
    this.status = SessionStatus.running,
    this.elapsedMs = 0,
    int? remainingMs,
    DateTime? lastTickAt,
  }) : remainingMs = remainingMs ?? phases.first.seconds * 1000,
       lastTickAt = lastTickAt ?? startedAt;

  final String id;
  final String name;
  final List<TimerPhase> phases;
  final DateTime startedAt;
  final TimerPlan? plan;
  int index;
  SessionStatus status;
  int remainingMs;
  int elapsedMs;
  DateTime lastTickAt;

  TimerPhase get current => phases[index];
  bool get running => status == SessionStatus.running;
  bool get completed => status == SessionStatus.completed;
  int get remainingSeconds => (remainingMs / 1000).ceil();
  int get totalSeconds => phases.fold(0, (sum, p) => sum + p.seconds);
  int get totalRemainingMs =>
      remainingMs +
      phases.skip(index + 1).fold(0, (sum, p) => sum + p.seconds * 1000);
  double get phaseProgress =>
      (1 - remainingMs / (current.seconds * 1000)).clamp(0, 1);

  bool advance(DateTime now) {
    if (!running) return false;
    if (now.isBefore(lastTickAt)) return false;
    var delta = now.difference(lastTickAt).inMilliseconds;
    lastTickAt = now;
    final oldIndex = index;
    while (delta >= remainingMs && !completed) {
      delta -= remainingMs;
      elapsedMs += remainingMs;
      if (index == phases.length - 1) {
        remainingMs = 0;
        status = SessionStatus.completed;
        return true;
      }
      index++;
      remainingMs = current.seconds * 1000;
    }
    if (!completed) {
      remainingMs -= delta;
      elapsedMs += delta;
    }
    return oldIndex != index;
  }

  void pause(DateTime now) {
    advance(now);
    if (!completed) status = SessionStatus.paused;
  }

  void resume(DateTime now) {
    if (status != SessionStatus.paused) return;
    lastTickAt = now;
    status = SessionStatus.running;
  }

  void skip(DateTime now) {
    advance(now);
    if (completed) return;
    if (index == phases.length - 1) {
      remainingMs = 0;
      status = SessionStatus.completed;
    } else {
      index++;
      remainingMs = current.seconds * 1000;
      lastTickAt = now;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phases': phases.map((p) => p.toJson()).toList(),
    'started': startedAt.toUtc().toIso8601String(),
    'plan': plan?.toJson(),
    'index': index,
    'status': status.name,
    'remainingMs': remainingMs,
    'elapsedMs': elapsedMs,
    'lastTick': lastTickAt.toUtc().toIso8601String(),
  };

  factory TimerSession.fromJson(Map<String, dynamic> json) => TimerSession(
    id: json['id'] as String,
    name: json['name'] as String,
    phases: (json['phases'] as List)
        .map((p) => TimerPhase.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList(),
    startedAt: DateTime.parse(json['started'] as String).toLocal(),
    plan: json['plan'] == null
        ? null
        : TimerPlan.fromJson(Map<String, dynamic>.from(json['plan'] as Map)),
    index: json['index'] as int,
    status: SessionStatus.values.byName(json['status'] as String),
    remainingMs: json['remainingMs'] as int,
    elapsedMs: json['elapsedMs'] as int,
    lastTickAt: DateTime.parse(json['lastTick'] as String).toLocal(),
  );
}

class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.name,
    required this.endedAt,
    required this.elapsedSeconds,
    required this.targetSeconds,
    required this.finished,
    this.plan,
  });

  final String id;
  final String name;
  final DateTime endedAt;
  final int elapsedSeconds;
  final int targetSeconds;
  final bool finished;
  final TimerPlan? plan;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'ended': endedAt.toUtc().toIso8601String(),
    'elapsed': elapsedSeconds,
    'target': targetSeconds,
    'finished': finished,
    'plan': plan?.toJson(),
  };

  factory SessionRecord.fromJson(Map<String, dynamic> json) => SessionRecord(
    id: json['id'] as String,
    name: json['name'] as String,
    endedAt: DateTime.parse(json['ended'] as String).toLocal(),
    elapsedSeconds: json['elapsed'] as int,
    targetSeconds: json['target'] as int,
    finished: json['finished'] as bool,
    plan: json['plan'] == null
        ? null
        : TimerPlan.fromJson(Map<String, dynamic>.from(json['plan'] as Map)),
  );
}
