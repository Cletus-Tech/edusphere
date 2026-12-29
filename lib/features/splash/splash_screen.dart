import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../models/app_settings_models.dart';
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
      duration: const Duration(milliseconds: 850),
    );
    _fade = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    _scale = Tween<double>(begin: .94, end: 1).animate(
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic),
    );
    _entrance.forward();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0B3024);
    const surface = Color(0xFF164735);
    const gold = Color(0xFFE4B75B);

    return Scaffold(
      backgroundColor: background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF123F2E), Color(0xFF0B3024), Color(0xFF071F19)],
            stops: [0, .56, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 26,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(height: 12),
                        FadeTransition(
                          opacity: _fade,
                          child: ScaleTransition(
                            scale: _scale,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 112,
                                  height: 112,
                                  padding: const EdgeInsets.all(17),
                                  decoration: BoxDecoration(
                                    color: surface.withOpacity(.78),
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(.10),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(.18),
                                        blurRadius: 32,
                                        offset: const Offset(0, 16),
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
                                const SizedBox(height: 27),
                                const Text(
                                  'Lenora',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 39,
                                    height: 1.05,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.3,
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
                                const SizedBox(height: 17),
                                Text(
                                  'Your journey to knowledge starts here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(.70),
                                    fontSize: 13,
                                    letterSpacing: .15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        FadeTransition(
                          opacity: _fade,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 148,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: const LinearProgressIndicator(
                                    minHeight: 3,
                                    backgroundColor: Color(0x334D9A7B),
                                    valueColor: AlwaysStoppedAnimation<Color>(gold),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 15),
                              Text(
                                'PREPARING YOUR LEARNING SPACE',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(.58),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.55,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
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
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
