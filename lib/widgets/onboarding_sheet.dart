import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class OnboardingSheet extends StatefulWidget {
  const OnboardingSheet({
    super.key,
    required this.onStayLoggedOut,
    required this.onGoogleSignIn,
  });

  final VoidCallback onStayLoggedOut;
  final Future<void> Function() onGoogleSignIn;

  @override
  State<OnboardingSheet> createState() => _OnboardingSheetState();
}

class _OnboardingSheetState extends State<OnboardingSheet> {
  bool _busy = false;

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
                'Sign in with Google',
                style: TextStyle(
                  color: AppTheme.inkFor(context),
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Masuk untuk menyimpan artikel dan ikut berdiskusi, atau lanjutkan sebagai Guest.',
                style: TextStyle(
                  color: AppTheme.mutedFor(context),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  key: const Key('googleLoginButton'),
                  onPressed: _busy ? null : _signInWithGoogle,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _busy ? 'Connecting...' : 'Continue with Google',
                  ),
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

  Future<void> _signInWithGoogle() async {
    setState(() => _busy = true);
    try {
      await widget.onGoogleSignIn();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
