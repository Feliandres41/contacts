import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:agendo/providers/contacts_api.dart';
import 'package:agendo/screens/home_screen.dart';

void main() {
  testWidgets('shows the contact image URL in its avatar', (tester) async {
    final api = ContactsApi(
      client: MockClient((_) async => http.Response('', 404)),
    );
    api.contacts = [
      {
        'name': 'Carla',
        'number': '3001234567',
        'url': 'https://example.com/avatar.jpg',
      },
      {'name': 'Ximena', 'number': '3007654321'},
    ];
    addTearDown(api.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: api,
        child: MaterialApp(home: HomeScreen(onThemeChanged: (_) {})),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('X'), findsOneWidget);
  });
}
