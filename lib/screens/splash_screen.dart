import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/contacts_api.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveSession());
  }

  // Decide a qué pantalla ir según la sesión guardada.
  Future<void> _resolveSession() async {
    final api = context.read<ContactsApi>();
    await api.initialize();
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      api.isAuthenticated ? '/home' : '/login',
      arguments: api.errorMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
