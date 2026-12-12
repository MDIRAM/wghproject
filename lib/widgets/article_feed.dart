import 'package:flutter/material.dart';

import '../models/article.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import 'article_card.dart';

class ArticleFeed extends StatefulWidget {
  const ArticleFeed({
    super.key,
    required this.service,
    required this.onOpenArticle,
    this.type,
    this.types,
    this.search,
    this.emptyMessage = 'Belum ada artikel.',
  });

  final ArticleService service;
  final ValueChanged<Article> onOpenArticle;
  final String? type;
  final List<String>? types;
  final String? search;
  final String emptyMessage;

  @override
  State<ArticleFeed> createState() => _ArticleFeedState();
}

class _ArticleFeedState extends State<ArticleFeed> {
  late Future<List<Article>> _articles;

  @override
  void initState() {
    super.initState();
    _articles = _load();
  }

  @override
  void didUpdateWidget(covariant ArticleFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type ||
        oldWidget.search != widget.search ||
        !_sameTypes(oldWidget.types, widget.types)) {
      _articles = _load();
    }
  }

  bool _sameTypes(List<String>? a, List<String>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return a == b;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<List<Article>> _load() async {
    final types = widget.types;
    if (types != null && types.isNotEmpty) {
      final results = await Future.wait(
        types.map(
          (type) => widget.service.getArticles(type: type, search: widget.search),
        ),
      );
      final merged = <int, Article>{};
      for (final list in results) {
        for (final article in list) {
          merged[article.id] = article;
        }
      }
      final articles = merged.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return articles;
    }
    return widget.service.getArticles(type: widget.type, search: widget.search);
  }

  Future<void> _refresh() async {
    final request = _load();
    setState(() {
      _articles = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder displays the request error in the feed.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Article>>(
      future: _articles,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final articles = snapshot.data;
        if (snapshot.hasError || articles == null) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(28),
              children: [
                const SizedBox(height: 48),
                Icon(
                  Icons.cloud_off_outlined,
                  color: AppTheme.mutedFor(context),
                ),
                const SizedBox(height: 12),
                Text(
                  'Artikel tidak dapat dimuat.\n${snapshot.error ?? ''}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.mutedFor(context)),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _articles = _load();
                    });
                  },
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              if (articles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 50),
                  child: Text(
                    widget.emptyMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.mutedFor(context)),
                  ),
                ),
              for (final article in articles) ...[
                ArticleCard(
                  article: article,
                  onTap: () => widget.onOpenArticle(article),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        );
      },
    );
  }
}
