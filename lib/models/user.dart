class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.authProvider,
    required this.isAdmin,
    required this.createdAt,
    this.avatarUrl,
  });

  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  final String authProvider;
  final bool isAdmin;
  final DateTime createdAt;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
    avatarUrl: json['avatar_url'] as String?,
    authProvider: json['auth_provider'] as String,
    isAdmin: json['is_admin'] as bool,
    createdAt: DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar_url': avatarUrl,
    'auth_provider': authProvider,
    'is_admin': isAdmin,
    'created_at': createdAt.toIso8601String(),
  };
}
