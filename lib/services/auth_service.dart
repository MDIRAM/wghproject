import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_config.dart';
import '../models/user.dart';

class AuthService extends ChangeNotifier {
  AuthService({http.Client? client}) : _client = client ?? http.Client();

  static const _tokenKey = 'access_token';
  static const _userKey = 'current_user';
  static const _authVersionKey = 'auth_version';
  static const _authVersion = 2;
  static Future<void>? _googleInitialization;

  final http.Client _client;
  String? accessToken;
  User? currentUser;

  bool get isAuthenticated => accessToken != null && currentUser != null;

  Map<String, String> get authorizationHeaders =>
      accessToken == null ? const {} : {'Authorization': 'Bearer $accessToken'};

  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getInt(_authVersionKey) != _authVersion) {
      await preferences.remove(_tokenKey);
      await preferences.remove(_userKey);
      await preferences.setInt(_authVersionKey, _authVersion);
    }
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

  Future<User> signInWithGoogle() async {
    final serverClientId = await _resolveGoogleServerClientId();
    final googleSignIn = GoogleSignIn.instance;
    try {
      await (_googleInitialization ??= googleSignIn.initialize(
        serverClientId: serverClientId,
      ));
    } catch (_) {
      _googleInitialization = null;
      rethrow;
    }
    if (!googleSignIn.supportsAuthenticate()) {
      throw const ApiException(
        'Google Sign-In tidak tersedia di platform ini.',
      );
    }

    GoogleSignInAccount? account;
    try {
      account = await googleSignIn.attemptLightweightAuthentication();
    } on GoogleSignInException {
      // Lightweight (GetGoogleIdOption) can fail on some API 34/GMS combos;
      // fall back to explicit authenticate() button flow.
    }
    account ??= await googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const ApiException('Google tidak memberikan ID token.');
    }
    return loginWithGoogleIdToken(idToken);
  }

  Future<String> _resolveGoogleServerClientId() async {
    final configuredClientId = ApiConfig.googleServerClientId.trim();
    if (configuredClientId.isNotEmpty) return configuredClientId;

    final response = await _client.get(
      Uri.parse('${ApiConfig.restApiUrl}/auth/google-config'),
    );
    _checkResponse(response);
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final clientId = payload['server_client_id'];
    if (clientId is! String || clientId.trim().isEmpty) {
      throw const ApiException(
        'Server tidak memberikan konfigurasi Google Sign-In yang valid.',
      );
    }
    return clientId.trim();
  }

  Future<User> loginWithGoogleIdToken(String idToken) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.restApiUrl}/auth/google'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'id_token': idToken}),
    );
    return _saveAuthResponse(response);
  }

  Future<void> applyProfile(Map<String, dynamic> profile) async {
    final preferences = await SharedPreferences.getInstance();
    final user = currentUser;
    if (user == null || user.id != profile['id']) {
      throw const ApiException('Sesi berubah. Silakan masuk lagi.');
    }
    final updated = User.fromJson({
      ...user.toJson(),
      'username': profile['username'],
      'avatar_url': profile['avatarUrl'],
    });
    currentUser = updated;
    notifyListeners();
    await preferences.setString(_userKey, jsonEncode(updated.toJson()));
  }

  Future<void> logout() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_userKey);
    accessToken = null;
    currentUser = null;
    notifyListeners();
    if (_googleInitialization != null) {
      await GoogleSignIn.instance.signOut();
    }
  }

  Future<void> invalidateSession() async {
    if (accessToken == null && currentUser == null) return;

    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await preferences.remove(_userKey);
    accessToken = null;
    currentUser = null;
    notifyListeners();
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
    notifyListeners();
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
