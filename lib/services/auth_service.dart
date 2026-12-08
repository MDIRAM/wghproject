import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_config.dart';
import '../models/user.dart';

class AuthService {
  AuthService({http.Client? client}) : _client = client ?? http.Client();

  static const _tokenKey = 'access_token';
  static const _userKey = 'current_user';

  final http.Client _client;
  String? accessToken;
  User? currentUser;

  bool get isAuthenticated => accessToken != null && currentUser != null;

  Map<String, String> get authorizationHeaders =>
      accessToken == null ? const {} : {'Authorization': 'Bearer $accessToken'};

  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    accessToken = preferences.getString(_tokenKey);
    final userJson = preferences.getString(_userKey);
    if (userJson != null) {
      try {
        currentUser = User.fromJson(
          jsonDecode(userJson) as Map<String, dynamic>,
        );
      } on FormatException {
        await preferences.remove(_tokenKey);
        await preferences.remove(_userKey);
        accessToken = null;
        currentUser = null;
      } on TypeError {
        await preferences.remove(_tokenKey);
        await preferences.remove(_userKey);
        accessToken = null;
        currentUser = null;
      }
    }
  }

  Future<User> login(String username, String password) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.restApiUrl}/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    return _saveAuthResponse(response);
  }

  Future<User> loginDemo() async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.restApiUrl}/auth/demo-login'),
    );
    return _saveAuthResponse(response);
  }

  Future<void> logout() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_userKey);
    accessToken = null;
    currentUser = null;
  }

  Future<User> _saveAuthResponse(http.Response response) async {
    _checkResponse(response);
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final token = payload['access_token'] as String;
    final user = User.fromJson(payload['user'] as Map<String, dynamic>);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    await preferences.setString(_userKey, jsonEncode(user.toJson()));
    accessToken = token;
    currentUser = user;
    return user;
  }

  void _checkResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    var message = 'Permintaan gagal (${response.statusCode}).';
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map<String, dynamic> && payload['detail'] is String) {
        message = payload['detail'] as String;
      }
    } on FormatException {
      // Keep the HTTP status message for a non-JSON response.
    }
    throw ApiException(message);
  }
}

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
