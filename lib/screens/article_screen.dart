import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_config.dart';
import '../models/article.dart';
import '../services/article_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'comments_screen.dart';

class ArticleScreen extends StatefulWidget {
  const ArticleScreen({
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
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  late Future<Article> _article;
  bool _bookmarkBusy = false;

  @override
  void initState() {
    super.initState();
    _loadArticle();
  }

  @override
  void didUpdateWidget(covariant ArticleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.articleId != widget.articleId) _loadArticle();
  }

  void _loadArticle() {
    _article = widget.articleService.getArticleDetail(widget.articleId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: SafeArea(
      child: Column(
        children: [
          _ArticleHeader(
            future: _article,
            busy: _bookmarkBusy,
            onToggleBookmark: _toggleBookmark,
            onShare: _shareArticle,
          ),
          Divider(height: 1, color: AppTheme.borderFor(context)),
          Expanded(
            child: FutureBuilder<Article>(
              future: _article,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return _LoadError(
                    message:
                        'Artikel tidak dapat dimuat.\n${snapshot.error ?? ''}',
                    onRetry: () => setState(_loadArticle),
                  );
                }
                return _buildDetail(snapshot.data!);
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildDetail(Article article) {
    final isReview = article.type == 'review';
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 28),
      children: [
        Text(
          '${article.gameTitle} / ${article.type == 'review' ? 'REVIEW' : 'NEWS'}',
          style: _eyebrowStyle(context),
        ),
        const SizedBox(height: 13),
        Text(
          article.title,
          style: TextStyle(
            color: AppTheme.inkFor(context),
            fontSize: 30,
            height: 1.12,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
        ),
        if (article.summary.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            article.summary,
            style: TextStyle(
              color: AppTheme.mutedFor(context),
              fontSize: 16,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Diterbitkan ${article.createdAt.toLocal().toString().substring(0, 10)}',
          style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 12),
        ),
        const SizedBox(height: 24),
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Image.network(
            ApiConfig.resolveImageUrl(article.coverImageUrl),
            width: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Image.asset(
              isReview
                  ? 'assets/images/sekiro_review.png'
                  : 'assets/images/elden_ring_article.png',
              width: double.infinity,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          article.gameTitle,
          style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 11),
        ),
        if (!isReview && (article.calloutTip?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 22),
          _Callout(text: article.calloutTip!),
        ],
        const SizedBox(height: 22),
        ..._contentWidgets(article.content),
        if (isReview) ...[
          const SizedBox(height: 14),
          _ReviewVerdict(article: article),
        ],
        if (article.nextArticle != null) ...[
          const SizedBox(height: 22),
          Divider(color: AppTheme.borderFor(context)),
          const SizedBox(height: 10),
          Text('UP NEXT', style: _eyebrowStyle(context)),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('nextArticle'),
            onPressed: () => widget.onOpenArticle(article.nextArticle!.id),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.inkFor(context),
              alignment: Alignment.centerLeft,
              minimumSize: const Size.fromHeight(54),
              side: BorderSide(color: AppTheme.borderFor(context)),
            ),
            child: Row(
              children: [
                Expanded(child: Text(article.nextArticle!.title)),
                const Icon(Icons.arrow_forward),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton.icon(
            key: const Key('showComments'),
            onPressed: () => _openComments(article),
            icon: const Icon(Icons.forum_outlined),
            label: Text('Show Comments (${article.comments.length})'),
          ),
        ),
      ],
    );
  }

  List<Widget> _contentWidgets(String content) {
    final widgets = <Widget>[];
    final paragraph = <String>[];
    void flushParagraph() {
      if (paragraph.isEmpty) return;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 17),
          child: Text(
            paragraph.join(' ').trim(),
            style: TextStyle(
              color: AppTheme.inkFor(context),
              fontSize: 16,
              height: 1.7,
            ),
          ),
        ),
      );
      paragraph.clear();
    }

    for (final line in content.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flushParagraph();
      } else if (trimmed.startsWith('## ')) {
        flushParagraph();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 13, top: 5),
            child: Text(
              trimmed.substring(3),
              style: TextStyle(
                color: AppTheme.inkFor(context),
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
      } else {
        paragraph.add(trimmed);
      }
    }
    flushParagraph();
    return widgets;
  }

  Future<void> _toggleBookmark(Article article) async {
    if (widget.authService.currentUser == null) {
      await widget.onRequireLogin();
      if (mounted && widget.authService.currentUser != null) {
        await _toggleBookmark(article);
      }
      return;
    }
    setState(() => _bookmarkBusy = true);
    try {
      await widget.articleService.toggleBookmark(article.id);
      if (mounted) setState(_loadArticle);
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _bookmarkBusy = false);
    }
  }

  Future<void> _openComments(Article article) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CommentsScreen(
          articleId: article.id,
          articleService: widget.articleService,
          authService: widget.authService,
          onRequireLogin: widget.onRequireLogin,
        ),
      ),
    );
    if (mounted) setState(_loadArticle);
  }

  Future<void> _shareArticle(Article article) async {
    final typeLabel = article.type.toUpperCase();
    final trimmedSummary = article.summary.trim();
    final trimmedContent = article.content.trim();
    final summary = trimmedSummary.isNotEmpty
        ? trimmedSummary
        : (trimmedContent.length > 150
            ? '${trimmedContent.substring(0, 150)}...'
            : trimmedContent);
    final header = '[$typeLabel] ${article.gameTitle}\n${article.title}';
    final text = [
      header,
      if (summary.isNotEmpty) summary,
      '— Dibagikan dari WGH Entertainment',
    ].join('\n\n');
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: article.title),
      );
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error.toString())));
  }
}

class _ArticleHeader extends StatelessWidget {
  const _ArticleHeader({
    required this.future,
    required this.busy,
    required this.onToggleBookmark,
    required this.onShare,
  });

  final Future<Article> future;
  final bool busy;
  final ValueChanged<Article> onToggleBookmark;
  final Future<void> Function(Article) onShare;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 62,
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: AppTheme.inkFor(context)),
        ),
        Text(
          'WGH',
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.darkBlue
                : AppTheme.blue,
            fontSize: 26,
            fontWeight: FontWeight.w900,
            letterSpacing: -1,
          ),
        ),
        const Spacer(),
        FutureBuilder<Article>(
          future: future,
          builder: (context, snapshot) {
            final article = snapshot.data;
            if (article == null) return const SizedBox(width: 96);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const Key('bookmarkButton'),
                  onPressed: busy ? null : () => onToggleBookmark(article),
                  tooltip: article.isBookmarked
                      ? 'Remove bookmark'
                      : 'Save bookmark',
                  icon: Icon(
                    article.isBookmarked
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    color: article.isBookmarked
                        ? (Theme.of(context).brightness == Brightness.dark
                              ? AppTheme.darkBlue
                              : AppTheme.blue)
                        : AppTheme.inkFor(context),
                  ),
                ),
                IconButton(
                  key: const Key('shareButton'),
                  onPressed: () => onShare(article),
                  tooltip: 'Share article',
                  icon: Icon(
                    Icons.ios_share_outlined,
                    color: AppTheme.inkFor(context),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(width: 8),
      ],
    ),
  );
}

class _ReviewVerdict extends StatelessWidget {
  const _ReviewVerdict({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.darkBlue : AppTheme.blue;
    final verdict = article.verdict?.trim() ?? '';
    final separatorIndex = verdict.indexOf('—');
    final verdictLabel = separatorIndex > 0
        ? verdict.substring(0, separatorIndex).trim()
        : null;
    final verdictDescription = separatorIndex > 0
        ? verdict.substring(separatorIndex + 1).trim()
        : verdict;
    final score = article.reviewScore;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkRaised : const Color(0xFFF0F4FF),
        border: Border.all(
          color: isDark ? AppTheme.darkBorder : const Color(0xFFD8E2FF),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WGH REVIEW',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Penilaian editorial',
                      style: TextStyle(
                        color: AppTheme.mutedFor(context),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (score != null) ...[
                Text(
                  score.toStringAsFixed(score % 1 == 0 ? 0 : 1),
                  style: TextStyle(
                    color: accent,
                    fontSize: 42,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.5,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 17),
                  child: Text(
                    '/10',
                    style: TextStyle(
                      color: AppTheme.mutedFor(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (score != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (score / 10).clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                color: accent,
                backgroundColor: AppTheme.borderFor(context),
              ),
            ),
          ],
          if (verdict.isNotEmpty) ...[
            const SizedBox(height: 18),
            Divider(color: AppTheme.borderFor(context), height: 1),
            const SizedBox(height: 16),
            if (verdictLabel != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  verdictLabel.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              verdictDescription,
              style: TextStyle(
                color: AppTheme.inkFor(context),
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? AppTheme.darkRaised
          : const Color(0xFFEDF3FF),
      border: Border(
        left: BorderSide(
          color: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkBlue
              : AppTheme.blue,
          width: 3,
        ),
      ),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.lightbulb_outline,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkBlue
              : AppTheme.blue,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tips',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.darkBlue
                      : AppTheme.blue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                text,
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

TextStyle _eyebrowStyle(BuildContext context) => TextStyle(
  color: Theme.of(context).brightness == Brightness.dark
      ? AppTheme.darkBlue
      : AppTheme.blue,
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 0.8,
);
