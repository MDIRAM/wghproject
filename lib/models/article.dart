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
    required this.type,
    required this.gameTitle,
    required this.categoryLabel,
    required this.title,
    required this.coverImage,
    required this.authorName,
    required this.content,
    required this.nextArticleId,
    required this.createdAt,
    required this.updatedAt,
    required this.isBookmarked,
    this.subtitle,
    this.calloutText,
    this.reviewScore,
    this.verdictLabel,
    this.verdictSummary,
    this.platformTag,
    this.nextArticle,
    this.commentCount,
  });

  final int id;
  final String type;
  final String gameTitle;
  final String categoryLabel;
  final String title;
  final String? subtitle;
  final String coverImage;
  final String authorName;
  final String? calloutText;
  final String content;
  final int? reviewScore;
  final String? verdictLabel;
  final String? verdictSummary;
  final String? platformTag;
  final int? nextArticleId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isBookmarked;
  final NextArticle? nextArticle;
  final int? commentCount;

  factory Article.fromJson(Map<String, dynamic> json) => Article(
    id: json['id'] as int,
    type: json['type'] as String,
    gameTitle: json['game_title'] as String,
    categoryLabel: json['category_label'] as String,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String?,
    coverImage: json['cover_image'] as String,
    authorName: json['author_name'] as String,
    calloutText: json['callout_text'] as String?,
    content: json['content'] as String,
    reviewScore: json['review_score'] as int?,
    verdictLabel: json['verdict_label'] as String?,
    verdictSummary: json['verdict_summary'] as String?,
    platformTag: json['platform_tag'] as String?,
    nextArticleId: json['next_article_id'] as int?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
    isBookmarked: json['is_bookmarked'] as bool? ?? false,
    nextArticle: json['next_article'] == null
        ? null
        : NextArticle.fromJson(json['next_article'] as Map<String, dynamic>),
    commentCount: json['comment_count'] as int?,
  );
}
