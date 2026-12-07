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
                  hintText: 'Search by game title',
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
              child: _query.isEmpty
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          'Search guides and reviews by game title or topic.',
                          style: TextStyle(
                            color: AppTheme.mutedFor(context),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    )
                  : ArticleFeed(
                      key: ValueKey(_query),
                      service: widget.articleService,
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
