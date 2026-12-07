import 'package:flutter/material.dart';

import 'screens/article_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'services/article_service.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';
import 'widgets/onboarding_sheet.dart';

class WghApp extends StatefulWidget {
  const WghApp({super.key, this.authService, this.articleService});

  final AuthService? authService;
  final ArticleService? articleService;

  @override
  State<WghApp> createState() => _WghAppState();
}

class _WghAppState extends State<WghApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ArticleService _articleService =
      widget.articleService ?? ArticleService(_authService);
  late bool _showOnboarding = !_authService.isAuthenticated;
  int _bookmarkRefreshVersion = 0;
  bool _isDark = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      home: Stack(
        children: [
          Positioned.fill(
            child: _AppShell(
              authService: _authService,
              articleService: _articleService,
              onSignInWithGoogle: _signInWithGoogle,
              onDemoLogin: _demoLogin,
              onOpenSettings: _openSettings,
              onOpenArticle: _openArticle,
              bookmarkRefreshVersion: _bookmarkRefreshVersion,
            ),
          ),
          if (_showOnboarding) ...[
            const Positioned.fill(child: ColoredBox(color: Color(0x800B1220))),
            Align(
              alignment: Alignment.bottomCenter,
              child: OnboardingSheet(
                onStayLoggedOut: () => setState(() => _showOnboarding = false),
                onSignIn: () => _runLogin(_signInWithGoogle),
                onDemoLogin: _demoLogin,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    try {
      final user = await _authService.loginWithGoogle();
      if (user != null && mounted) {
        setState(() => _showOnboarding = false);
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _runLogin(Future<void> Function() login) async {
    await login();
  }

  Future<void> _demoLogin() async {
    try {
      await _authService.loginDemo();
      if (mounted) setState(() => _showOnboarding = false);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _logout(BuildContext context) async {
    try {
      await _authService.logout();
      if (mounted) setState(() {});
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (_authService.currentUser == null && mounted) {
        setState(() {});
        if (context.mounted) Navigator.of(context).pop();
      }
      _showError(error);
    }
  }

  void _showError(Object error) {
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(error.toString())),
    );
  }

  Future<void> _openLogin() async {
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (context) => _settingsScreen(context)),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: _settingsScreen));
  }

  Widget _settingsScreen(BuildContext context) => SettingsScreen(
    user: _authService.currentUser,
    isDark: _isDark,
    onSignIn: () async {
      await _signInWithGoogle();
      if (_authService.isAuthenticated && context.mounted) {
        Navigator.of(context).pop();
      }
    },
    onDemoLogin: () async {
      await _demoLogin();
      if (_authService.isAuthenticated && context.mounted) {
        Navigator.of(context).pop();
      }
    },
    onSignOut: () => _logout(context),
    onThemeChanged: (isDark) {
      if (mounted) setState(() => _isDark = isDark);
    },
  );

  Future<void> _openArticle(int articleId) async {
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(
          articleId: articleId,
          articleService: _articleService,
          authService: _authService,
          onRequireLogin: _openLogin,
          onOpenArticle: _openArticle,
        ),
      ),
    );
    if (mounted) setState(() => _bookmarkRefreshVersion++);
  }
}

class _AppShell extends StatefulWidget {
  const _AppShell({
    required this.authService,
    required this.articleService,
    required this.onSignInWithGoogle,
    required this.onDemoLogin,
    required this.onOpenSettings,
    required this.onOpenArticle,
    required this.bookmarkRefreshVersion,
  });

  final AuthService authService;
  final ArticleService articleService;
  final VoidCallback onSignInWithGoogle;
  final VoidCallback onDemoLogin;
  final ValueChanged<BuildContext> onOpenSettings;
  final ValueChanged<int> onOpenArticle;
  final int bookmarkRefreshVersion;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _selectedTab = 0;
  bool _showReviews = false;

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: _selectedTab,
      children: [
        _showReviews
            ? ReviewScreen(
                articleService: widget.articleService,
                onGamesSelected: () => setState(() => _showReviews = false),
                onOpenSettings: () => widget.onOpenSettings(context),
                onOpenReview: (article) => widget.onOpenArticle(article.id),
                onSelectTab: _selectTab,
                selectedTab: _selectedTab,
              )
            : HomeScreen(
                articleService: widget.articleService,
                onOpenArticle: (article) => widget.onOpenArticle(article.id),
                onOpenSettings: () => widget.onOpenSettings(context),
                onReviewsSelected: () => setState(() => _showReviews = true),
                onSelectTab: _selectTab,
                selectedTab: _selectedTab,
              ),
        SearchScreen(
          articleService: widget.articleService,
          onOpenArticle: (article) => widget.onOpenArticle(article.id),
          onSelectTab: _selectTab,
          selectedTab: _selectedTab,
        ),
        ProfileScreen(
          user: widget.authService.currentUser,
          articleService: widget.articleService,
          refreshVersion: widget.bookmarkRefreshVersion,
          onSignIn: widget.onSignInWithGoogle,
          onOpenSettings: () => widget.onOpenSettings(context),
          onOpenArticle: widget.onOpenArticle,
          onSelectTab: _selectTab,
          selectedTab: _selectedTab,
        ),
      ],
    );
  }

  void _selectTab(int index) => setState(() => _selectedTab = index);
}
