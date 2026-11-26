import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:agendo/providers/contacts_api.dart';
import 'package:agendo/screens/login_screen.dart';

void main() {
  testWidgets('Login screen validates empty fields', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ContactsApi(),
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Agendo'), findsOneWidget);
    await tester.tap(find.text('Entrar'));
    await tester.pump();

    expect(find.text('El correo es obligatorio.'), findsOneWidget);
    expect(find.text('La contraseña es obligatoria.'), findsOneWidget);
  });
}
