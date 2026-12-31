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
  final _expanded = <int>{};
  final _composerKey = GlobalKey();
  Comment? _replyTarget;
  final _controller = TextEditingController();
  final _commentFocusNode = FocusNode();
  bool _sending = false;
  int? _deletingCommentId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _controller.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  void _reload() {
    _article = widget.articleService.getArticleDetail(widget.articleId);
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
                  'Komentar',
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

  Widget _buildConversation(Article article) {
    final comments = article.comments;
    final replies = <int, List<Comment>>{};
    for (final comment in comments) {
      final parent = comment.parentId;
      if (parent != null) (replies[parent] ??= []).add(comment);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
      children: [
        Text(
          '${article.gameTitle} · ${article.type.toUpperCase()}',
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.darkBlue
                : AppTheme.blue,
            fontSize: 11,
            letterSpacing: 0.7,
            fontWeight: FontWeight.w800,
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
        const SizedBox(height: 22),
        _buildComposer(),
        const SizedBox(height: 26),
        Row(
          children: [
            Text(
              'Percakapan',
              style: TextStyle(
                color: AppTheme.inkFor(context),
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.raisedFor(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderFor(context)),
              ),
              child: Text(
                '${comments.length} komentar',
                style: TextStyle(
                  color: AppTheme.mutedFor(context),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (comments.isEmpty)
          _buildEmptyState()
        else
          for (final root in comments.where(
            (comment) => comment.parentId == null,
          )) ...[
            _tile(root),
            if (replies[root.id] case final children?)
              Padding(
                padding: const EdgeInsets.only(left: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () => setState(() {
                        if (!_expanded.remove(root.id)) _expanded.add(root.id);
                      }),
                      icon: Icon(
                        _expanded.contains(root.id)
                            ? Icons.expand_less
                            : Icons.expand_more,
                      ),
                      label: Text(
                        _expanded.contains(root.id)
                            ? 'Sembunyikan balasan'
                            : 'Lihat ${children.length} balasan',
                      ),
                    ),
                    if (_expanded.contains(root.id))
                      for (final child in children) _tile(child),
                  ],
                ),
              ),
          ],
      ],
    );
  }

  Widget _tile(Comment comment) => _CommentTile(
    key: ValueKey('comment-${comment.id}'),
    comment: comment,
    isMine: comment.userId == widget.authService.currentUser?.id,
    isDeleting: _deletingCommentId == comment.id,
    onReply: () => _replyTo(comment),
    onDelete: () => _deleteComment(comment),
  );

  Widget _buildComposer() {
    final user = widget.authService.currentUser;
    return Container(
      key: _composerKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.raisedFor(context),
        border: Border.all(color: AppTheme.borderFor(context)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: user == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gabung dalam percakapan',
                  style: TextStyle(
                    color: AppTheme.inkFor(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Masuk untuk berbagi pendapat tentang artikel ini.',
                  style: TextStyle(color: AppTheme.mutedFor(context)),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    await widget.onRequireLogin();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.login),
                  label: const Text('Login untuk berkomentar'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _avatar(
                      initials: user.username.substring(0, 1).toUpperCase(),
                      imageUrl: user.avatarUrl,
                      radius: 18,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.username,
                            style: TextStyle(
                              color: AppTheme.inkFor(context),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _replyTarget == null
                                ? 'Bagikan pendapatmu'
                                : 'Membalas @${_replyTarget!.username}',
                            style: TextStyle(
                              color: AppTheme.mutedFor(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_replyTarget != null)
                      IconButton(
                        tooltip: 'Batal membalas',
                        icon: const Icon(Icons.close),
                        onPressed: _sending
                            ? null
                            : () => setState(() => _replyTarget = null),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  readOnly: _sending,
                  key: const Key('commentField'),
                  controller: _controller,
                  focusNode: _commentFocusNode,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 5000,
                  onChanged: (_) => setState(() {}),
                  buildCounter: (
                    context, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                  decoration: InputDecoration(
                    hintText: _replyTarget == null
                        ? 'Apa pendapatmu tentang artikel ini?'
                        : 'Tulis balasan...',
                    filled: true,
                    fillColor: Theme.of(context).scaffoldBackgroundColor,
                    contentPadding: const EdgeInsets.all(13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(
                        color: AppTheme.borderFor(context),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(
                        color: AppTheme.borderFor(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '${_controller.text.length}/5000',
                      style: TextStyle(
                        color: AppTheme.mutedFor(context),
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      key: const Key('postComment'),
                      onPressed: _sending || _controller.text.trim().isEmpty
                          ? null
                          : _postComment,
                      icon: Icon(
                        _sending ? Icons.hourglass_top : Icons.send_rounded,
                        size: 17,
                      ),
                      label: Text(
                        _sending
                            ? 'Mengirim...'
                            : _replyTarget == null
                            ? 'Kirim komentar'
                            : 'Kirim balasan',
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyState() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
    decoration: BoxDecoration(
      color: AppTheme.raisedFor(context),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.borderFor(context)),
    ),
    child: Column(
      children: [
        Icon(Icons.forum_outlined, size: 30, color: AppTheme.mutedFor(context)),
        const SizedBox(height: 10),
        Text(
          'Belum ada komentar',
          style: TextStyle(
            color: AppTheme.inkFor(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Jadilah yang pertama memulai percakapan.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 13),
        ),
      ],
    ),
  );

  Future<void> _postComment() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      final target = _replyTarget;
      final posted = await widget.articleService.postComment(
        widget.articleId,
        body,
        parentId: target?.id,
      );
      if (!mounted) return;
      _controller.clear();
      setState(() {
        if (posted.parentId != null) _expanded.add(posted.parentId!);
        _replyTarget = null;
        _reload();
      });
      _commentFocusNode.unfocus();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _replyTo(Comment comment) async {
    if (_sending) return;
    if (widget.authService.currentUser == null) {
      await widget.onRequireLogin();
      if (!mounted || widget.authService.currentUser == null) return;
    }
    setState(() => _replyTarget = comment);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _commentFocusNode.requestFocus();
      Scrollable.ensureVisible(_composerKey.currentContext!);
    });
  }

  Future<void> _deleteComment(Comment comment) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus komentar?'),
        content: const Text(
          'Komentar ini akan dihapus dan tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _deletingCommentId = comment.id);
    try {
      await widget.articleService.deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        if (_replyTarget?.id == comment.id) _replyTarget = null;
        _reload();
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Komentar dihapus.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _deletingCommentId = null);
    }
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    super.key,
    required this.comment,
    required this.isMine,
    required this.isDeleting,
    required this.onReply,
    required this.onDelete,
  });

  final Comment comment;
  final bool isMine;
  final bool isDeleting;
  final VoidCallback onReply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppTheme.raisedFor(context),
      border: Border.all(color: AppTheme.borderFor(context)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _avatar(
              initials: comment.userInitials,
              imageUrl: comment.avatarUrl,
              radius: 20,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 7,
                      children: [
                        Text(
                          comment.username,
                          style: TextStyle(
                            color: AppTheme.inkFor(context),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (isMine)
                          Text(
                            'ANDA',
                            style: TextStyle(
                              color: AppTheme.blue,
                              fontSize: 9,
                              letterSpacing: 0.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _relativeTime(comment.createdAt),
                      style: TextStyle(
                        color: AppTheme.mutedFor(context),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isMine)
              isDeleting
                  ? SizedBox(
                      width: 40,
                      height: 40,
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.mutedFor(context),
                        ),
                      ),
                    )
                  : PopupMenuButton<String>(
                      key: Key('commentActions-${comment.id}'),
                      tooltip: 'Tindakan komentar',
                      onSelected: (action) {
                        if (action == 'delete') onDelete();
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 19),
                              SizedBox(width: 10),
                              Text('Hapus komentar'),
                            ],
                          ),
                        ),
                      ],
                    ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          comment.body,
          style: TextStyle(
            color: AppTheme.inkFor(context),
            fontSize: 15,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 7),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onReply,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              foregroundColor: AppTheme.mutedFor(context),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.reply_rounded, size: 17),
            label: const Text('Balas'),
          ),
        ),
      ],
    ),
  );
}

Widget _avatar({
  required String initials,
  required String? imageUrl,
  required double radius,
}) => CircleAvatar(
  radius: radius,
  backgroundColor: AppTheme.blue.withValues(alpha: 0.12),
  backgroundImage: imageUrl == null ? null : NetworkImage(imageUrl),
  child: imageUrl == null
      ? Text(
          initials,
          style: const TextStyle(
            color: AppTheme.blue,
            fontWeight: FontWeight.w800,
          ),
        )
      : null,
);

String _relativeTime(DateTime createdAt) {
  final elapsed = DateTime.now().difference(createdAt.toLocal());
  if (elapsed.isNegative || elapsed.inMinutes < 1) return 'Baru saja';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} menit lalu';
  if (elapsed.inDays < 1) return '${elapsed.inHours} jam lalu';
  if (elapsed.inDays < 7) return '${elapsed.inDays} hari lalu';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final localDate = createdAt.toLocal();
  return '${localDate.day} ${months[localDate.month - 1]} ${localDate.year}';
}
