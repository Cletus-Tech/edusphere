import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../models/app_settings_models.dart';
import '../../repositories/user_repository.dart';
import '../../services/config/branding_service.dart';
import '../../services/config/app_startup_service.dart';
import '../../services/firebase/auth_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  bool _showDesignedWordmark = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      value: 0.35,
    );
    _fade = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    _scale = Tween<double>(begin: .94, end: 1).animate(
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic),
    );
    _entrance.forward();
    // Show a clean text cue first, then reveal the official illustrated
    // wordmark once branding has had a moment to load.
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _showDesignedWordmark = true);
    });
    unawaited(_prepareAndContinue());
  }

  /// Keep the splash visible while local session state and the signed-in
  /// profile are checked, then route directly to the correct first screen.
  Future<void> _prepareAndContinue() async {
    final startedAt = DateTime.now();
    // The splash is already visible while backend/plugin initialization runs.
    await AppStartupService.ready;
    final preferencesFuture = SharedPreferences.getInstance();
    final uid = AppStartupService.supabaseReady
        ? AuthService().currentUser?.uid
        : null;

    if (uid != null) {
      await UserRepository()
          .preloadUser(uid)
          .timeout(const Duration(seconds: 12), onTimeout: () {});
    }

    final preferences = await preferencesFuture;
    final hasCompletedOnboarding =
        preferences.getBool('lenora_onboarding_completed') ?? false;

    final elapsed = DateTime.now().difference(startedAt);
    final remaining = AppConstants.splashDuration - elapsed;
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
    if (!mounted) return;

    final destination = uid != null
        ? AppRoutes.home
        : hasCompletedOnboarding
            ? AppRoutes.login
            : AppRoutes.onboarding;
    Navigator.of(context).pushReplacementNamed(destination);
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Widget _wordmark(String? logoUrl) {
    if (logoUrl != null && logoUrl.trim().isNotEmpty) {
      return Image.network(
        logoUrl,
        width: 340,
        height: 190,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) =>
            loadingProgress == null ? child : _fallbackWordmark(),
        errorBuilder: (_, __, ___) => _fallbackWordmark(),
      );
    }
    return _fallbackWordmark();
  }

  Widget _fallbackWordmark() {
    return const Text(
      'Lenora',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Colors.white,
        fontSize: 68,
        height: 1,
        fontWeight: FontWeight.w800,
        letterSpacing: -3,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _SplashLayout(),
      ),
    );
  }
}

class _SplashLayout extends StatelessWidget {
  const _SplashLayout();

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_SplashScreenState>();
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Center(
              child: FadeTransition(
                opacity: state!._fade,
                child: ScaleTransition(
                  scale: state._scale,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: StreamBuilder<BrandingSettingsModel>(
                      stream: BrandingService.instance.watch(),
                      initialData: BrandingService.instance.current,
                      builder: (context, snapshot) => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 650),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: .96, end: 1).animate(animation),
                            child: child,
                          ),
                        ),
                        child: state._showDesignedWordmark &&
                                (snapshot.data?.logoUrl?.trim().isNotEmpty ?? false)
                            ? KeyedSubtree(
                                key: const ValueKey('lenora-official-wordmark'),
                                child: state._wordmark(snapshot.data?.logoUrl),
                              )
                            : const SizedBox(
                                key: ValueKey('lenora-text-intro'),
                                width: 340,
                                height: 190,
                                child: Center(
                                  child: Text(
                                    'Lenora',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 68,
                                      height: 1,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -3,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: constraints.maxHeight * .035,
              child: FadeTransition(
                opacity: state._fade,
                child: const Text(
                  'POWERED BY CLETUS TECH',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFE8E8E8),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 1.15,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
