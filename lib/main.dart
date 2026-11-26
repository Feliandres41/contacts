import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers/contacts_api.dart';
import 'routers/router_apk.dart';

void main() {
  runApp(const ConsumerProvider());
}

class ConsumerProvider extends StatefulWidget {
  const ConsumerProvider({super.key});

  @override
  State<ConsumerProvider> createState() => _ConsumerProviderState();
}

class _ConsumerProviderState extends State<ConsumerProvider> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString('theme_mode') ?? 'system';
    if (!mounted) return;
    setState(() {
      _themeMode = switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    });
  }

  Future<void> setTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ContactsApi(),
      child: MyApp(themeMode: _themeMode, onThemeChanged: setTheme),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  static const lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F766E),
    onPrimary: Colors.white,
    secondary: Color(0xFFF59E0B),
    onSecondary: Color(0xFF0F172A),
    error: Color(0xFFDC2626),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF0F172A),
  );

  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF2DD4BF),
    onPrimary: Color(0xFF0B1220),
    secondary: Color(0xFFF59E0B),
    onSecondary: Color(0xFF0B1220),
    error: Color(0xFFF87171),
    onError: Color(0xFF0B1220),
    surface: Color(0xFF111827),
    onSurface: Color(0xFFE2E8F0),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Agendo',
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: lightScheme,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Color(0xFF0F172A)),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkScheme,
        scaffoldBackgroundColor: const Color(0xFF0B1220),
      ),
      initialRoute: RouterApk.initialRoute,
      routes: RouterApk.routes(onThemeChanged: onThemeChanged),
    );
  }
}
