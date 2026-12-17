import 'package:flutter/material.dart';

import 'router.dart';
import 'screens/chat/call_screen.dart';
import 'theme.dart';
import 'theme_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VynkThemeController.instance.loadSavedTheme();
  runApp(const VynkApp());
}

class VynkApp extends StatelessWidget {
  const VynkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return VynkThemeInkWipeHost(
      child: ValueListenableBuilder<bool>(
        valueListenable: VynkThemeController.instance.isDarkNotifier,
        builder: (context, isDark, _) => MaterialApp.router(
          title: 'Vynk',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(isDark: isDark),
          themeAnimationDuration: Duration.zero,
          routerConfig: router,
          builder: (context, child) => IncomingCallHost(
            navigatorKey: rootNavigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
