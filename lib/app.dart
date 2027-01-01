import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'screens/article_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'services/update_check.dart';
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
  void initState() {
    super.initState();
    _authService.addListener(_handleAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _navigatorKey.currentState;
      if (navigator != null) checkForUpdate(navigator);
    });
  }

  @override
  void dispose() {
    _authService.removeListener(_handleAuthChanged);
    super.dispose();
  }

  void _handleAuthChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: _AppShell(
                authService: _authService,
                articleService: _articleService,
                onRequireLogin: _openLogin,
                onOpenSettings: _openSettings,
                onOpenArticle: _openArticle,
                bookmarkRefreshVersion: _bookmarkRefreshVersion,
              ),
            ),
            if (_showOnboarding) ...[
              const Positioned.fill(
                child: ColoredBox(color: Color(0x800B1220)),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: OnboardingSheet(
                  onStayLoggedOut: () =>
                      setState(() => _showOnboarding = false),
                  onGoogleSignIn: _signInWithGoogle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    try {
      await _authService.signInWithGoogle();
      if (mounted) setState(() => _showOnboarding = false);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return;

      final description = error.description ?? '';
      final normalizedDescription = description.toLowerCase();
      if (normalizedDescription.contains('no credential available') ||
          normalizedDescription.contains('no credentials available')) {
        _showError(
          const ApiException(
            'Android tidak menemukan akun Google yang bisa dipakai. Pastikan '
            'akun Google sudah ditambahkan ke emulator; jika sudah, periksa '
            'OAuth Android (package name dan SHA-1).',
          ),
        );
        return;
      }

      _showError(
        ApiException(
          description.isEmpty ? 'Google Sign-In gagal.' : description,
        ),
      );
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
    onGoogleSignIn: () async {
      await _signInWithGoogle();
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
    required this.onRequireLogin,
    required this.onOpenSettings,
    required this.onOpenArticle,
    required this.bookmarkRefreshVersion,
  });

  final AuthService authService;
  final ArticleService articleService;
  final Future<void> Function() onRequireLogin;
  final ValueChanged<BuildContext> onOpenSettings;
  final ValueChanged<int> onOpenArticle;
  final int bookmarkRefreshVersion;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _selectedTab = 0;
  HomeFeed _selectedFeed = HomeFeed.today;

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: _selectedTab,
      children: [
        HomeScreen(
          articleService: widget.articleService,
          selectedFeed: _selectedFeed,
          onFeedSelected: (feed) => setState(() => _selectedFeed = feed),
          onOpenArticle: (article) => widget.onOpenArticle(article.id),
          onOpenSettings: () => widget.onOpenSettings(context),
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
          onEdit: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => EditProfileScreen(auth: widget.authService),
            ),
          ),
          articleService: widget.articleService,
          refreshVersion: widget.bookmarkRefreshVersion,
          onSignIn: () => widget.onRequireLogin(),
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
