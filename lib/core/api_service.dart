import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dummy_data.dart';

class ApiException implements Exception {
  const ApiException(this.message, [this.statusCode = 0]);
  final String message;
  final int statusCode;
  @override String toString() => message;
}

class ApiService {
  ApiService._();
  static final instance = ApiService._();
  static const _storage = FlutterSecureStorage();
  static const _accessKey = 'primechoice_access_token';
  static const _refreshKey = 'primechoice_refresh_token';

  final String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://primechoice-api-gamma.vercel.app/api/v1',
  );
  String? _accessToken;
  String? _refreshToken;

  Future<AppUser> login(String identifier, String secret) async {
    final operator = RegExp(r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)+$').hasMatch(identifier);
    final endpoint = operator ? '/auth/pin-login/' : '/auth/token/';
    final payload = operator
        ? {'operator_id': identifier, 'pin': secret}
        : {'username': identifier, 'password': secret};
    final data = await _send('POST', endpoint, body: payload, authenticated: false) as Map<String, dynamic>;
    _accessToken = data['access']?.toString();
    _refreshToken = data['refresh']?.toString();
    if (_accessToken == null || _refreshToken == null) {
      throw const ApiException('The server returned an incomplete login response.');
    }
    await Future.wait([
      _storage.write(key: _accessKey, value: _accessToken),
      _storage.write(key: _refreshKey, value: _refreshToken),
    ]);
    return loadCurrentUser();
  }

  Future<bool> restoreSession() async {
    _accessToken = await _storage.read(key: _accessKey);
    _refreshToken = await _storage.read(key: _refreshKey);
    if (_accessToken == null) return false;
    try {
      await loadCurrentUser();
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  Future<AppUser> loadCurrentUser() async {
    final data = await _send('GET', '/auth/me/') as Map<String, dynamic>;
    final location = data['default_location'] as Map<String, dynamic>?;
    final roleName = data['role']?.toString() ?? 'CASHIER';
    final role = switch (roleName) {
      'ADMINISTRATOR' => UserRole.administrator,
      'MANAGER' || 'MANAGEMENT' => UserRole.manager,
      'WAREHOUSE_OFFICER' => UserRole.warehouseOfficer,
      _ => UserRole.cashier,
    };
    final user = AppUser(
      id: data['id']?.toString() ?? '',
      username: data['username']?.toString() ?? '',
      firstName: data['first_name']?.toString() ?? '',
      lastName: data['last_name']?.toString() ?? '',
      role: role,
      operatorId: data['operator_id']?.toString(),
      phone: data['phone']?.toString(),
      locationId: location?['id']?.toString(),
      locationName: location?['name']?.toString(),
      department: location?['department']?.toString(),
    );
    DummyData.currentUser = user;
    return user;
  }

  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  Future<dynamic> _send(String method, String path, {Map<String, dynamic>? body, bool authenticated = true}) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (authenticated && _accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };
    http.Response response;
    try {
      response = method == 'GET'
          ? await http.get(uri, headers: headers).timeout(const Duration(seconds: 25))
          : await http.post(uri, headers: headers, body: jsonEncode(body ?? const {})).timeout(const Duration(seconds: 25));
    } catch (_) {
      throw const ApiException('Cannot reach the Prime Choice server. Check your internet connection.');
    }
    dynamic decoded;
    try { decoded = response.body.isEmpty ? null : jsonDecode(response.body); } catch (_) { decoded = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'Request failed (${response.statusCode}).';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      } else if (decoded is Map) {
        message = decoded.entries
            .map((entry) => '${entry.key}: ${entry.value is List ? (entry.value as List).join(', ') : entry.value}')
            .join('\n');
      } else if (response.statusCode == 400 && response.body.toLowerCase().contains('<html')) {
        message = 'The server rejected its configured hostname. Deploy the latest backend update and try again.';
      }
      throw ApiException(message, response.statusCode);
    }
    return decoded;
  }
}
