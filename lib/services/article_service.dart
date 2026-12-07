import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api_config.dart';
import '../models/article.dart';
import '../models/comment.dart';
import 'auth_service.dart';

class ArticleService {
  ArticleService(this._auth, {http.Client? client})
    : _client = client ?? http.Client();

  final AuthService _auth;
  final http.Client _client;

  Future<List<Article>> getArticles({String? type, String? search}) async {
    final query = <String, String>{};
    if (type != null && type.isNotEmpty) query['type'] = type;
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final uri = Uri.parse('${ApiConfig.baseUrl}/articles')
        .replace(queryParameters: query.isEmpty ? null : query);
    final response = await _client.get(
      uri,
      headers: _auth.authorizationHeaders,
    );
    _checkResponse(response);
    return (jsonDecode(response.body) as List<dynamic>)
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Article> getArticleDetail(int id) async {
    final response = await _client.get(
      Uri.parse('${ApiConfig.baseUrl}/articles/$id'),
      headers: _auth.authorizationHeaders,
    );
    _checkResponse(response);
    return Article.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<bool> toggleBookmark(int articleId) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/bookmark'),
      headers: _auth.authorizationHeaders,
    );
    _checkResponse(response);
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    return payload['bookmarked'] as bool;
  }

  Future<List<Article>> getMyBookmarks() async {
    final response = await _client.get(
      Uri.parse('${ApiConfig.baseUrl}/me/bookmarks'),
      headers: _auth.authorizationHeaders,
    );
    _checkResponse(response);
    return (jsonDecode(response.body) as List<dynamic>)
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<Comment>> getComments(int articleId) async {
    final response = await _client.get(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/comments'),
      headers: _auth.authorizationHeaders,
    );
    _checkResponse(response);
    return (jsonDecode(response.body) as List<dynamic>)
        .map((item) => Comment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Comment> postComment(int articleId, String body) async {
    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}/articles/$articleId/comments'),
      headers: {
        ..._auth.authorizationHeaders,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'body': body}),
    );
    _checkResponse(response);
    return Comment.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  void _checkResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    try {
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final detail = payload['detail'];
      if (detail is String) throw ApiException(detail);
    } on FormatException {
      // Use the status-based message for non-JSON responses.
    }
    throw ApiException('Permintaan gagal (${response.statusCode}).');
  }
}
