import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'alert_tone.dart';
import 'controller.dart';

class PlatformServices extends ChangeNotifier {
  final _notifications = FlutterLocalNotificationsPlugin();
  static const _native = MethodChannel('app.moment/alerts');
  late final _player = AudioPlayer();
  late final _tickPlayer = AudioPlayer();
  Future<void>? _audioInitialization;
  Future<void>? _tickInitialization;
  String? _preparedTone;
  bool _ready = false;
  bool _permissionRequested = false;
  bool notificationsAllowed = false;
  bool exactAlarmsAllowed = false;
  bool foreground = true;
  String? _warning;
  String? _currentSessionId;
  Future<void> _queue = Future.value();
  int _audioGeneration = 0;
  String? _audioSessionState;
  final _vibrationTimers = <Timer>[];

  String? get warning => _warning;
  set warning(String? value) {
    if (_warning == value) return;
    _warning = value;
    notifyListeners();
  }

  bool get nativeMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool get supportsSystemTones =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String get notificationStatus => !nativeMobile
      ? '应用内提醒'
      : warning ??
            (notificationsAllowed && exactAlarmsAllowed
                ? '通知与精确定时已开启'
                : notificationsAllowed
                ? '通知已开启，精确定时未开启'
                : '通知权限未开启');

  Future<void> initialize() async {
    if (!nativeMobile) return;
    try {
      tzdata.initializeTimeZones();
      final initialized = await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      if (initialized == false) throw StateError('Notifications unavailable');
      _ready = true;
      await _readPermissions();
      warning = null;
    } catch (error) {
      _ready = false;
      debugPrint('Notification initialization: $error');
      warning = '系统提醒暂不可用，点击重试；应用内提醒正常。';
    }
  }

  Future<void> _readPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()!;
      notificationsAllowed = await android.areNotificationsEnabled() ?? false;
      exactAlarmsAllowed =
          await android.canScheduleExactNotifications() ?? false;
    } else {
      final permissions = await _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();
      notificationsAllowed = permissions?.isEnabled ?? false;
      exactAlarmsAllowed = true;
    }
    notifyListeners();
  }

  Future<void> requestPermissions({bool exact = false}) async {
    if (!nativeMobile) return;
    if (!_ready) await initialize();
    if (!_ready) return;
    _permissionRequested = true;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()!;
        await android.requestNotificationsPermission();
        if (exact &&
            !(await android.canScheduleExactNotifications() ?? false)) {
          await android.requestExactAlarmsPermission();
        }
      } else {
        await _notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: false, sound: true);
      }
      await _readPermissions();
      warning = !notificationsAllowed
          ? '通知权限未开启，锁屏后可能无法收到到时提醒。'
          : !exactAlarmsAllowed
          ? '未开启精确定时权限，后台提醒可能延迟。'
          : null;
    } catch (error) {
      debugPrint('Notification permissions: $error');
      warning = '无法获取提醒权限，请在系统设置中检查。';
    }
  }

  Future<void> synchronize(AppController controller) {
    _queue = _queue.then((_) => _sync(controller)).catchError((Object error) {
      debugPrint('Notification scheduling: $error');
      warning = '后台提醒设置失败，应用内提醒正常；点击重试。';
    });
    return _queue;
  }

  Future<void> _sync(AppController controller) async {
    final active = controller.session;
    final state = active == null ? null : '${active.id}:${active.status.name}';
    if (active == null || (state != _audioSessionState && !active.completed)) {
      await stopAlerts();
    }
    _audioSessionState = state;
    if (foreground) {
      unawaited(
        _prepareTone(controller).catchError((Object error) {
          debugPrint('Audio preparation: $error');
        }),
      );
      if (!supportsSystemTones) {
        unawaited(
          _initializeTickPlayer().catchError((Object error) {
            debugPrint('Countdown audio preparation: $error');
          }),
        );
      }
    }
    try {
      await WakelockPlus.toggle(
        enable:
            foreground &&
            controller.keepAwake &&
            active != null &&
            active.running,
      );
    } catch (_) {
      // Screen wake locks are best-effort on unsupported platforms.
    }
    if (!_ready) return;
    if (active != null && active.id != _currentSessionId) {
      await _notifications.cancelAll();
      _currentSessionId = active.id;
    }
    // Do not cancel the OS alert when Dart also reaches zero in the background.
    if (!foreground && active?.completed == true) return;
    await _notifications.cancelAllPendingNotifications();
    if (active == null || !active.running) return;
    if (foreground) {
      if (!_permissionRequested &&
          !(controller.preferences.getBool('moment.permissionsRequested') ??
              false)) {
        _permissionRequested = true;
        await controller.preferences.setBool(
          'moment.permissionsRequested',
          true,
        );
        await requestPermissions();
      } else {
        await _readPermissions();
      }
      return;
    }
    await _readPermissions();
    if (!notificationsAllowed) return;
    var end = active.lastTickAt.add(Duration(milliseconds: active.remainingMs));
    final schedule =
        <({int id, DateTime at, String title, String body, bool last})>[];
    for (var i = active.index; i < active.phases.length; i++) {
      final isLast = i == active.phases.length - 1;
      schedule.add((
        id: isLast ? 1000 : i + 1,
        at: end,
        title: isLast ? '${active.name} · 计时完成' : active.phases[i + 1].name,
        body: isLast
            ? '这一刻，完成了。'
            : '第 ${active.phases[i + 1].round} 轮 · ${active.phases[i + 1].isRest ? '休息' : '开始下一阶段'}',
        last: isLast,
      ));
      if (!isLast) {
        end = end.add(Duration(seconds: active.phases[i + 1].seconds));
      }
    }
    final pending = schedule.length > 60
        ? [...schedule.take(59), schedule.last]
        : schedule;
    for (final item in pending) {
      if (!item.at.isAfter(DateTime.now())) continue;
      await _notifications.zonedSchedule(
        id: item.id,
        scheduledDate: tz.TZDateTime.from(item.at, tz.UTC),
        notificationDetails: detailsFor(controller, completed: item.last),
        androidScheduleMode: exactAlarmsAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: item.title,
        body: item.body,
      );
    }
  }

  NotificationDetails detailsFor(
    AppController controller, {
    required bool completed,
  }) {
    final vibrate = completed
        ? controller.finishVibration
        : controller.vibration;
    final useSystem = controller.toneId == 'system';
    final uri = useSystem
        ? controller.systemToneUri ?? 'content://settings/system/alarm_alert'
        : '';
    // Channel sound/vibration cannot be mutated after Android creates it.
    var uriHash = 0x811c9dc5;
    for (final unit in uri.codeUnits) {
      uriHash = ((uriHash ^ unit) * 0x01000193) & 0xffffffff;
    }
    final channel =
        'timer_v2_${controller.toneId}_${uriHash.toRadixString(16)}_'
        '${controller.sound}_${vibrate}_$completed';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        '计时${completed ? '结束' : '阶段'} · ${controller.toneName}',
        channelDescription: '阶段切换与倒计时结束提醒',
        importance: Importance.high,
        priority: Priority.high,
        playSound: controller.sound,
        sound: useSystem
            ? UriAndroidNotificationSound(uri)
            : RawResourceAndroidNotificationSound(
                builtInTone(controller.toneId).id,
              ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: vibrate,
        vibrationPattern: vibrate
            ? Int64List.fromList(
                completed ? [0, 500, 180, 500, 180, 700] : [0, 180],
              )
            : null,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentSound: controller.sound,
        sound: useSystem ? null : '${builtInTone(controller.toneId).id}.wav',
      ),
    );
  }

  AudioContext _audioContext({bool countdown = false}) => AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: countdown ? AndroidUsageType.media : AndroidUsageType.alarm,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  Future<void> _initializeAudio() => _audioInitialization ??= () async {
    try {
      await _player.setAudioContext(_audioContext());
      if (supportsSystemTones) {
        await _player.setPlayerMode(PlayerMode.lowLatency);
      }
      await _player.setReleaseMode(ReleaseMode.stop);
    } catch (_) {
      _audioInitialization = null;
      rethrow;
    }
  }();

  Future<void> _initializeTickPlayer() => _tickInitialization ??= () async {
    try {
      await _tickPlayer.setAudioContext(_audioContext(countdown: true));
      await _tickPlayer.setReleaseMode(ReleaseMode.stop);
      await _tickPlayer.setVolume(supportsSystemTones ? 1 : .45);
      await _tickPlayer.setSource(AssetSource('audio/tick.wav'));
    } catch (_) {
      _tickInitialization = null;
      rethrow;
    }
  }();

  Future<void> _prepareTone(AppController controller) async {
    await _initializeAudio();
    final key = '${controller.toneId}:${controller.systemToneUri}';
    if (_preparedTone == key) return;
    if (controller.toneId == 'system' && supportsSystemTones) {
      await _native.invokeMethod<void>('prepareSystemTone', {
        'uri': controller.systemToneUri,
      });
    } else {
      await _player.setSource(
        AssetSource(builtInTone(controller.toneId).asset),
      );
    }
    _preparedTone = key;
  }

  Future<void> _playTone(AppController controller) async {
    final generation = ++_audioGeneration;
    try {
      await _prepareTone(controller);
      if (generation != _audioGeneration) return;
      if (controller.toneId == 'system' && supportsSystemTones) {
        await _native.invokeMethod<void>('playSystemTone', {
          'uri': controller.systemToneUri,
        });
      } else {
        await _player.stop();
        await _player.resume();
      }
    } catch (error) {
      debugPrint('Timer sound: $error');
    }
  }

  Future<Map<String, String>?> chooseSystemTone(String? existingUri) async {
    if (!supportsSystemTones) return null;
    await stopAlerts();
    return _native.invokeMapMethod<String, String>('chooseSystemTone', {
      'uri': existingUri,
    });
  }

  Future<void> previewTone(AppController controller) => _playTone(controller);

  void countdownTick(AppController controller, int seconds) {
    final active = controller.session;
    if (active == null) return;
    final phaseIndex = active.index;
    bool isCurrent() =>
        foreground &&
        controller.sound &&
        controller.countdownSound &&
        identical(controller.session, active) &&
        active.running &&
        active.index == phaseIndex &&
        active.remainingSeconds == seconds;

    unawaited(_playCountdownTick(isCurrent));
  }

  Future<void> _playCountdownTick(bool Function() isCurrent) async {
    if (!isCurrent()) return;
    try {
      if (supportsSystemTones) {
        try {
          if (await _native.invokeMethod<bool>('playCountdownTick') == true) {
            return;
          }
        } catch (error) {
          debugPrint('Android countdown sound: $error');
        }
      }
      if (!isCurrent()) return;
      await _initializeTickPlayer();
      if (!isCurrent()) return;
      await _tickPlayer.stop();
      if (isCurrent()) await _tickPlayer.resume();
    } catch (error) {
      debugPrint('Countdown tick: $error');
    }
  }

  Future<void> vibrateFinish() async {
    if (supportsSystemTones) {
      try {
        await _native.invokeMethod<void>('vibrateFinish');
        return;
      } catch (_) {
        // Fall back to haptics when waveform vibration is unavailable.
      }
    }
    await HapticFeedback.heavyImpact();
    for (final delay in [680, 1360]) {
      _vibrationTimers.add(
        Timer(Duration(milliseconds: delay), () {
          unawaited(HapticFeedback.heavyImpact());
        }),
      );
    }
  }

  Future<void> stopAlerts() async {
    _audioGeneration++;
    for (final timer in _vibrationTimers) {
      timer.cancel();
    }
    _vibrationTimers.clear();
    if (_audioInitialization != null) {
      try {
        await _player.stop();
      } catch (_) {}
    }
    if (_tickInitialization != null) {
      try {
        await _tickPlayer.stop();
      } catch (_) {}
    }
    if (supportsSystemTones) {
      try {
        await _native.invokeMethod<void>('stopAlerts');
      } catch (_) {}
    }
  }

  void feedback(AppController controller) {
    if (!foreground) return;
    final active = controller.session;
    if (active == null) return;
    if (controller.sound) unawaited(_playTone(controller));
    if (active.completed && controller.finishVibration) {
      unawaited(vibrateFinish());
    } else if (!active.completed && controller.vibration) {
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  @override
  void dispose() {
    for (final timer in _vibrationTimers) {
      timer.cancel();
    }
    if (_audioInitialization != null) {
      unawaited(_player.dispose());
    }
    if (_tickInitialization != null) {
      unawaited(_tickPlayer.dispose());
    }
    super.dispose();
  }
}
