class Comment {
  const Comment({
    required this.id,
    required this.articleId,
    required this.userId,
    required this.userName,
    required this.userInitials,
    required this.body,
    required this.createdAt,
    this.avatarUrl,
  });

  final int id;
  final int articleId;
  final int userId;
  final String userName;
  final String userInitials;
  final String? avatarUrl;
  final String body;
  final DateTime createdAt;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: json['id'] as int,
    articleId: json['article_id'] as int,
    userId: json['user_id'] as int,
    userName: json['user_name'] as String,
    userInitials: json['user_initials'] as String,
    avatarUrl: json['avatar_url'] as String?,
    body: json['body'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}
