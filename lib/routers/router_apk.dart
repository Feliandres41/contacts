import 'package:material_ui/material_ui.dart';

import '../screens/screens.dart';

class RouterApk {
  static const initialRoute = '/';

  static Map<String, WidgetBuilder> routes({
    required ValueChanged<ThemeMode> onThemeChanged,
  }) {
    return {
      '/': (context) => const SplashScreen(),
      '/login': (context) => const LoginScreen(),
      '/home': (context) => HomeScreen(onThemeChanged: onThemeChanged),
    };
  }
}
