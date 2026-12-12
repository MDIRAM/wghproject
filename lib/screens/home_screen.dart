import 'package:flutter/material.dart';

import '../models/article.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_feed.dart';

enum HomeFeed { today, games, movies }

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.articleService,
    required this.selectedFeed,
    required this.onFeedSelected,
    required this.onOpenArticle,
    required this.onOpenSettings,
    required this.onSelectTab,
    required this.selectedTab,
  });

  final ArticleService articleService;
  final HomeFeed selectedFeed;
  final ValueChanged<HomeFeed> onFeedSelected;
  final ValueChanged<Article> onOpenArticle;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectTab;
  final int selectedTab;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          _Header(onOpenSettings: onOpenSettings),
          Divider(height: 1, color: AppTheme.borderFor(context)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 19),
            child: _FeedFilters(
              selectedFeed: selectedFeed,
              onSelected: onFeedSelected,
            ),
          ),
          Expanded(
            child: ArticleFeed(
              service: articleService,
              type: switch (selectedFeed) {
                HomeFeed.today => null,
                HomeFeed.games => null,
                HomeFeed.movies => 'movies',
              },
              types: switch (selectedFeed) {
                HomeFeed.games => const ['games', 'game_reviews'],
                _ => null,
              },
              onOpenArticle: onOpenArticle,
              emptyMessage: switch (selectedFeed) {
                HomeFeed.today => 'Belum ada artikel terbaru.',
                HomeFeed.games => 'Belum ada artikel game.',
                HomeFeed.movies => 'Belum ada berita atau review film.',
              },
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: AppBottomNavigation(
      selectedTab: selectedTab,
      onSelectTab: onSelectTab,
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 63,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            'WGH',
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppTheme.darkBlue
                  : AppTheme.blue,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              key: const Key('homeSettingsButton'),
              onPressed: onOpenSettings,
              tooltip: 'Settings',
              icon: Icon(
                Icons.settings_outlined,
                color: AppTheme.inkFor(context),
                size: 23,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _FeedFilters extends StatelessWidget {
  const _FeedFilters({required this.selectedFeed, required this.onSelected});

  final HomeFeed selectedFeed;
  final ValueChanged<HomeFeed> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Row(
      children: [
        _FilterChip(
          label: 'TODAY',
          selected: selectedFeed == HomeFeed.today,
          onTap: () => onSelected(HomeFeed.today),
        ),
        const SizedBox(width: 8),
        _FilterChip(
          label: 'GAMES',
          selected: selectedFeed == HomeFeed.games,
          onTap: () => onSelected(HomeFeed.games),
        ),
        const SizedBox(width: 8),
        _FilterChip(
          label: 'MOVIES',
          selected: selectedFeed == HomeFeed.movies,
          onTap: () => onSelected(HomeFeed.movies),
        ),
      ],
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? (dark ? AppTheme.darkBlue : AppTheme.blue)
                : (dark ? AppTheme.darkRaised : const Color(0xFFF3F5F8)),
            border: Border.all(
              color: selected
                  ? (dark ? AppTheme.darkSurface : AppTheme.blue)
                  : AppTheme.borderFor(context),
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? (dark ? AppTheme.darkSurface : Colors.white)
                  : AppTheme.mutedFor(context),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.selectedTab,
    required this.onSelectTab,
  });

  final int selectedTab;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      height: 66,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: AppTheme.borderFor(context))),
      ),
      child: Row(
        children: [
          _NavigationItem(
            icon: Icons.home_outlined,
            label: 'News',
            selected: selectedTab == 0,
            onTap: () => onSelectTab(0),
          ),
          _NavigationItem(
            icon: Icons.search,
            label: 'Search',
            selected: selectedTab == 1,
            onTap: () => onSelectTab(1),
          ),
          _NavigationItem(
            icon: Icons.person_outline,
            label: 'Profile',
            selected: selectedTab == 2,
            onTap: () => onSelectTab(2),
          ),
        ],
      ),
    ),
  );
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? (Theme.of(context).brightness == Brightness.dark
              ? AppTheme.darkBlue
              : AppTheme.blue)
        : AppTheme.mutedFor(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
