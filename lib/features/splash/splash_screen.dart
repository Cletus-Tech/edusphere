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

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_prepareAndContinue());
  }

  /// Keep the branded splash visible while local session state and the
  /// signed-in profile are checked, then route to the correct first screen.
  Future<void> _prepareAndContinue() async {
    final startedAt = DateTime.now();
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

  Widget _brandedSplash(BrandingSettingsModel branding) {
    // Prefer the dedicated full-screen splash artwork. Fall back to the
    // official illustrated Lenora wordmark, never a plain text substitute.
    final imageUrl = (branding.splashImageUrl?.trim().isNotEmpty ?? false)
        ? branding.splashImageUrl!.trim()
        : branding.logoUrl?.trim();

    if (imageUrl == null || imageUrl.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFFE5C46A),
          strokeWidth: 2,
        ),
      );
    }

    return Image.network(
      imageUrl,
      key: ValueKey(imageUrl),
      width: double.infinity,
      height: double.infinity,
      fit: branding.splashImageUrl?.trim().isNotEmpty ?? false
          ? BoxFit.cover
          : BoxFit.contain,
      errorBuilder: (_, __, ___) => const Center(
        child: CircularProgressIndicator(
          color: Color(0xFFE5C46A),
          strokeWidth: 2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          StreamBuilder<BrandingSettingsModel>(
            stream: BrandingService.instance.watch(),
            initialData: BrandingService.instance.current,
            builder: (context, snapshot) {
              final branding =
                  snapshot.data ?? const BrandingSettingsModel();
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _brandedSplash(branding),
              );
            },
          ),
          const Positioned(
            left: 20,
            right: 20,
            bottom: 34,
            child: IgnorePointer(
              child: Text(
                'POWERED BY CLETUS TECH',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFF5F5F5),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.15,
                  shadows: [
                    Shadow(color: Colors.black, blurRadius: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
