import 'package:flutter/material.dart';

import '../models/article.dart';
import '../models/user.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_card.dart';
import 'home_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    this.onEdit,
    required this.articleService,
    required this.refreshVersion,
    required this.onSignIn,
    required this.onOpenArticle,
    required this.onOpenSettings,
    required this.onSelectTab,
    required this.selectedTab,
  });

  final User? user;
  final VoidCallback? onEdit;
  final ArticleService articleService;
  final int refreshVersion;
  final VoidCallback onSignIn;
  final ValueChanged<int> onOpenArticle;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectTab;
  final int selectedTab;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<List<Article>>? _bookmarks;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user?.id != widget.user?.id ||
        oldWidget.refreshVersion != widget.refreshVersion) {
      _loadBookmarks();
    }
  }

  void _loadBookmarks() {
    _bookmarks = widget.user == null
        ? null
        : widget.articleService.getMyBookmarks();
  }

  Future<void> _refreshBookmarks() async {
    final request = widget.articleService.getMyBookmarks();
    setState(() {
      _bookmarks = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder displays the request error in the bookmark list.
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _ProfileHeader(onOpenSettings: widget.onOpenSettings),
            Divider(height: 1, color: AppTheme.borderFor(context)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundImage: user?.avatarUrl == null
                            ? null
                            : NetworkImage(user!.avatarUrl!),
                        child: user?.avatarUrl == null
                            ? Icon(
                                user == null
                                    ? Icons.person_outline
                                    : Icons.person,
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? AppTheme.darkBlue
                                    : AppTheme.blue,
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Browsing as Guest',
                              style: TextStyle(
                                color: AppTheme.inkFor(context),
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user?.email ?? 'You are logged out',
                              style: TextStyle(
                                color: AppTheme.mutedFor(context),
                                fontSize: 13,
                              ),
                            ),
                            if (user != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                'Member account',
                                style: TextStyle(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? AppTheme.darkBlue
                                      : AppTheme.blue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (user != null && widget.onEdit != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Profil'),
                    ),
                  ],
                  const SizedBox(height: 25),
                  Divider(height: 1, color: AppTheme.borderFor(context)),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Text(
                        'Saved Articles',
                        style: TextStyle(
                          color: AppTheme.inkFor(context),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (user == null)
                    _EmptyBookmarks(onSignIn: widget.onSignIn)
                  else
                    _BookmarkList(
                      future: _bookmarks!,
                      onRefresh: _refreshBookmarks,
                      onOpenArticle: widget.onOpenArticle,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedTab: widget.selectedTab,
        onSelectTab: widget.onSelectTab,
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 62,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Text(
            'PROFILE',
            style: TextStyle(
              color: AppTheme.inkFor(context),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          IconButton(
            key: const Key('profileSettingsButton'),
            onPressed: onOpenSettings,
            tooltip: 'Settings',
            icon: Icon(
              Icons.settings_outlined,
              color: AppTheme.inkFor(context),
              size: 23,
            ),
          ),
        ],
      ),
    ),
  );
}

class _BookmarkList extends StatelessWidget {
  const _BookmarkList({
    required this.future,
    required this.onRefresh,
    required this.onOpenArticle,
  });

  final Future<List<Article>> future;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onOpenArticle;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Article>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Column(
          children: [
            Text(
              'Bookmark tidak dapat dimuat.\n${snapshot.error ?? ''}',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.mutedFor(context)),
            ),
            TextButton(onPressed: onRefresh, child: const Text('Coba lagi')),
          ],
        );
      }
      final articles = snapshot.data!;
      if (articles.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Text(
            'Belum ada artikel tersimpan.',
            style: TextStyle(color: AppTheme.mutedFor(context)),
          ),
        );
      }
      return Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${articles.length} saved articles',
              style: TextStyle(color: AppTheme.mutedFor(context), fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          for (final article in articles) ...[
            ArticleCard(
              article: article,
              onTap: () => onOpenArticle(article.id),
            ),
            const SizedBox(height: 16),
          ],
          TextButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh saved articles'),
          ),
        ],
      );
    },
  );
}

class _EmptyBookmarks extends StatelessWidget {
  const _EmptyBookmarks({required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 30, 20, 30),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? AppTheme.darkRaised
          : const Color(0xFFF3F5F8),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Icon(
          Icons.bookmark_border,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkBlue
              : AppTheme.blue,
          size: 40,
        ),
        const SizedBox(height: 16),
        Text(
          'Keep your place.',
          style: TextStyle(
            color: AppTheme.inkFor(context),
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Masuk untuk menyimpan berita game dan review ke My Bookmarks.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.mutedFor(context),
            fontSize: 14,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            onPressed: onSignIn,
            child: const Text('Log In to Save Articles'),
          ),
        ),
      ],
    ),
  );
}
