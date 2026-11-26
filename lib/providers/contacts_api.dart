import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiResult {
  const ApiResult({
    required this.success,
    this.message,
    this.errors = const {},
  });

  final bool success;
  final String? message;
  final Map<String, List<String>> errors;
}

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: 'agendo_token');

  @override
  Future<void> write(String token) =>
      _storage.write(key: 'agendo_token', value: token);

  @override
  Future<void> delete() => _storage.delete(key: 'agendo_token');
}

class ContactsApi extends ChangeNotifier {
  ContactsApi({http.Client? client, TokenStore? tokenStore})
    : _tokenStore = tokenStore ?? const SecureTokenStore(),
      _client = client ?? http.Client();
  //aqui cambiar por la ip publica de la api 
  /*
  Para poner la ip publica escribe php artisan serve --host=0.0.0.0
  busca en el cmd ipconfig y reemplazas la ip aqui
   */
  final _url = 'http://10.10.100.249:8000/api/v1';

  final TokenStore _tokenStore;
  final http.Client _client;
  String _token = '';
  Map<String, dynamic>? user;
  List<Map<String, dynamic>> contacts = [];
  bool isLoading = false;
  String? errorMessage;
  bool initialized = false;

  // Recupera la sesión guardada y carga los contactos al iniciar la app.
  Future<void> initialize() async {
    if (initialized) return;
    _token = await _tokenStore.read() ?? '';
    initialized = true;
    if (_token.isNotEmpty) {
      await getContacts();
    } else {
      notifyListeners();
    }
  }

  bool get isAuthenticated => _token.isNotEmpty;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (_token.isNotEmpty) 'Authorization': 'Bearer $_token',
  };

  // Envía las credenciales y guarda el token cuando el inicio de sesión funciona.
  Future<ApiResult> login(String email, String password) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await _client
          .post(
            Uri.parse('$_url/auth/login'),
            headers: _headers,
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _token = data['token']?.toString() ?? '';
        user = data['user'] == null
            ? null
            : Map<String, dynamic>.from(data['user'] as Map);
        await _tokenStore.write(_token);
        final contactsResult = await getContacts();
        if (!isAuthenticated) {
          return ApiResult(
            success: false,
            message: contactsResult.message ?? 'Tu sesión terminó',
          );
        }
        return const ApiResult(success: true);
      }

      final message = _apiMessage(response);
      isLoading = false;
      errorMessage = message;
      notifyListeners();
      return ApiResult(
        success: false,
        message: message,
        errors: _validationErrors(response),
      );
    } catch (_) {
      const message = 'No hay conexión con el servidor';
      isLoading = false;
      errorMessage = message;
      notifyListeners();
      return const ApiResult(success: false, message: message);
    }
  }

  // Consulta los contactos y actualiza la lista que observan las pantallas.
  Future<ApiResult> getContacts() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final response = await _client
          .get(Uri.parse('$_url/contact/'), headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final dataContacts = data['contact'] as List;
        contacts = dataContacts
            .map(
              (item) => _normalizeContact(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList();
        _sortContacts();
        isLoading = false;
        notifyListeners();
        return const ApiResult(success: true);
      }
      if (response.statusCode == 401) {
        await _clearSession();
        const message = 'Tu sesión terminó';
        isLoading = false;
        errorMessage = message;
        notifyListeners();
        return const ApiResult(success: false, message: message);
      }
      final message = _generalError(response);
      isLoading = false;
      errorMessage = message;
      notifyListeners();
      return ApiResult(success: false, message: message);
    } catch (_) {
      const message = 'No hay conexión con el servidor';
      isLoading = false;
      errorMessage = message;
      notifyListeners();
      return const ApiResult(success: false, message: message);
    }
  }

  // Crea un contacto y agrega el resultado a la lista local.
  Future<ApiResult> createContact(Map<String, dynamic> fields) async {
    return _mutate(
      method: 'POST',
      url: '$_url/contact/created',
      fields: fields,
      successMessage: 'Contacto creado exitosamente',
    );
  }

  // Actualiza un contacto existente y sincroniza la lista local.
  Future<ApiResult> updateContact(
    String id,
    Map<String, dynamic> fields,
  ) async {
    return _mutate(
      method: 'PUT',
      url: '$_url/contact/update/$id',
      fields: fields,
      successMessage: 'Contacto actualizado exitosamente',
    );
  }

  // Elimina el contacto del servidor y de la lista local.
  Future<ApiResult> deleteContact(String id) async {
    try {
      final response = await _client
          .delete(
            Uri.parse('$_url/contact/destroy/$id'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        contacts.removeWhere((contact) => contact['id'].toString() == id);
        notifyListeners();
        return const ApiResult(
          success: true,
          message: 'Contacto eliminado exitosamente',
        );
      }
      if (response.statusCode == 401) {
        await _clearSession();
        return const ApiResult(success: false, message: 'Tu sesión terminó');
      }
      return ApiResult(success: false, message: _generalError(response));
    } catch (_) {
      return const ApiResult(
        success: false,
        message: 'No hay conexión con el servidor',
      );
    }
  }

  // Solicita restaurar el contacto y lo agrega de nuevo si no estaba cargado.
  Future<ApiResult> restoreContact(Map<String, dynamic> contact) async {
    final id = contact['id'].toString();
    try {
      final response = await _client
          .post(Uri.parse('$_url/contact/$id/restore'), headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (!contacts.any((item) => item['id'].toString() == id)) {
          contacts.add(contact);
          _sortContacts();
          notifyListeners();
        }
        return const ApiResult(
          success: true,
          message: 'Contacto restaurado exitosamente',
        );
      }
      if (response.statusCode == 401) {
        await _clearSession();
        return const ApiResult(success: false, message: 'Tu sesión terminó');
      }
      return ApiResult(success: false, message: _generalError(response));
    } catch (_) {
      return const ApiResult(
        success: false,
        message: 'No hay conexión con el servidor',
      );
    }
  }

  // Cierra la sesión en el servidor y elimina siempre el token local.
  Future<void> logout() async {
    try {
      await _client
          .post(Uri.parse('$_url/auth/logout'), headers: _headers)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // El token local se elimina aunque falle la red.
    }
    await _clearSession();
  }

  // Comparte la misma estructura simple para crear y actualizar contactos.
  Future<ApiResult> _mutate({
    required String method,
    required String url,
    required Map<String, dynamic> fields,
    required String successMessage,
  }) async {
    isLoading = true;
    notifyListeners();
    try {
      final request = http.Request(method, Uri.parse(url))
        ..headers.addAll(_headers)
        ..body = jsonEncode(_apiFields(fields));
      final streamed = await _client.send(request).timeout(
        const Duration(seconds: 15),
      );
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final contact = _normalizeContact(
          Map<String, dynamic>.from(data['data'] as Map),
        );
        final index = contacts.indexWhere(
          (item) => item['id'].toString() == contact['id'].toString(),
        );
        if (index >= 0) {
          contacts[index] = contact;
        } else {
          contacts.add(contact);
        }
        _sortContacts();
        isLoading = false;
        notifyListeners();
        return ApiResult(success: true, message: successMessage);
      }
      if (response.statusCode == 401) {
        await _clearSession();
        isLoading = false;
        return const ApiResult(success: false, message: 'Tu sesión terminó');
      }
      if (response.statusCode == 422) {
        isLoading = false;
        notifyListeners();
        return ApiResult(
          success: false,
          message: _apiMessage(response),
          errors: _validationErrors(response),
        );
      }
      isLoading = false;
      notifyListeners();
      return ApiResult(success: false, message: _generalError(response));
    } catch (_) {
      isLoading = false;
      notifyListeners();
      return const ApiResult(
        success: false,
        message: 'No hay conexión con el servidor',
      );
    }
  }

  // Convierte los nombres que usa el formulario a los nombres de la API.
  Map<String, dynamic> _apiFields(Map<String, dynamic> fields) {
    final apiFields = Map<String, dynamic>.from(fields);
    if (apiFields.containsKey('number')) {
      apiFields['number_phone'] = apiFields.remove('number');
    }
    if (apiFields.containsKey('residence')) {
      apiFields['address'] = apiFields.remove('residence');
    }
    if (apiFields.containsKey('url')) {
      apiFields['avatar'] = apiFields.remove('url');
    }
    return apiFields;
  }

  // Mantiene los nombres esperados por las pantallas al recibir datos de la API.
  Map<String, dynamic> _normalizeContact(Map<String, dynamic> contact) {
    return {
      ...contact,
      'number': contact['number'] ?? contact['number_phone'],
      'residence': contact['residence'] ?? contact['address'],
      'url': contact['url'] ?? contact['avatar'],
    };
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _clearSession() async {
    _token = '';
    user = null;
    contacts = [];
    await _tokenStore.delete();
    notifyListeners();
  }

  void _sortContacts() {
    contacts.sort(
      (a, b) => (a['name']?.toString() ?? '').toLowerCase().compareTo(
        (b['name']?.toString() ?? '').toLowerCase(),
      ),
    );
  }

  Map<String, List<String>> _validationErrors(http.Response response) {
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final raw = data['errors'] as Map<String, dynamic>? ?? {};
      return raw.map(
        (key, value) => MapEntry(
          switch (key) {
            'number_phone' => 'number',
            'address' => 'residence',
            'avatar' => 'url',
            _ => key,
          },
          (value as List).map((item) => item.toString()).toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  String _apiMessage(http.Response response) {
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['message']?.toString() ?? _generalError(response);
    } catch (_) {
      return _generalError(response);
    }
  }

  String _generalError(http.Response response) {
    if (response.statusCode == 403) {
      return 'No tienes permiso para realizar esta acción';
    }
    if (response.statusCode == 404) {
      return 'Contacto no encontrado';
    }
    if (response.statusCode >= 500) {
      return 'Ocurrió un error en el servidor';
    }
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final message = data['message']?.toString();
      if (message != null && message.isNotEmpty) return message;
    } catch (_) {}
    return 'No fue posible completar la operación';
  }
}
