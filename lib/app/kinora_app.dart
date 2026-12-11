import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../controllers/recording_status_controller.dart';
import '../controllers/theme_controller.dart';
import '../screens/splash/splash_screen.dart';
import '../services/ad_navigator_observer.dart';
import '../theme/app_theme.dart';
import '../widgets/global_recording_indicator.dart';

class KinoraApp extends StatelessWidget {
  const KinoraApp({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            title: AppConfig.appDisplayName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeController.themeMode,
            navigatorObservers: [AdNavigatorObserver()],
            builder: (context, child) {
              return Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  GlobalRecordingIndicator(
                    controller: recordingStatusController,
                  ),
                ],
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
