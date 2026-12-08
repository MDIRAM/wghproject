import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class OnboardingSheet extends StatefulWidget {
  const OnboardingSheet({
    super.key,
    required this.onStayLoggedOut,
    required this.onSignIn,
    required this.onDemoLogin,
  });

  final VoidCallback onStayLoggedOut;
  final Future<void> Function(String username, String password) onSignIn;
  final VoidCallback onDemoLogin;

  @override
  State<OnboardingSheet> createState() => _OnboardingSheetState();
}

class _OnboardingSheetState extends State<OnboardingSheet> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderFor(context),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 19),
              Text(
                'WGH',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.darkBlue
                      : AppTheme.blue,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Log In or Create Account',
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Masuk untuk menyimpan panduan dan ikut berdiskusi, atau lanjutkan membaca sebagai Guest.',
                style: TextStyle(
                  color: AppTheme.mutedFor(context),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('loginUsername'),
                controller: _usernameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('loginPassword'),
                controller: _passwordController,
                obscureText: true,
                onSubmitted: (_) => _login(),
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  key: const Key('loginButton'),
                  onPressed: _busy ? null : _login,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(_busy ? 'Logging in...' : 'Log In'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  key: const Key('demoLogin'),
                  onPressed: _busy ? null : widget.onDemoLogin,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.inkFor(context),
                    side: BorderSide(color: AppTheme.borderFor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Continue as loki (Demo)'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  key: const Key('stayLoggedOut'),
                  onPressed: widget.onStayLoggedOut,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.inkFor(context),
                    side: BorderSide(color: AppTheme.borderFor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Stay Logged Out'),
                ),
              ),
              const SizedBox(height: 17),
              Center(
                child: Text(
                  'Dengan melanjutkan, Anda menyetujui Terms of Use dan Privacy Policy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.mutedFor(context),
                    fontSize: 10,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.onSignIn(username, password);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
