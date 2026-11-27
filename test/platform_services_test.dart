import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moment_timer/controller.dart';
import 'package:moment_timer/platform_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppController controller;
  late PlatformServices services;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = AppController(
      await SharedPreferences.getInstance(),
      autoTick: false,
    );
    await controller.load();
    services = PlatformServices();
  });

  tearDown(() {
    controller.dispose();
    services.dispose();
  });

  test(
    'Android plays each live countdown tick through the native channel',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel('app.moment/alerts');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final methods = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });

      controller.onCountdownTick = (seconds) =>
          services.countdownTick(controller, seconds);
      await controller.startSingle(10);
      final start = controller.session!.startedAt;
      for (var second = 1; second <= 10; second++) {
        controller.tick(start.add(Duration(seconds: second)));
      }
      await controller.save();
      expect(methods, List.filled(10, 'playCountdownTick'));

      await controller.startSingle(5);
      await controller.togglePause();
      final active = controller.session!;
      services.countdownTick(controller, active.remainingSeconds);
      await controller.togglePause();
      services.foreground = false;
      services.countdownTick(controller, active.remainingSeconds);
      services.foreground = true;
      await controller.updateSettings(countdownSound: false);
      services.countdownTick(controller, active.remainingSeconds);
      await controller.updateSettings(countdownSound: true, sound: false);
      services.countdownTick(controller, active.remainingSeconds);
      await services.stopAlerts();

      expect(methods.skip(10), ['playCountdownTick', 'stopAlerts']);
    },
  );

  test('finish vibration is independent and uses the long waveform', () async {
    await controller.updateSettings(vibration: false, finishVibration: true);
    final finish = services.detailsFor(controller, completed: true).android!;
    final stage = services.detailsFor(controller, completed: false).android!;
    expect(finish.enableVibration, isTrue);
    expect(finish.vibrationPattern, [0, 500, 180, 500, 180, 700]);
    expect(stage.enableVibration, isFalse);
    expect(stage.vibrationPattern, isNull);
    expect(finish.channelId, isNot(stage.channelId));
  });

  test(
    'changing tones creates a new notification channel with correct sound',
    () async {
      final original = services
          .detailsFor(controller, completed: true)
          .android!;
      await controller.updateSettings(toneId: 'digital');
      final digital = services.detailsFor(controller, completed: true).android!;
      expect(digital.channelId, isNot(original.channelId));
      expect(
        (digital.sound! as RawResourceAndroidNotificationSound).sound,
        'digital',
      );
      expect(digital.audioAttributesUsage, AudioAttributesUsage.alarm);
      expect(
        services.detailsFor(controller, completed: true).iOS!.sound,
        'digital.wav',
      );
      await controller.updateSettings(
        toneId: 'system',
        systemToneUri: 'content://media/internal/audio/media/7',
      );
      final system = services.detailsFor(controller, completed: true).android!;
      expect(system.channelId, isNot(digital.channelId));
      expect(
        (system.sound! as UriAndroidNotificationSound).sound,
        'content://media/internal/audio/media/7',
      );
      await controller.updateSettings(
        systemToneUri: 'content://media/internal/audio/media/8',
      );
      expect(
        services.detailsFor(controller, completed: true).android!.channelId,
        isNot(system.channelId),
      );
    },
  );

  test(
    'silent sound and finish vibration switches remain independent',
    () async {
      await controller.updateSettings(sound: false, finishVibration: true);
      final details = services.detailsFor(controller, completed: true);
      expect(details.android!.playSound, isFalse);
      expect(details.android!.enableVibration, isTrue);
      expect(details.iOS!.presentSound, isFalse);
    },
  );
}
