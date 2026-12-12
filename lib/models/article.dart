import 'comment.dart';

class NextArticle {
  const NextArticle({required this.id, required this.title});

  final int id;
  final String title;

  factory NextArticle.fromJson(Map<String, dynamic> json) =>
      NextArticle(id: json['id'] as int, title: json['title'] as String);
}

class Article {
  const Article({
    required this.id,
    required this.title,
    required this.slug,
    required this.type,
    required this.section,
    required this.gameTitle,
    required this.summary,
    required this.content,
    required this.coverImageUrl,
    required this.createdAt,
    required this.isBookmarked,
    this.calloutTip,
    this.reviewScore,
    this.verdict,
    this.nextArticleId,
    this.nextArticle,
    this.comments = const [],
  });

  final int id;
  final String title;
  final String slug;
  final String type;
  final String section;
  final String gameTitle;
  final String summary;
  final String content;
  final String coverImageUrl;
  final String? calloutTip;
  final double? reviewScore;
  final String? verdict;
  final int? nextArticleId;
  final DateTime createdAt;
  final bool isBookmarked;
  final NextArticle? nextArticle;
  final List<Comment> comments;

  factory Article.fromJson(Map<String, dynamic> json) => Article(
    id: json['id'] as int,
    title: json['title'] as String,
    slug: json['slug'] as String,
    type: json['type'] as String,
    section: json['section'] as String? ?? 'games',
    gameTitle: json['gameTitle'] as String,
    summary: json['summary'] as String,
    content: json['content'] as String,
    coverImageUrl: json['coverImageUrl'] as String,
    calloutTip: json['calloutTip'] as String?,
    reviewScore: (json['reviewScore'] as num?)?.toDouble(),
    verdict: json['verdict'] as String?,
    nextArticleId: json['nextArticleId'] as int?,
    createdAt: DateTime.parse(json['createdAt'] as String),
    isBookmarked: json['isBookmarked'] as bool? ?? false,
    nextArticle: json['nextArticle'] == null
        ? null
        : NextArticle.fromJson(json['nextArticle'] as Map<String, dynamic>),
    comments: (json['comments'] as List<dynamic>? ?? const [])
        .map((item) => Comment.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}
