import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api_config.dart';
import 'auth_service.dart';

class GraphQLService {
  GraphQLService(this._auth, {http.Client? client})
    : _client = client ?? http.Client();

  final AuthService _auth;
  final http.Client _client;

  Future<Map<String, dynamic>> execute(
    String query, {
    Map<String, dynamic> variables = const {},
  }) async {
    final response = await _client.post(
      Uri.parse(ApiConfig.graphqlUrl),
      headers: {
        ..._auth.authorizationHeaders,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'query': query, 'variables': variables}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('GraphQL request failed (${response.statusCode}).');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final errors = payload['errors'] as List<dynamic>?;
    if (errors != null && errors.isNotEmpty) {
      final firstError = errors.first as Map<String, dynamic>;
      throw ApiException(
        firstError['message'] as String? ?? 'GraphQL request failed.',
      );
    }
    return payload['data'] as Map<String, dynamic>? ?? const {};
  }
}
