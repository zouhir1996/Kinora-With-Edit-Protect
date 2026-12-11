import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/kinora_app.dart';
import 'controllers/theme_controller.dart';
import 'core/storage/preference_keys.dart';
import 'services/ad_service.dart';

final themeController = ThemeController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Fire-and-forget: ads load in the background and never delay app startup.
  unawaited(AdService.instance.start());

  await PreferenceKeys.migrateIfNeeded();
  await themeController.load();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(KinoraApp(themeController: themeController));
}
