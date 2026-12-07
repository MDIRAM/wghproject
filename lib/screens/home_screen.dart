import 'package:flutter/material.dart';

import '../models/article.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_feed.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.articleService,
    required this.onOpenArticle,
    required this.onOpenSettings,
    required this.onReviewsSelected,
    required this.onSelectTab,
    required this.selectedTab,
  });

  final ArticleService articleService;
  final ValueChanged<Article> onOpenArticle;
  final VoidCallback onOpenSettings;
  final VoidCallback onReviewsSelected;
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FeedFilters(onReviewsSelected: onReviewsSelected),
                const SizedBox(height: 19),
                Text(
                  'Your next adventure.',
                  style: TextStyle(
                    color: AppTheme.inkFor(context),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ArticleFeed(
              service: articleService,
              type: 'guide',
              onOpenArticle: onOpenArticle,
              emptyMessage: 'Belum ada panduan.',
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

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({
    super.key,
    required this.articleService,
    required this.onGamesSelected,
    required this.onOpenSettings,
    required this.onOpenReview,
    required this.onSelectTab,
    required this.selectedTab,
  });

  final ArticleService articleService;
  final VoidCallback onGamesSelected;
  final VoidCallback onOpenSettings;
  final ValueChanged<Article> onOpenReview;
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FeedFilters(
                  onReviewsSelected: _noop,
                  onGamesSelected: onGamesSelected,
                  reviewsSelected: true,
                ),
                const SizedBox(height: 19),
                Text(
                  'Reviews.',
                  style: TextStyle(
                    color: AppTheme.inkFor(context),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Catatan bermain dan penilaian dari WGH.',
                  style: TextStyle(
                    color: AppTheme.mutedFor(context),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ArticleFeed(
              service: articleService,
              type: 'review',
              onOpenArticle: onOpenReview,
              emptyMessage: 'Belum ada review.',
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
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
          const Spacer(),
          IconButton(
            key: const Key('homeSettingsButton'),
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

class _FeedFilters extends StatelessWidget {
  const _FeedFilters({
    required this.onReviewsSelected,
    this.onGamesSelected,
    this.reviewsSelected = false,
  });

  final VoidCallback onReviewsSelected;
  final VoidCallback? onGamesSelected;
  final bool reviewsSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _FilterChip(
        label: 'GAMES',
        selected: !reviewsSelected,
        onTap: onGamesSelected,
      ),
      const SizedBox(width: 8),
      _FilterChip(
        label: 'REVIEWS',
        selected: reviewsSelected,
        onTap: onReviewsSelected,
      ),
    ],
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

void _noop() {}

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
            label: 'Beranda',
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
