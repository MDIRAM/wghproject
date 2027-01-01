import '../core/api_config.dart';

class Comment {
  const Comment({
    required this.id,
    required this.articleId,
    required this.userId,
    required this.username,
    required this.userInitials,
    required this.body,
    required this.createdAt,
    this.avatarUrl,
    this.parentId,
  });

  final int id;
  final int? parentId;
  final int articleId;
  final int userId;
  final String username;
  final String userInitials;
  final String? avatarUrl;
  final String body;
  final DateTime createdAt;

  String get userName => username;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: json['id'] as int,
    parentId: json['parentId'] as int?,
    articleId: json['articleId'] as int,
    userId: json['userId'] as int,
    username: json['username'] as String,
    userInitials: json['userInitials'] as String,
    avatarUrl: json['avatarUrl'] == null
        ? null
        : ApiConfig.resolveImageUrl(json['avatarUrl'] as String),
    body: json['body'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
