import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../models/app_settings_models.dart';
import '../../repositories/user_repository.dart';
import '../../services/config/branding_service.dart';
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

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fade = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    _scale = Tween<double>(begin: .96, end: 1).animate(
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic),
    );
    _entrance.forward();
    unawaited(_prepareAndContinue());
  }

  /// Keep the splash visible for at least the designed entrance time and,
  /// more importantly, until local session state and the signed-in profile
  /// have been checked. HomeShell can then render its first screen without
  /// showing a second profile-loading screen on a normal connection.
  Future<void> _prepareAndContinue() async {
    final startedAt = DateTime.now();
    final preferencesFuture = SharedPreferences.getInstance();
    final uid = AuthService().currentUser?.uid;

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

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE4B75B);
    const background = Color(0xFF0B3024);

    return Scaffold(
      backgroundColor: background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF123F2E),
              Color(0xFF0B3024),
              Color(0xFF071F19),
            ],
            stops: [0, .56, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                    maxWidth: 420,
                  ),
                  child: Center(
                    child: FadeTransition(
                      opacity: _fade,
                      child: ScaleTransition(
                        scale: _scale,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 116,
                              height: 116,
                              padding: const EdgeInsets.all(17),
                              decoration: BoxDecoration(
                                color: const Color(0xFF164735).withOpacity(.82),
                                borderRadius: BorderRadius.circular(31),
                                border: Border.all(
                                  color: Colors.white.withOpacity(.10),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(.20),
                                    blurRadius: 32,
                                    offset: const Offset(0, 15),
                                  ),
                                ],
                              ),
                              child: StreamBuilder<BrandingSettingsModel>(
                                stream: BrandingService.instance.watch(),
                                initialData: BrandingService.instance.current,
                                builder: (context, snapshot) {
                                  final logo = snapshot.data?.logoUrl;
                                  if (logo == null || logo.isEmpty) {
                                    return const Icon(
                                      Icons.menu_book_rounded,
                                      size: 70,
                                      color: Color(0xFF54C6A2),
                                    );
                                  }
                                  return Image.network(
                                    logo,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(
                                      Icons.menu_book_rounded,
                                      size: 70,
                                      color: Color(0xFF54C6A2),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 25),
                            const Text(
                              'Lenora',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 40,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.4,
                              ),
                            ),
                            const SizedBox(height: 11),
                            const Text(
                              'LEARN  •  GROW  •  ACHIEVE',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: gold,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Your journey to knowledge starts here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withOpacity(.72),
                                fontSize: 13,
                                letterSpacing: .15,
                              ),
                            ),
                            const SizedBox(height: 38),
                            SizedBox(
                              width: 172,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: const LinearProgressIndicator(
                                  minHeight: 3,
                                  backgroundColor: Color(0x334D9A7B),
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(gold),
                                ),
                              ),
                            ),
                            const SizedBox(height: 15),
                            Text(
                              'GETTING YOUR LEARNING SPACE READY',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withOpacity(.60),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.45,
                              ),
                            ),
                            const SizedBox(height: 34),
                            Container(
                              width: 28,
                              height: 1,
                              color: gold.withOpacity(.65),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'POWERED BY CLETUS TECH',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withOpacity(.48),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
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
    );
  }
}
