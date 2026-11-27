import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'controller.dart';
import 'platform_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'NotoSansSC']) {
      final license = await rootBundle.loadString(
        'assets/fonts/$font-LICENSE.txt',
      );
      yield LicenseEntryWithLineBreaks([font], license);
    }
  });
  final preferences = await SharedPreferences.getInstance();
  final controller = AppController(preferences);
  await controller.load();
  final services = PlatformServices();
  await services.initialize();
  runApp(MomentApp(controller: controller, services: services));
}
