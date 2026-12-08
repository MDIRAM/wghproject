import 'package:flutter/material.dart';

import '../models/article.dart';
import '../models/comment.dart';
import '../services/article_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class CommentsScreen extends StatefulWidget {
  const CommentsScreen({
    super.key,
    required this.articleId,
    required this.articleService,
    required this.authService,
    required this.onRequireLogin,
  });

  final int articleId;
  final ArticleService articleService;
  final AuthService authService;
  final Future<void> Function() onRequireLogin;

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  late Future<Article> _article;
  late Future<List<Comment>> _comments;
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reload() {
    _article = widget.articleService.getArticleDetail(widget.articleId);
    _comments = widget.articleService.getComments(widget.articleId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: SafeArea(
      child: Column(
        children: [
          SizedBox(
            height: 62,
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Back',
                  icon: Icon(Icons.arrow_back, color: AppTheme.inkFor(context)),
                ),
                Text(
                  'Comments',
                  style: TextStyle(
                    color: AppTheme.inkFor(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppTheme.borderFor(context)),
          Expanded(
            child: FutureBuilder<Article>(
              future: _article,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Artikel gagal dimuat: ${snapshot.error}'),
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                }
                return _buildConversation(snapshot.data!);
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildConversation(Article article) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 27, 24, 24),
    children: [
      Text(
        '${article.gameTitle} · ${article.type.toUpperCase()}',
        style: TextStyle(
          color: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkBlue
              : AppTheme.blue,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        article.title,
        style: TextStyle(
          color: AppTheme.inkFor(context),
          fontSize: 23,
          height: 1.2,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 20),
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
        Column(
          children: [
            TextField(
              key: const Key('commentField'),
              controller: _controller,
              minLines: 3,
              maxLines: 5,
              maxLength: 5000,
              decoration: const InputDecoration(hintText: 'Write a comment...'),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('postComment'),
                onPressed: _sending ? null : () => _postComment(),
                child: Text(_sending ? 'Mengirim...' : 'Post Comment'),
              ),
            ),
          ],
        ),
      const SizedBox(height: 25),
      Text(
        'Conversation',
        style: TextStyle(
          color: AppTheme.inkFor(context),
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<Comment>>(
        future: _comments,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Text('Komentar gagal dimuat: ${snapshot.error}');
          }
          if (snapshot.data!.isEmpty) return const Text('Belum ada komentar.');
          return Column(
            children: [
              for (final comment in snapshot.data!) _CommentTile(comment),
            ],
          );
        },
      ),
    ],
  );

  Future<void> _postComment() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.articleService.postComment(widget.articleId, body);
      _controller.clear();
      if (mounted) {
        setState(() {
          _comments = widget.articleService.getComments(widget.articleId);
          _article = widget.articleService.getArticleDetail(widget.articleId);
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile(this.comment);

  final Comment comment;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(child: Text(comment.userInitials)),
    title: Text(comment.userName),
    subtitle: Text(comment.body),
  );
}
