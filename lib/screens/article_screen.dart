import 'package:flutter/material.dart';

import '../core/api_config.dart';
import '../models/article.dart';
import '../models/comment.dart';
import '../services/article_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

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
  Future<List<Comment>>? _comments;
  final _commentController = TextEditingController();
  bool _bookmarkBusy = false;
  bool _commentBusy = false;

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

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _loadArticle() {
    _article = widget.articleService.getArticleDetail(widget.articleId);
    _comments = widget.articleService.getComments(widget.articleId);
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
          '${article.gameTitle} / ${article.categoryLabel}',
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
        if (article.subtitle?.isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          Text(
            article.subtitle!,
            style: TextStyle(
              color: AppTheme.mutedFor(context),
              fontSize: 16,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Oleh ${article.authorName}',
          style: TextStyle(
            color: AppTheme.inkFor(context),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Diperbarui ${article.updatedAt.toLocal().toString().substring(0, 10)}',
          style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 12),
        ),
        if (article.platformTag?.isNotEmpty ?? false) ...[
          const SizedBox(height: 5),
          Text(
            article.platformTag!,
            style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 11),
          ),
        ],
        const SizedBox(height: 24),
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Image.network(
            ApiConfig.resolveImageUrl(article.coverImage),
            height: 194,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Image.asset(
              isReview
                  ? 'assets/images/sekiro_review.png'
                  : 'assets/images/elden_ring_article.png',
              height: 194,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          article.gameTitle,
          style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 11),
        ),
        if (isReview) ...[
          const SizedBox(height: 22),
          _ReviewVerdict(article: article),
        ],
        if (!isReview && (article.calloutText?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 22),
          _Callout(text: article.calloutText!),
        ],
        const SizedBox(height: 22),
        ..._contentWidgets(article.content),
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
        Divider(color: AppTheme.borderFor(context)),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              'Conversation',
              style: TextStyle(
                color: AppTheme.inkFor(context),
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '${article.commentCount ?? 0} comments',
              style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (widget.authService.currentUser == null)
          OutlinedButton.icon(
            onPressed: () async {
              await widget.onRequireLogin();
              if (mounted) setState(() {});
            },
            icon: const Icon(Icons.lock_outline),
            label: const Text('Login untuk menulis komentar'),
          )
        else
          _CommentComposer(
            controller: _commentController,
            busy: _commentBusy,
            onPost: () => _postComment(article.id),
          ),
        const SizedBox(height: 14),
        _CommentList(
          future: _comments!,
          onRetry: () => setState(
            () => _comments = widget.articleService.getComments(article.id),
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

  Future<void> _postComment(int articleId) async {
    final body = _commentController.text.trim();
    if (body.isEmpty) return;
    setState(() => _commentBusy = true);
    try {
      await widget.articleService.postComment(articleId, body);
      _commentController.clear();
      if (mounted) {
        setState(() {
          _comments = widget.articleService.getComments(articleId);
          _article = widget.articleService.getArticleDetail(articleId);
        });
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _commentBusy = false);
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
  });

  final Future<Article> future;
  final bool busy;
  final ValueChanged<Article> onToggleBookmark;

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
            if (article == null) return const SizedBox(width: 48);
            return IconButton(
              key: const Key('bookmarkButton'),
              onPressed: busy ? null : () => onToggleBookmark(article),
              tooltip: article.isBookmarked
                  ? 'Remove bookmark'
                  : 'Save bookmark',
              icon: Icon(
                article.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                color: article.isBookmarked
                    ? (Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.darkBlue
                          : AppTheme.blue)
                    : AppTheme.inkFor(context),
              ),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 17, 20, 19),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF21314F) : const Color(0xFFEDF3FF),
        border: Border(
          top: BorderSide(
            color: dark ? AppTheme.darkBlue : AppTheme.blue,
            width: 3,
          ),
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            article.verdictLabel ?? 'WGH REVIEW',
            style: TextStyle(
              color: AppTheme.inkFor(context),
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (article.reviewScore != null)
            Text(
              '${article.reviewScore}',
              style: TextStyle(
                color: dark ? AppTheme.darkBlue : AppTheme.blue,
                fontSize: 68,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (article.verdictSummary?.isNotEmpty ?? false) ...[
            const SizedBox(height: 10),
            Text(
              article.verdictSummary!,
              style: TextStyle(
                color: AppTheme.inkFor(context),
                fontSize: 14,
                height: 1.55,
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

class _CommentComposer extends StatelessWidget {
  const _CommentComposer({
    required this.controller,
    required this.busy,
    required this.onPost,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        key: const Key('commentField'),
        controller: controller,
        minLines: 3,
        maxLines: 5,
        maxLength: 5000,
        decoration: InputDecoration(
          hintText: 'Write a comment...',
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkRaised
              : const Color(0xFFF3F5F8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: AppTheme.borderFor(context)),
          ),
        ),
      ),
      SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          key: const Key('postComment'),
          onPressed: busy ? null : onPost,
          child: Text(busy ? 'Mengirim...' : 'Post Comment'),
        ),
      ),
    ],
  );
}

class _CommentList extends StatelessWidget {
  const _CommentList({required this.future, required this.onRetry});

  final Future<List<Comment>> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Comment>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(18),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return TextButton(
          onPressed: onRetry,
          child: Text(
            'Komentar gagal dimuat. Coba lagi. ${snapshot.error ?? ''}',
          ),
        );
      }
      if (snapshot.data!.isEmpty) {
        return Text(
          'Belum ada komentar.',
          style: TextStyle(color: AppTheme.mutedFor(context)),
        );
      }
      return Column(
        children: [
          for (final comment in snapshot.data!) _CommentItem(comment: comment),
        ],
      );
    },
  );
}

class _CommentItem extends StatelessWidget {
  const _CommentItem({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppTheme.borderFor(context))),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundImage: comment.avatarUrl == null
              ? null
              : NetworkImage(comment.avatarUrl!),
          child: comment.avatarUrl == null ? Text(comment.userInitials) : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                comment.userName,
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                comment.body,
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                comment.createdAt.toLocal().toString().substring(0, 16),
                style: TextStyle(
                  color: AppTheme.mutedFor(context),
                  fontSize: 10,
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
