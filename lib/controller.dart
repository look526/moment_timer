import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alert_tone.dart';
import 'models.dart';
import 'theme_preferences.dart';

class AppController extends ChangeNotifier {
  AppController(this.preferences, {this.autoTick = true});

  final SharedPreferences preferences;
  final bool autoTick;
  Timer? _ticker;
  Future<void> _pendingWrite = Future.value();
  Future<void> Function()? onSessionChanged;
  VoidCallback? onPhaseChanged;
  ValueChanged<int>? onCountdownTick;
  String? _lastCountdownKey;

  // Plans are stored in creation order; only the display order is customized.
  List<TimerPlan> _plans = List.of(starterPlans);
  List<String>? _planOrder;
  List<SessionRecord> history = [];
  List<int> recentDurations = [];
  TimerSession? session;
  int selectedSeconds = 1500;
  bool sound = true;
  bool vibration = true;
  bool finishVibration = true;
  bool countdownSound = true;
  String toneId = 'chime';
  String? systemToneUri;
  String? systemToneName;
  bool keepAwake = true;
  AppearanceMode appearance = AppearanceMode.system;
  ThemeAccent themeAccent = ThemeAccent.jade;
  String? storageError;

  String get toneName => toneId == 'system'
      ? systemToneName ?? '系统默认铃声'
      : builtInTone(toneId).name;

  bool get hasCustomPlanOrder => _planOrder != null;

  List<TimerPlan> get plans {
    final order = _planOrder;
    if (order == null) return List.unmodifiable(_plans);
    final byId = {for (final plan in _plans) plan.id: plan};
    return [...order.map(byId.remove).whereType<TimerPlan>(), ...byId.values];
  }

  Future<void> load() async {
    final raw = preferences.getString('moment.v1');
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _plans = (data['plans'] as List)
            .map((p) => TimerPlan.fromJson(Map<String, dynamic>.from(p as Map)))
            .toList();
        final order = data['planOrder'];
        _planOrder = order is List ? order.whereType<String>().toList() : null;
        if (_planOrder != null) _setPlanOrder(plans);
        history = (data['history'] as List)
            .map(
              (p) =>
                  SessionRecord.fromJson(Map<String, dynamic>.from(p as Map)),
            )
            .toList();
        recentDurations = (data['recent'] as List).cast<int>();
        selectedSeconds = data['selected'] as int;
        sound = data['sound'] as bool;
        vibration = data['vibration'] as bool;
        finishVibration = data['finishVibration'] as bool? ?? vibration;
        countdownSound = data['countdownSound'] as bool? ?? true;
        final savedTone = data['tone'] as String? ?? 'chime';
        toneId =
            savedTone == 'system' ||
                alertTones.any((tone) => tone.id == savedTone)
            ? savedTone
            : 'chime';
        systemToneUri = data['systemToneUri'] as String?;
        systemToneName = data['systemToneName'] as String?;
        keepAwake = data['awake'] as bool;
        appearance = AppearanceMode.values.firstWhere(
          (mode) => mode.name == data['appearance'],
          orElse: () => AppearanceMode.system,
        );
        themeAccent = ThemeAccent.values.firstWhere(
          (accent) => accent.name == data['themeAccent'],
          orElse: () => ThemeAccent.jade,
        );
        if (data['session'] != null) {
          session = TimerSession.fromJson(
            Map<String, dynamic>.from(data['session'] as Map),
          );
          tick();
        }
      } catch (_) {
        _plans = List.of(starterPlans);
        _planOrder = null;
        history = [];
        recentDurations = [];
        session = null;
        selectedSeconds = 1500;
        sound = vibration = keepAwake = true;
        finishVibration = countdownSound = true;
        toneId = 'chime';
        systemToneUri = systemToneName = null;
        appearance = AppearanceMode.system;
        themeAccent = ThemeAccent.jade;
        storageError = '部分本地数据无法读取，已保留原始备份。';
        await preferences.setString('moment.recovery', raw);
      }
    }
    if (autoTick) {
      _ticker = Timer.periodic(const Duration(milliseconds: 40), (_) => tick());
    }
    notifyListeners();
  }

  void tick([DateTime? at]) {
    final active = session;
    if (active == null || !active.running) return;
    final finishesAt = active.lastTickAt.add(
      Duration(milliseconds: active.totalRemainingMs),
    );
    final now = at ?? DateTime.now();
    final oldSeconds = active.remainingSeconds;
    final liveTransition = now.difference(active.lastTickAt).inSeconds < 2;
    final changed = active.advance(now);
    if (active.completed) {
      _record(true, at: finishesAt);
      if (liveTransition) onPhaseChanged?.call();
      unawaited(save());
      unawaited(onSessionChanged?.call());
    } else if (changed) {
      if (liveTransition) onPhaseChanged?.call();
      unawaited(save());
      unawaited(onSessionChanged?.call());
    }
    if (liveTransition) _emitCountdown();
    if (changed || oldSeconds != active.remainingSeconds) notifyListeners();
  }

  void _emitCountdown() {
    final active = session;
    if (active == null || !active.running) return;
    final seconds = active.remainingSeconds;
    if (seconds < 1 || seconds > 10) return;
    final key = '${active.id}:${active.index}:$seconds';
    if (_lastCountdownKey == key) return;
    _lastCountdownKey = key;
    onCountdownTick?.call(seconds);
  }

  Future<void> selectDuration(int seconds) async {
    selectedSeconds = seconds.clamp(1, 86399);
    notifyListeners();
    await save();
  }

  Future<void> startSingle([int? seconds]) async {
    _ensureIdle();
    final duration = seconds ?? selectedSeconds;
    if (duration < 1 || duration > 86399) {
      throw ArgumentError.value(duration, 'seconds');
    }
    selectedSeconds = duration;
    recentDurations = [
      duration,
      ...recentDurations.where((s) => s != duration),
    ].take(6).toList();
    final now = DateTime.now();
    session = TimerSession(
      id: now.microsecondsSinceEpoch.toString(),
      name: '单次计时',
      phases: [TimerPhase(name: '专注时间', seconds: duration)],
      startedAt: now,
    );
    await _changed();
  }

  Future<void> startPlan(TimerPlan plan) async {
    _ensureIdle();
    if (plan.steps.isEmpty ||
        plan.steps.length > 20 ||
        plan.rounds < 1 ||
        plan.rounds > 12 ||
        plan.steps.any((s) => s.workSeconds < 1 || s.restSeconds < 0)) {
      throw ArgumentError('分组至少需要一个有效阶段');
    }
    final now = DateTime.now();
    session = TimerSession(
      id: now.microsecondsSinceEpoch.toString(),
      name: plan.name,
      phases: plan.phases,
      startedAt: now,
      plan: plan,
    );
    await _changed();
  }

  void _ensureIdle() {
    if (session != null && !session!.completed) {
      throw StateError('已有计时正在进行');
    }
  }

  Future<void> togglePause() async {
    final active = session;
    if (active == null || active.completed) return;
    if (active.running) {
      active.pause(DateTime.now());
      if (active.completed) _record(true);
    } else {
      active.resume(DateTime.now());
    }
    await _changed();
  }

  Future<void> skipPhase() async {
    final active = session;
    if (active == null || active.completed) return;
    active.skip(DateTime.now());
    if (active.completed) _record(true);
    await _changed();
  }

  Future<void> stop() async {
    final active = session;
    if (active == null) return;
    active.advance(DateTime.now());
    if (!history.any((r) => r.id == active.id)) {
      _record(active.completed);
    }
    session = null;
    await _changed();
  }

  Future<void> dismissCompletion() async {
    session = null;
    await _changed();
  }

  void _record(bool finished, {DateTime? at}) {
    final active = session!;
    if (history.any((r) => r.id == active.id)) return;
    history.insert(
      0,
      SessionRecord(
        id: active.id,
        name: active.name,
        endedAt: at ?? DateTime.now(),
        elapsedSeconds: active.elapsedMs ~/ 1000,
        targetSeconds: active.totalSeconds,
        finished: finished,
        plan: active.plan,
      ),
    );
    history = history.take(500).toList();
  }

  Future<void> savePlan(TimerPlan plan) async {
    final index = _plans.indexWhere((p) => p.id == plan.id);
    if (index < 0) {
      _plans.add(plan);
    } else {
      _plans[index] = plan;
    }
    notifyListeners();
    await save();
  }

  Future<void> deletePlan(String id) async {
    _plans.removeWhere((p) => p.id == id);
    if (_planOrder != null) _setPlanOrder(plans);
    notifyListeners();
    await save();
  }

  Future<void> movePlan(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final reordered = plans.toList();
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    _setPlanOrder(reordered);
    notifyListeners();
    await save();
  }

  Future<void> resetPlanOrder() async {
    if (_planOrder == null) return;
    _planOrder = null;
    notifyListeners();
    await save();
  }

  void _setPlanOrder(List<TimerPlan> ordered) {
    final ids = ordered.map((plan) => plan.id).toList();
    final original = _plans.map((plan) => plan.id).toList();
    _planOrder = listEquals(ids, original) ? null : ids;
  }

  Future<void> clearHistory() async {
    history.clear();
    notifyListeners();
    await save();
  }

  Future<void> updateSettings({
    bool? sound,
    bool? vibration,
    bool? finishVibration,
    bool? countdownSound,
    String? toneId,
    String? systemToneUri,
    String? systemToneName,
    bool? keepAwake,
  }) async {
    if (toneId != null &&
        toneId != 'system' &&
        !alertTones.any((tone) => tone.id == toneId)) {
      throw ArgumentError.value(toneId, 'toneId');
    }
    this.sound = sound ?? this.sound;
    this.vibration = vibration ?? this.vibration;
    this.finishVibration = finishVibration ?? this.finishVibration;
    this.countdownSound = countdownSound ?? this.countdownSound;
    this.toneId = toneId ?? this.toneId;
    this.systemToneUri = systemToneUri ?? this.systemToneUri;
    this.systemToneName = systemToneName ?? this.systemToneName;
    this.keepAwake = keepAwake ?? this.keepAwake;
    await _changed();
  }

  Future<void> updateTheme({
    AppearanceMode? appearance,
    ThemeAccent? accent,
  }) async {
    this.appearance = appearance ?? this.appearance;
    themeAccent = accent ?? themeAccent;
    notifyListeners();
    // Appearance does not change timer, audio or notification scheduling.
    await save();
  }

  Future<void> _changed() async {
    notifyListeners();
    await save();
    await onSessionChanged?.call();
    _emitCountdown();
  }

  Future<void> save() {
    final snapshot = jsonEncode({
      'plans': _plans.map((p) => p.toJson()).toList(),
      'planOrder': _planOrder,
      'history': history.map((r) => r.toJson()).toList(),
      'recent': recentDurations,
      'selected': selectedSeconds,
      'sound': sound,
      'vibration': vibration,
      'finishVibration': finishVibration,
      'countdownSound': countdownSound,
      'tone': toneId,
      'systemToneUri': systemToneUri,
      'systemToneName': systemToneName,
      'awake': keepAwake,
      'appearance': appearance.name,
      'themeAccent': themeAccent.name,
      'session': session?.toJson(),
    });
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final success = await preferences.setString('moment.v1', snapshot);
        if (!success) throw StateError('Write failed');
      } catch (_) {
        storageError = '保存失败，请检查设备存储空间。';
        notifyListeners();
      }
    });
    return _pendingWrite;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
