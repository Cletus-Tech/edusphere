import 'package:flutter/material.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';
import '../../services/firebase/auth_service.dart';
import '../../repositories/user_repository.dart';
import '../../models/user_model.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../features/home/notifications_screen.dart';

/// Compact reusable identity mark for places that need the Lenora logo.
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
              fontSize: height * .57, height: 1, fontWeight: FontWeight.w900,
              letterSpacing: -.8, color: navy,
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

/// Persistent identity plus an optional admin-controlled campaign strip.
/// The campaign strip can be changed remotely without an app release.
class LenoraBrandHeader extends StatelessWidget {
  const LenoraBrandHeader({super.key});

  Color _hexColor(String value, Color fallback) {
    final raw = value.replaceFirst('#', '');
    final parsed = int.tryParse(raw, radix: 16);
    return parsed == null ? fallback : Color(0xFF000000 | parsed);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<BrandingSettingsModel>(
      stream: BrandingService.instance.watch(),
      initialData: BrandingService.instance.current,
      builder: (context, snapshot) {
        final branding = snapshot.data ?? BrandingService.instance.current;
        final logoUrl = branding.logoUrl;
        final displayColor = _hexColor(
          branding.brandDisplayBackgroundHex, const Color(0xFF102747));
        final textColor = _hexColor(
          branding.brandDisplayTextColorHex, Colors.white);
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(bottom: BorderSide(
              color: (dark ? Colors.white : const Color(0xFF102747)).withOpacity(.07))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (logoUrl != null && logoUrl.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 112, maxHeight: 40),
                      child: Image.network(logoUrl, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const LenoraBrandMark(height: 36)),
                    )
                  else
                    const LenoraBrandMark(height: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      branding.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                        letterSpacing: -.3,
                        color: dark ? Colors.white : const Color(0xFF102747)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _HeaderAccountActions(uid: AuthService().currentUser?.uid),
                ],
              ),
              if (branding.brandDisplayEnabled) ...[
                const SizedBox(height: 9),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 550),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, animation) {
                    switch (branding.brandDisplayAnimation) {
                      case 'slide':
                        return SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, .18), end: Offset.zero)
                              .animate(animation),
                          child: FadeTransition(opacity: animation, child: child),
                        );
                      case 'zoom':
                        return ScaleTransition(
                          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                          child: FadeTransition(opacity: animation, child: child),
                        );
                      default:
                        return FadeTransition(opacity: animation, child: child);
                    }
                  },
                  child: Container(
                    key: ValueKey([
                      branding.brandDisplayTitle,
                      branding.brandDisplaySubtitle,
                      branding.brandDisplayImageUrl,
                      branding.brandDisplayBackgroundHex,
                    ].join('|')),
                    constraints: const BoxConstraints(minHeight: 64),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: displayColor,
                      borderRadius: BorderRadius.circular(14),
                      image: branding.brandDisplayImageUrl == null ||
                              branding.brandDisplayImageUrl!.isEmpty
                          ? null
                          : DecorationImage(
                              image: NetworkImage(branding.brandDisplayImageUrl!),
                              fit: BoxFit.cover,
                              colorFilter: ColorFilter.mode(
                                Colors.black.withOpacity(.38), BlendMode.darken),
                            ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (branding.brandDisplayTitle.isNotEmpty)
                          Text(branding.brandDisplayTitle,
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textColor, fontSize: 17,
                              fontWeight: FontWeight.w800,
                              shadows: const [Shadow(color: Colors.black54, blurRadius: 6)])),
                        if (branding.brandDisplaySubtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(branding.brandDisplaySubtitle,
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textColor.withOpacity(.94), fontSize: 12,
                              shadows: const [Shadow(color: Colors.black54, blurRadius: 5)])),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}


class _HeaderAccountActions extends StatelessWidget {
  final String? uid;
  const _HeaderAccountActions({required this.uid});

  @override
  Widget build(BuildContext context) {
    final id = uid;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Notifications',
          visualDensity: VisualDensity.compact,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        if (id == null)
          const AppAvatar(radius: 18)
        else
          StreamBuilder<UserModel?>(
            stream: UserRepository().watchUser(id),
            builder: (context, snapshot) => AppAvatar(
              photoUrl: snapshot.data?.photoUrl,
              name: snapshot.data?.fullName ?? AuthService().currentUser?.displayName,
              radius: 18,
            ),
          ),
      ],
    );
  }
}
