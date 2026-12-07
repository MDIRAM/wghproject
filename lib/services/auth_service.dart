import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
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

  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    accessToken = preferences.getString(_tokenKey);
    final userJson = preferences.getString(_userKey);
    if (userJson != null) {
      currentUser = User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
    }
  }

  Future<User> loginDemo() async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/demo'),
    );
    return _saveAuthResponse(response);
  }

  Future<User?> loginWithGoogle() async {
    if (!_supportsGoogleSignIn) {
      throw const ApiException(
        'Google Sign-In tidak tersedia pada platform ini.',
      );
    }
    final account = await GoogleSignIn(scopes: const ['email']).signIn();
    if (account == null) return null;
    final idToken = (await account.authentication).idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const ApiException('Google Sign-In tidak menghasilkan ID token.');
    }
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/google'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'id_token': idToken}),
    );
    return _saveAuthResponse(response);
  }

  Future<User> fetchCurrentUser() async {
    final token = accessToken;
    if (token == null) throw const ApiException('Anda belum login.');
    final response = await _client.get(
      Uri.parse('${ApiConfig.baseUrl}/auth/me'),
      headers: authorizationHeaders,
    );
    _checkResponse(response);
    final user = User.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
    currentUser = user;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_userKey, jsonEncode(user.toJson()));
    return user;
  }

  Future<void> logout() async {
    final shouldSignOutGoogle =
        currentUser?.authProvider == 'google' && _supportsGoogleSignIn;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_userKey);
    accessToken = null;
    currentUser = null;
    if (shouldSignOutGoogle) {
      await GoogleSignIn(scopes: const ['email']).signOut();
    }
  }

  bool get _supportsGoogleSignIn =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  Map<String, String> get authorizationHeaders =>
      accessToken == null ? const {} : {'Authorization': 'Bearer $accessToken'};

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
    throw ApiException(_errorMessage(response));
  }

  String _errorMessage(http.Response response) {
    try {
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final detail = payload['detail'];
      if (detail is String) return detail;
    } on FormatException {
      // Fall through to the status-based message for non-JSON responses.
    }
    return 'Permintaan gagal (${response.statusCode}).';
  }
}

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
