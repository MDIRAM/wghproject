import 'package:flutter/material.dart';

import '../services/article_service.dart';
import '../services/auth_service.dart';
import 'article_screen.dart';

class ReviewArticleScreen extends StatelessWidget {
  const ReviewArticleScreen({
    super.key,
    required this.articleId,
    required this.articleService,
    required this.authService,
    required this.onRequireLogin,
    required this.onOpenArticle,
  });

  final int articleId;
  final ArticleService articleService;
  final AuthService authService;
  final Future<void> Function() onRequireLogin;
  final ValueChanged<int> onOpenArticle;

  @override
  Widget build(BuildContext context) => ArticleScreen(
    articleId: articleId,
    articleService: articleService,
    authService: authService,
    onRequireLogin: onRequireLogin,
    onOpenArticle: onOpenArticle,
  );
}
