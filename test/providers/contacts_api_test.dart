import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:agendo/providers/contacts_api.dart';

void main() {
  const formFields = {
    'name': 'Ana Pérez',
    'email': 'ana@example.com',
    'number': '3001234567',
    'residence': 'Calle 10',
    'url': 'https://example.com',
  };

  test('creates a contact using the API route and field names', () async {
    late http.Request sentRequest;
    final client = MockClient((request) async {
      sentRequest = request;
      return http.Response(
        jsonEncode({
          'message': 'Contacto creado exitosamente.',
          'data': {
            'id': 12,
            'name': 'Ana Pérez',
            'email': 'ana@example.com',
            'number_phone': '3001234567',
            'address': 'Calle 10',
            'avatar': 'https://example.com',
          },
        }),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ContactsApi(client: client);
    addTearDown(api.dispose);

    final result = await api.createContact(formFields);

    expect(sentRequest.method, 'POST');
    expect(sentRequest.url.path, '/api/v1/contact/created');
    expect(jsonDecode(sentRequest.body), {
      'name': 'Ana Pérez',
      'email': 'ana@example.com',
      'number_phone': '3001234567',
      'address': 'Calle 10',
      'avatar': 'https://example.com',
    });
    expect(result.success, isTrue);
    expect(api.contacts.single['id'], 12);
    expect(api.contacts.single['number'], '3001234567');
    expect(api.contacts.single['residence'], 'Calle 10');
    expect(api.contacts.single['url'], 'https://example.com');
  });

  test('maps API validation errors back to the form fields', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'message': 'The number phone field is required.',
          'errors': {
            'number_phone': ['El número de teléfono es obligatorio.'],
          },
        }),
        422,
        headers: {'content-type': 'application/json'},
      ),
    );
    final api = ContactsApi(client: client);
    addTearDown(api.dispose);

    final result = await api.createContact(formFields);

    expect(result.success, isFalse);
    expect(result.errors['number'], ['El número de teléfono es obligatorio.']);
    expect(api.isLoading, isFalse);
  });

  test('loads and normalizes contacts from the API response wrapper', () async {
    late http.Request sentRequest;
    final client = MockClient((request) async {
      sentRequest = request;
      return http.Response(
        jsonEncode({
          'contact': [
            {
              'id': 12,
              'name': 'Ana Pérez',
              'email': 'ana@example.com',
              'number_phone': '3001234567',
              'address': 'Calle 10',
              'avatar': 'https://example.com',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ContactsApi(client: client);
    addTearDown(api.dispose);

    final result = await api.getContacts();

    expect(sentRequest.url.path, '/api/v1/contact/');
    expect(result.success, isTrue);
    expect(api.contacts.single['id'], 12);
    expect(api.contacts.single['number'], '3001234567');
    expect(api.contacts.single['residence'], 'Calle 10');
    expect(api.contacts.single['url'], 'https://example.com');
  });

  test('loads contacts immediately after a successful login', () async {
    var contactRequestUsedToken = false;
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'session-token',
            'user': {'id': 5, 'name': 'Ana'},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.url.path == '/api/v1/contact/') {
        contactRequestUsedToken =
            request.headers['Authorization'] == 'Bearer session-token';
        return http.Response(
          jsonEncode({
            'contact': [
              {
                'id': 12,
                'name': 'Ana Pérez',
                'email': 'ana@example.com',
                'number_phone': '3001234567',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      return http.Response('', 404);
    });
    final tokenStore = MemoryTokenStore();
    final api = ContactsApi(client: client, tokenStore: tokenStore);
    addTearDown(api.dispose);

    final result = await api.login('ana@example.com', 'password');

    expect(result.success, isTrue);
    expect(tokenStore.token, 'session-token');
    expect(contactRequestUsedToken, isTrue);
    expect(api.contacts.single['name'], 'Ana Pérez');
    expect(api.isLoading, isFalse);
  });
}

class MemoryTokenStore implements TokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async {
    this.token = token;
  }

  @override
  Future<void> delete() async {
    token = null;
  }
}
