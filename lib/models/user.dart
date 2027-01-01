import '../core/api_config.dart';

class User {
  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.createdAt,
    this.avatarUrl,
  });

  final int id;
  final String username;
  final String email;
  final String? avatarUrl;
  final DateTime createdAt;

  String get name => username;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as int,
    username: json['username'] as String,
    email: json['email'] as String,
    avatarUrl: json['avatar_url'] == null
        ? null
        : ApiConfig.resolveImageUrl(json['avatar_url'] as String),
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'email': email,
    'avatar_url': avatarUrl,
    'created_at': createdAt.toIso8601String(),
  };
}
