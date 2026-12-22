import 'package:flutter/material.dart';

import 'router.dart';
import 'screens/chat/call_screen.dart';
import 'services/device_security_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'widgets/biometric_lock_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VynkThemeController.instance.loadSavedTheme();
  await DeviceSecurityService.instance.init();
  await NotificationService.instance.init();
  await VynkPushService.instance.init();
  runApp(const VynkApp());
}

class VynkApp extends StatelessWidget {
  const VynkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: VynkThemeController.instance.isDarkNotifier,
      builder: (context, isDark, _) => MaterialApp.router(
        title: 'Vynk',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(isDark: isDark),
        themeAnimationDuration: Duration.zero,
        routerConfig: router,
        builder: (context, child) => BiometricLockGate(
          child: IncomingCallHost(
            navigatorKey: rootNavigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
