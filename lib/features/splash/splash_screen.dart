import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';
import '../../services/firebase/auth_service.dart';
import '../../shared/widgets/lenora_brand_header.dart';
import '../../theme/app_colors.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _orbit;
  late final Animation<double> _logoScale;
  late final Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _logoScale = Tween<double>(begin: .78, end: 1).animate(
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack),
    );
    _fadeIn = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    _entrance.forward();

    _orbit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6200),
    )..repeat();

    Future.delayed(AppConstants.splashDuration, _continueJourney);
  }

  Future<void> _continueJourney() async {
    if (!mounted) return;
    final preferences = await SharedPreferences.getInstance();
    final hasCompletedOnboarding =
        preferences.getBool('lenora_onboarding_completed') ?? false;
    final isSignedIn = AuthService().currentUser != null;
    if (!mounted) return;
    final destination = isSignedIn
        ? AppRoutes.home
        : hasCompletedOnboarding
            ? AppRoutes.login
            : AppRoutes.onboarding;
    Navigator.of(context).pushReplacementNamed(destination);
  }

  @override
  void dispose() {
    _entrance.dispose();
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark
        ? AppColors.darkSplashGradient
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF103B2B), Color(0xFF1E5B3C), Color(0xFF09271D)],
          );

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: background),
        child: Stack(
          children: [
            Positioned(
              top: -105,
              right: -85,
              child: _AmbientGlow(size: 270, opacity: .10),
            ),
            Positioned(
              bottom: 80,
              left: -115,
              child: _AmbientGlow(size: 300, opacity: .08),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: ScaleTransition(
                      scale: _logoScale,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 224,
                            height: 224,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 184,
                                  height: 184,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.highlightGold.withOpacity(.22),
                                      width: 1,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 154,
                                  height: 154,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        Colors.white.withOpacity(.12),
                                        Colors.white.withOpacity(.015),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(.12),
                                    ),
                                  ),
                                ),
                                AnimatedBuilder(
                                  animation: _orbit,
                                  builder: (context, child) {
                                    return Transform.rotate(
                                      angle: _orbit.value * 2 * math.pi,
                                      child: child,
                                    );
                                  },
                                  child: SizedBox(
                                    width: 204,
                                    height: 204,
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: AppColors.highlightGold,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.highlightGold.withOpacity(.65),
                                              blurRadius: 14,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                StreamBuilder<BrandingSettingsModel>(
                                  stream: BrandingService.instance.watch(),
                                  initialData: BrandingService.instance.current,
                                  builder: (context, snapshot) {
                                    final logo = snapshot.data?.logoUrl;
                                    if (logo == null || logo.isEmpty) {
                                      return const LenoraBrandMark(
                                        height: 76,
                                        showTagline: false,
                                      );
                                    }
                                    return ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: Image.network(
                                        logo,
                                        width: 132,
                                        height: 92,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const LenoraBrandMark(height: 76),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Lenora',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.9,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppConstants.welcomeTagline.toUpperCase(),
                            style: TextStyle(
                              color: AppColors.highlightGold.withOpacity(.96),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.4,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            'A smarter space for learning and growth',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withOpacity(.72),
                              fontSize: 12,
                              letterSpacing: .25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: const _LoadingIndicator(),
                  ),
                  const Spacer(flex: 1),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: Text(
                      'POWERED BY CLETUS TECH',
                      style: TextStyle(
                        color: Colors.white.withOpacity(.56),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  final double size;
  final double opacity;

  const _AmbientGlow({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            AppColors.highlightGold.withOpacity(opacity),
            AppColors.highlightGold.withOpacity(0),
          ],
        ),
      ),
    );
  }
}

class _LoadingIndicator extends StatefulWidget {
  const _LoadingIndicator();

  @override
  State<_LoadingIndicator> createState() => _LoadingIndicatorState();
}

class _LoadingIndicatorState extends State<_LoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_pulse.value + index * .28) % 1;
            final opacity = .3 + .7 * (1 - (phase - .5).abs() * 2);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Opacity(
                opacity: opacity.clamp(.3, 1),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
