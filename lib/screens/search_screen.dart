import 'dart:async';

import 'package:flutter/material.dart';

import '../models/article.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_feed.dart';
import 'home_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.articleService,
    required this.onOpenArticle,
    required this.onSelectTab,
    required this.selectedTab,
  });

  final ArticleService articleService;
  final ValueChanged<Article> onOpenArticle;
  final ValueChanged<int> onSelectTab;
  final int selectedTab;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: TextField(
                key: const Key('searchField'),
                controller: _controller,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search games, movies, or topics',
                  hintStyle: TextStyle(color: AppTheme.mutedFor(context)),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppTheme.mutedFor(context),
                  ),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(
                          key: const Key('clearSearch'),
                          tooltip: 'Clear search',
                          onPressed: () {
                            _controller.clear();
                            _onChanged('');
                          },
                          icon: Icon(
                            Icons.close,
                            color: AppTheme.mutedFor(context),
                          ),
                        ),
                  filled: true,
                  fillColor: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.darkRaised
                      : const Color(0xFFF3F5F8),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.borderFor(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.borderFor(context)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _query.length < 2
                  ? _SearchLanding(
                      hint: _query.isEmpty
                          ? null
                          : 'Ketik minimal 2 karakter untuk mencari',
                    )
                  : ArticleFeed(
                      key: ValueKey(_query),
                      service: widget.articleService,
                      type: 'latest',
                      search: _query,
                      onOpenArticle: widget.onOpenArticle,
                      emptyMessage: 'Tidak ada artikel yang cocok.',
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

  void _onChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }
}

class _SearchLanding extends StatelessWidget {
  const _SearchLanding({this.hint});

  final String? hint;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? AppTheme.darkBlue : AppTheme.blue;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: dark ? AppTheme.darkRaised : const Color(0xFFEEF3FF),
            border: Border.all(color: AppTheme.borderFor(context)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.travel_explore_outlined, color: accent),
              ),
              const SizedBox(height: 18),
              Text(
                'Find your next favorite read',
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontSize: 22,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Search game and movie news, reviews, or a topic you love.',
                style: TextStyle(
                  color: AppTheme.mutedFor(context),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: 9),
                Text(
                  hint!,
                  style: TextStyle(
                    color: AppTheme.mutedFor(context),
                    fontSize: 13,
                    height: 1.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
