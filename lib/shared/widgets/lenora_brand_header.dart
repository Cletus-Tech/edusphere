import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../models/app_settings_models.dart';
import '../../services/config/branding_service.dart';
import '../../services/firebase/auth_service.dart';
import '../../repositories/user_repository.dart';
import '../../models/user_model.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_badge.dart';
import '../../models/engagement_models.dart';
import '../../repositories/engagement_repository.dart';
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
                Shadow(color: const Color(0xFF0B2748).withValues(alpha: dark ? .55 : .22),
                    blurRadius: 2, offset: const Offset(0, 2)),
                Shadow(color: Colors.white.withValues(alpha: dark ? .10 : .65),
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
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 6),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(bottom: BorderSide(
              color: (dark ? Colors.white : const Color(0xFF102747)).withValues(alpha: .07))),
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
                _BrandDisplayPanel(
                  title: branding.brandDisplayTitle,
                  subtitle: branding.brandDisplaySubtitle,
                  imageUrl: branding.brandDisplayImageUrl,
                  mediaUrls: branding.brandDisplayMediaUrls,
                  mediaTypes: branding.brandDisplayMediaTypes,
                  background: displayColor,
                  textColor: textColor,
                  animation: branding.brandDisplayAnimation,
                  ctaLabel: branding.brandDisplayCtaLabel,
                  ctaUrl: branding.brandDisplayCtaUrl,
                  secondaryCtaLabel: branding.brandDisplaySecondaryCtaLabel,
                  secondaryCtaUrl: branding.brandDisplaySecondaryCtaUrl,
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
        StreamBuilder<List<NotificationModel>>(
          stream: id == null ? const Stream.empty() : NotificationRepository().watchByUser(id),
          builder: (context, snapshot) {
            final unreadCount = snapshot.data?.where((item) => !item.isRead).length ?? 0;
            return AppBadge(
              count: unreadCount,
              child: IconButton(
                tooltip: unreadCount > 0
                    ? 'Notifications ($unreadCount unread)'
                    : 'Notifications',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                ),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
            );
          },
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


class _BrandDisplayPanel extends StatefulWidget {
  final String title;
  final String subtitle;
  final String? imageUrl;
  final List<String> mediaUrls;
  final List<String> mediaTypes;
  final Color background;
  final Color textColor;
  final String animation;
  final String ctaLabel;
  final String? ctaUrl;
  final String secondaryCtaLabel;
  final String? secondaryCtaUrl;

  const _BrandDisplayPanel({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.mediaUrls,
    required this.mediaTypes,
    required this.background,
    required this.textColor,
    required this.animation,
    required this.ctaLabel,
    required this.ctaUrl,
    required this.secondaryCtaLabel,
    required this.secondaryCtaUrl,
  });

  @override
  State<_BrandDisplayPanel> createState() => _BrandDisplayPanelState();
}

class _BrandDisplayPanelState extends State<_BrandDisplayPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.animation == 'marquee' ? 9000 : 2600),
    )..repeat(reverse: widget.animation != 'marquee');
  }

  @override
  void didUpdateWidget(covariant _BrandDisplayPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.title != widget.title ||
        oldWidget.subtitle != widget.subtitle) {
      _motion
        ..stop()
        ..duration = Duration(milliseconds: widget.animation == 'marquee' ? 9000 : 2600)
        ..value = 0
        ..repeat(reverse: widget.animation != 'marquee');
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Future<void> _openAction(String? rawUrl) async {
    var value = rawUrl?.trim() ?? '';
    if (value.isEmpty) return;
    if (!value.contains('://')) value = 'https://$value';
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This billboard link is not valid. Check the URL in Admin Branding.')),
      );
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this billboard link. Please try again.')),
        );
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this billboard link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaUrls = widget.mediaUrls.isNotEmpty
        ? widget.mediaUrls
        : ((widget.imageUrl ?? '').isNotEmpty ? [widget.imageUrl!] : <String>[]);
    final mediaTypes = widget.mediaTypes.length == mediaUrls.length
        ? widget.mediaTypes
        : List<String>.filled(mediaUrls.length, 'image');
    final message = [widget.title, widget.subtitle]
        .where((part) => part.trim().isNotEmpty)
        .join('   •   ');
    final hasPrimaryAction = widget.ctaLabel.trim().isNotEmpty &&
        (widget.ctaUrl?.trim().isNotEmpty ?? false);
    final hasSecondaryAction = widget.secondaryCtaLabel.trim().isNotEmpty &&
        (widget.secondaryCtaUrl?.trim().isNotEmpty ?? false);

    return Padding(
      // Keep the campaign slightly inset from the header edge, matching the
      // surrounding phone content while avoiding a full-bleed slab.
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: widget.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.textColor.withValues(alpha: .10), width: .7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mediaUrls.isNotEmpty)
              SizedBox(
                height: 78,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _BrandDisplayMediaCarousel(
                      urls: mediaUrls,
                      types: mediaTypes,
                      background: widget.background,
                      showIndicators: false,
                      animationStyle: widget.animation,
                    ),
                    if (hasPrimaryAction || hasSecondaryAction)
                      Positioned(
                        right: 7,
                        bottom: 6,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasPrimaryAction)
                              _compactAction(widget.ctaLabel, () => _openAction(widget.ctaUrl)),
                            if (hasSecondaryAction) ...[
                              const SizedBox(width: 5),
                              _compactAction(widget.secondaryCtaLabel,
                                  () => _openAction(widget.secondaryCtaUrl)),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            if (message.isNotEmpty)
              SizedBox(
                height: 27,
                child: ClipRect(
                  child: widget.animation == 'marquee'
                      ? _MarqueeMessage(
                          text: message,
                          color: widget.textColor,
                          controller: _motion,
                        )
                      : AnimatedBuilder(
                          animation: _motion,
                          builder: (context, child) {
                            final t = _motion.value;
                            final offset = switch (widget.animation) {
                              'bounce' => Offset(0, -.08 * (1 - (2 * t - 1).abs())),
                              'slide' => Offset(-.06 + .12 * t, 0),
                              _ => Offset.zero,
                            };
                            final scale = widget.animation == 'pulse' ? 1 + (.025 * t) : 1.0;
                            final opacity = widget.animation == 'fade' ? .72 + (.28 * t) : 1.0;
                            final angle = widget.animation == 'sway' ? -.012 + (.024 * t) : 0.0;
                            return Center(
                              child: Transform.translate(
                                offset: Offset(offset.dx * 100, offset.dy * 24),
                                child: Transform.rotate(
                                  angle: angle,
                                  child: Transform.scale(
                                    scale: scale,
                                    child: Opacity(opacity: opacity, child: child),
                                  ),
                                ),
                              ),
                            );
                          },
                          child: Text(message,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: widget.textColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .15,
                            )),
                        ),
                ),
              ),
            if (mediaUrls.isEmpty && message.isEmpty &&
                (hasPrimaryAction || hasSecondaryAction))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (hasPrimaryAction)
                      _compactAction(widget.ctaLabel, () => _openAction(widget.ctaUrl)),
                    if (hasSecondaryAction) ...[
                      const SizedBox(width: 5),
                      _compactAction(widget.secondaryCtaLabel,
                          () => _openAction(widget.secondaryCtaUrl)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _compactAction(String label, VoidCallback onPressed) {
    return Material(
      color: Colors.black.withValues(alpha: .42),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                )),
              const SizedBox(width: 3),
              Icon(Icons.arrow_outward_rounded, size: 11, color: widget.textColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarqueeMessage extends StatelessWidget {
  final String text;
  final Color color;
  final AnimationController controller;

  const _MarqueeMessage({
    required this.text,
    required this.color,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: .2,
        );
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout();
        final textWidth = painter.width;
        const gap = 44.0;
        final period = textWidth + gap;
        // Render enough identical copies to cover the viewport at every
        // animation frame. As one copy exits, the next is already entering.
        final copyCount = (constraints.maxWidth / period).ceil() + 2;

        return ClipRect(
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final shift = period * controller.value;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var index = 0; index < copyCount; index++)
                    Positioned(
                      left: (index * period) - shift,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Text(
                          text,
                          maxLines: 1,
                          softWrap: false,
                          style: style,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}


class _BrandDisplayMediaCarousel extends StatefulWidget {
  final List<String> urls;
  final List<String> types;
  final Color background;
  final bool showIndicators;
  final String animationStyle;
  const _BrandDisplayMediaCarousel({
    required this.urls, required this.types, required this.background,
    this.showIndicators = true,
    this.animationStyle = 'fade',
  });

  @override
  State<_BrandDisplayMediaCarousel> createState() => _BrandDisplayMediaCarouselState();
}

class _BrandDisplayMediaCarouselState extends State<_BrandDisplayMediaCarousel> {
  Timer? _rotationTimer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _scheduleRotation();
  }

  @override
  void didUpdateWidget(covariant _BrandDisplayMediaCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.urls.join('|') != widget.urls.join('|')) {
      _index = 0;
    }
    _scheduleRotation();
  }

  void _scheduleRotation() {
    _rotationTimer?.cancel();
    if (widget.urls.length < 2) return;
    _rotationTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.urls.length);
      _scheduleRotation();
    });
  }

  void _moveBy(int delta) {
    if (widget.urls.length < 2) return;
    setState(() => _index = (_index + delta + widget.urls.length) % widget.urls.length);
    _scheduleRotation();
  }

  Widget _mediaAt(int index) {
    final isVideo = widget.types[index] == 'video';
    return SizedBox.expand(
      key: ValueKey('${widget.urls[index]}_$index'),
      child: isVideo
          ? _BrandDisplayVideo(url: widget.urls[index])
          : Image.network(
              widget.urls[index],
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(Icons.broken_image_outlined, color: Colors.white),
              ),
            ),
    );
  }

  @override
  void dispose() {
    _rotationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.urls.isEmpty) return const SizedBox.shrink();
    final current = _index.clamp(0, widget.urls.length - 1);
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity < -80) _moveBy(1);
              if (velocity > 80) _moveBy(-1);
            },
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 650),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  switch (widget.animationStyle) {
                    case 'slide':
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(.16, 0), end: Offset.zero,
                        ).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    case 'scale':
                      return ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    case 'rotate':
                      return RotationTransition(
                        turns: Tween<double>(begin: .025, end: 0).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    default:
                      return FadeTransition(opacity: animation, child: child);
                  }
                },
                child: _mediaAt(current),
              ),
            ),
          ),
        ),
        if (widget.showIndicators && widget.urls.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.urls.length, (index) => GestureDetector(
                onTap: () {
                  setState(() => _index = index);
                  _scheduleRotation();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: index == current ? 14 : 5,
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index == current
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              )),
            ),
          ),
      ],
    );
  }
}

class _BrandDisplayVideo extends StatefulWidget {
  final String url;
  const _BrandDisplayVideo({required this.url});

  @override
  State<_BrandDisplayVideo> createState() => _BrandDisplayVideoState();
}

class _BrandDisplayVideoState extends State<_BrandDisplayVideo> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  Future<void> _initialise() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (mounted) {
        setState(() {});
        await controller.play();
      }
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant _BrandDisplayVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _initialise();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      // Keep the billboard clean while the clip loads; no play/pause overlay.
      return const SizedBox.expand();
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
