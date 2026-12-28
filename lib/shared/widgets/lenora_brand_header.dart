import 'package:flutter/material.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';

/// Compact, persistent Lenora identity used across the signed-in app.
class LenoraBrandMark extends StatelessWidget {
  final double height;
  final bool showTagline;
  const LenoraBrandMark({super.key, this.height = 42, this.showTagline = false});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final navy = dark ? const Color(0xFFEAF2FF) : const Color(0xFF102747);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: height,
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.menu_book_rounded, size: height * .88, color: const Color(0xFF0E9F9A),
                  shadows: const [Shadow(color: Color(0x66000000), blurRadius: 5, offset: Offset(0, 3))]),
              Positioned(
                right: height * .04,
                top: height * .03,
                child: Icon(Icons.auto_awesome, size: height * .30, color: const Color(0xFFE6A63B)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 9),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lenora', style: TextStyle(
              fontSize: height * .57,
              height: 1,
              fontWeight: FontWeight.w900,
              letterSpacing: -.8,
              color: navy,
              shadows: [
                Shadow(color: const Color(0xFF0B2748).withOpacity(dark ? .55 : .22),
                    blurRadius: 2, offset: const Offset(0, 2)),
                Shadow(color: Colors.white.withOpacity(dark ? .10 : .65),
                    blurRadius: 1, offset: const Offset(0, -1)),
              ],
            )),
            if (showTagline) ...[
              const SizedBox(height: 3),
              Text('LEARN  •  GROW  •  ACHIEVE',
                style: TextStyle(fontSize: height * .16, letterSpacing: 1.05,
                  fontWeight: FontWeight.w700,
                  color: dark ? const Color(0xFFB5C5D8) : const Color(0xFF60738B))),
            ],
          ],
        ),
      ],
    );
  }
}

class LenoraBrandHeader extends StatelessWidget {
  const LenoraBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<BrandingSettingsModel>(
      stream: BrandingService.instance.watch(),
      builder: (context, snapshot) {
        final branding = snapshot.data ?? BrandingService.instance.current;
        final logoUrl = branding.logoUrl;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(bottom: BorderSide(
              color: (dark ? Colors.white : const Color(0xFF102747)).withOpacity(.07))),
          ),
          child: Row(
            children: [
              if (logoUrl != null && logoUrl.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190, maxHeight: 44),
                  child: Image.network(logoUrl, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const LenoraBrandMark(height: 38, showTagline: true)),
                )
              else
                const LenoraBrandMark(height: 38, showTagline: true),
              const Spacer(),
            ],
          ),
        );
      },
    );
  }
}
