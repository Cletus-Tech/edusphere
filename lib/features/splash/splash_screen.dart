import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/firebase/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../shared/widgets/lenora_brand_header.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _fadeIn;
  late final AnimationController _illustrationController;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoScale = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _fadeIn = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
    _illustrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    Future.delayed(AppConstants.splashDuration, () async {
      if (!mounted) return;
      // Restore the user's journey instead of replaying onboarding on every launch.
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
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _illustrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? AppColors.darkSplashGradient
              : AppColors.splashGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              FadeTransition(
                opacity: _fadeIn,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: AnimatedBuilder(
                    animation: _illustrationController,
                    builder: (context, child) {
                      final t = _illustrationController.value;
                      return Transform.translate(
                        offset: Offset(0, -4 * (1 - (2 * t - 1).abs())),
                        child: Transform.rotate(
                          angle: -.012 + (.024 * t),
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                    children: [
                      StreamBuilder<BrandingSettingsModel>(
                        stream: BrandingService.instance.watch(),
                        initialData: BrandingService.instance.current,
                        builder: (context, snapshot) {
                          final logo = snapshot.data?.logoUrl;
                          if (logo == null || logo.isEmpty) {
                            return const LenoraBrandMark(height: 76, showTagline: true);
                          }
                          return Image.network(
                            logo,
                            height: 86,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const LenoraBrandMark(height: 76, showTagline: true),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      const SizedBox(height: 6),
                      Text(
                        AppConstants.welcomeTagline,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.85),
                        ),
                      ),
                    ],
                  ),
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
                child: const _OwnershipFooter(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// A clean, deliberate loading motif — three soft-pulsing dots — instead
/// of a static bar that never actually conveyed "loading." Runs
/// independently of the splash's own fade/scale controller so it keeps
/// pulsing smoothly for the full splash duration, not just the initial
/// 900ms entrance animation.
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
      duration: const Duration(milliseconds: 1100),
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
          children: List.generate(3, (i) {
            // Each dot's pulse is offset by a third of the cycle so they
            // ripple left-to-right rather than blinking in unison.
            final t = (_pulse.value + (i * 0.33)) % 1.0;
            final opacity = 0.35 + 0.65 * (0.5 - (t - 0.5).abs()) * 2;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Opacity(
                opacity: opacity.clamp(0.35, 1.0),
                child: Container(
                  width: 8,
                  height: 8,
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

/// "Powered by Cletus Tech" ownership credit, kept subtle (small, low
/// opacity) so it reads as a footer rather than competing with the
/// Lenora brand above it.
class _OwnershipFooter extends StatelessWidget {
  const _OwnershipFooter();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Powered by ${AppConstants.ownerBrand}',
      style: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
        color: Colors.white.withOpacity(0.6),
      ),
    );
  }
}
