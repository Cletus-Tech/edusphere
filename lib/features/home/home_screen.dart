import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/routes/app_routes.dart';
import '../../models/app_settings_models.dart';
import '../../models/engagement_models.dart';
import '../../models/learning_material_model.dart';
import '../../repositories/engagement_repository.dart';
import '../../repositories/learning_material_repository.dart';
import '../../services/config/dashboard_config_service.dart';
import '../../services/firebase/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_theme.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_badge.dart';
import '../../shared/widgets/custom_card.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/state_views.dart';
import '../learn/learning_materials/material_detail_screen.dart';
import 'notifications_screen.dart';

/// Home tab. Stage 2 replaces every no-op button from the Stage 1 mockup
/// with a real destination: [DashboardConfigService] (already running
/// since `main.dart`) drives the hero banner and quick-access row,
/// [NotificationRepository] drives the bell's unread badge, and
/// [LearningMaterialRepository.watchRecentlyAdded] replaces the
/// hardcoded "Data Structures — 45%" card (no progress-tracking system
/// exists yet — see docs/ARCHITECTURE.md — so this shows real recent
/// content instead of fabricating a completion percentage).
///
/// [onNavigateToTab] lets quick actions / "See All" switch bottom-nav
/// tabs without pushing a second Navigator stack on top of [HomeShell]'s
/// `IndexedStack`.
class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateToTab;
  final String? educationStage;
  final bool isAdmin;

  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
    required this.educationStage,
    required this.isAdmin,
  });

  static const int _tabHome = 0;
  static const int _tabLearn = 1;
  static const int _tabCommunity = 2;
  static const int _tabAiTutor = 3;
  static const int _tabProfile = 4;

  /// Dashboard-card / quick-access keys that map onto one of
  /// [HomeShell]'s bottom-nav tabs. 'university' used to be aliased
  /// here too (straight to the Learn tab) as a Stage 4.1 stand-in —
  /// see [_routeForKey] instead now that Stage 4.4 built a real
  /// University module. JAMB/WAEC/NECO resolve through [_routeForKey]
  /// to their own honest placeholder screens.
  static const Map<String, int> _tabForKey = {
    'home': _tabHome,
    'learn': _tabLearn,
    'community': _tabCommunity,
    'ai_tutor': _tabAiTutor,
    'profile': _tabProfile,
  };

  /// Keys with a real top-level route (registered in [AppRoutes]) but no
  /// bottom-nav tab of their own. 'cbt' now has a default fallback tile
  /// too (Stage CBT-2 — see [_fallbackQuickAccess]) pointing at the
  /// real CBT Center; an admin-configured card with key `cbt` (see
  /// `FeatureKeys.cbt`) resolves here the same way. 'university' is
  /// Stage 4.4's real University Dashboard. Everything still absent
  /// from both maps — marketplace, scholarships, parents_portal,
  /// professional_exams — has no screen at all yet, so it's told to
  /// the user honestly instead of pretending to navigate.
  static const Map<String, String> _routeForKey = {
    'jamb': AppRoutes.jamb,
    'waec': AppRoutes.waec,
    'neco': AppRoutes.neco,
    'cbt': AppRoutes.cbt,
    'university': AppRoutes.university,
  };

  // Stage CBT-2: 'cbt' added to the default fallback — `_openTile`
  // already resolved this key correctly (via `_routeForKey`) before
  // this change; it just wasn't offered as a tile until an admin
  // configured a custom Firestore dashboard. This is the existing
  // configurable architecture, not a Home redesign — one entry in an
  // existing list.
  static const List<(String, IconData, Color)> _fallbackQuickAccess = [
    ('university', Icons.account_balance_rounded, AppColors.primaryBlue),
    ('cbt', Icons.laptop_chromebook_rounded, AppColors.secondaryIndigo),
    ('jamb', Icons.assignment_rounded, AppColors.secondaryIndigo),
    ('waec', Icons.school_rounded, AppColors.accentGreen),
    ('neco', Icons.edit_document, AppColors.highlightOrange),
    ('ai_tutor', Icons.smart_toy_rounded, AppColors.secondaryIndigo),
  ];

  static const Map<String, IconData> _iconByName = {
    'account_balance': Icons.account_balance_rounded,
    'assignment': Icons.assignment_rounded,
    'school': Icons.school_rounded,
    'edit_document': Icons.edit_document,
    'smart_toy': Icons.smart_toy_rounded,
    'groups': Icons.groups_rounded,
    'menu_book': Icons.menu_book_rounded,
    'laptop_chromebook': Icons.laptop_chromebook_rounded,
  };

  bool _isTileAllowed(String key) {
    if (isAdmin) return true;
    if (educationStage == 'university') {
      return !{'jamb', 'waec', 'neco'}.contains(key);
    }
    if (educationStage == 'prevarsity') return key != 'university';
    return false;
  }

  void _openTile(BuildContext context, String key, {String? deepLink}) {
    if (!_isTileAllowed(key)) return;
    if (deepLink != null && AppRoutes.routes.containsKey(deepLink)) {
      Navigator.of(context).pushNamed(deepLink);
      return;
    }
    final tab = _tabForKey[key];
    if (tab != null) {
      onNavigateToTab(tab);
      return;
    }
    final route = _routeForKey[key];
    if (route != null) {
      Navigator.of(context).pushNamed(route);
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text("This module isn't available yet."),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ??
        AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ??
        AppColors.textSecondary;
    final user = AuthService().currentUser;
    final firstName = (user?.displayName?.split(' ').first.isNotEmpty ?? false)
        ? user!.displayName!.split(' ').first
        : 'there';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome back, $firstName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.headlineSmall(textColor),
            ),
            const SizedBox(height: 14),
            const SearchField(hintText: 'Search for courses, notes, videos...'),
            const SizedBox(height: 20),
            _HeroBanner(onLearnMore: () => _openTile(context, 'learn')),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Explore',
              actionLabel: 'See All',
              onActionTap: () => onNavigateToTab(_tabLearn),
            ),
            const SizedBox(height: 12),
            _QuickAccessRow(educationStage: educationStage, isAdmin: isAdmin, onTileTap: (key, deepLink) => _openTile(context, key, deepLink: deepLink)),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Recently Added',
              actionLabel: 'See All',
              onActionTap: () => onNavigateToTab(_tabLearn),
            ),
            const SizedBox(height: 12),
            _RecentMaterials(
              audienceSegment: isAdmin ? null : educationStage,
              onOpenMaterial: (material) => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => MaterialDetailScreen(material: material)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bell icon with a real unread-count badge instead of the Stage 1
/// always-on dot, backed by [NotificationRepository.watchByUser].
class _NotificationBell extends StatelessWidget {
  final String? uid;
  const _NotificationBell({required this.uid});

  @override
  Widget build(BuildContext context) {
    final id = uid;
    final button = IconButton(
      tooltip: 'Notifications',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      ),
      icon: const Icon(Icons.notifications_none_rounded),
    );

    if (id == null) return button;

    return StreamBuilder<List<NotificationModel>>(
      stream: NotificationRepository().watchByUser(id),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data?.where((n) => !n.isRead).length ?? 0;
        return AppBadge(count: unreadCount, child: button);
      },
    );
  }
}

/// Admin-managed promotional billboard. Supports scheduled image/video/text
/// slides, color grading, timed rotation, page indicators and animated copy.
class _HeroBanner extends StatelessWidget {
  final VoidCallback onLearnMore;
  const _HeroBanner({required this.onLearnMore});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DashboardConfigModel>(
      stream: DashboardConfigService.instance.watch(),
      builder: (context, snapshot) {
        final banners = DashboardConfigService.instance.activeBanners;
        if (banners.isEmpty) return _DefaultBillboard(onLearnMore: onLearnMore);
        return _BillboardCarousel(banners: banners, onLearnMore: onLearnMore);
      },
    );
  }
}

class _DefaultBillboard extends StatelessWidget {
  final VoidCallback onLearnMore;
  const _DefaultBillboard({required this.onLearnMore});

  @override
  Widget build(BuildContext context) => Container(
    height: 190,
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: AppColors.splashGradient,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Row(children: [
      Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Your Learning Journey Begins Here',
              style: AppTextStyles.titleMedium(Colors.white)),
          const SizedBox(height: 6),
          Text('Explore. Learn. Achieve More.',
              style: AppTextStyles.bodySmall(Colors.white.withOpacity(0.9))),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryBlue,
              minimumSize: const Size(0, 40),
            ),
            onPressed: onLearnMore,
            child: const Text('Start Learning'),
          ),
        ],
      )),
      const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 58),
    ]),
  );
}

class _BillboardCarousel extends StatefulWidget {
  final List<BannerModel> banners;
  final VoidCallback onLearnMore;
  const _BillboardCarousel({required this.banners, required this.onLearnMore});

  @override
  State<_BillboardCarousel> createState() => _BillboardCarouselState();
}

class _BillboardCarouselState extends State<_BillboardCarousel> {
  Timer? _rotationTimer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _scheduleRotation();
  }

  @override
  void didUpdateWidget(covariant _BillboardCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.map((b) => b.bannerId).join('|') !=
        widget.banners.map((b) => b.bannerId).join('|')) {
      _index = 0;
    }
    _scheduleRotation();
  }

  void _scheduleRotation() {
    _rotationTimer?.cancel();
    if (widget.banners.length < 2) return;
    final seconds = widget.banners[_index.clamp(0, widget.banners.length - 1)].durationSeconds;
    _rotationTimer = Timer(Duration(seconds: seconds), () {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.banners.length);
      _scheduleRotation();
    });
  }

  @override
  void dispose() {
    _rotationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = widget.banners[_index.clamp(0, widget.banners.length - 1)];
    return Column(children: [
      SizedBox(
        height: 204,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 750),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              switch (banner.transitionStyle) {
                case 'slide':
                  return SlideTransition(
                    position: Tween<Offset>(begin: const Offset(.18, 0), end: Offset.zero)
                        .animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  );
                case 'scale':
                  return ScaleTransition(
                    scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                    child: FadeTransition(opacity: animation, child: child),
                  );
                default:
                  return FadeTransition(opacity: animation, child: child);
              }
            },
            child: _BillboardSlide(
              key: ValueKey(banner.bannerId),
              banner: banner,
              onLearnMore: widget.onLearnMore,
            ),
          ),
        ),
      ),
      if (widget.banners.length > 1) ...[
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.banners.length, (i) => GestureDetector(
            onTap: () {
              setState(() => _index = i);
              _scheduleRotation();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == _index ? 22 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == _index ? AppColors.primaryBlue : Colors.grey.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          )),
        ),
      ],
    ]);
  }
}

class _BillboardSlide extends StatelessWidget {
  final BannerModel banner;
  final VoidCallback onLearnMore;
  const _BillboardSlide({super.key, required this.banner, required this.onLearnMore});

  static const _gradients = <String, List<Color>>{
    'navy': [Color(0xFF071A35), Color(0xFF174A83), Color(0xFF071A35)],
    'ocean': [Color(0xFF063B57), Color(0xFF087E9B), Color(0xFF062B48)],
    'emerald': [Color(0xFF063D31), Color(0xFF0B8062), Color(0xFF052C25)],
    'royal': [Color(0xFF26124B), Color(0xFF6542A6), Color(0xFF21113E)],
    'sunset': [Color(0xFF642D1D), Color(0xFFB65B2C), Color(0xFF381B2A)],
    'mono': [Color(0xFF20242D), Color(0xFF525866), Color(0xFF171A20)],
  };

  Color _textColor() {
    final raw = banner.textColor.replaceFirst('#', '');
    final value = int.tryParse(raw, radix: 16);
    return value == null ? Colors.white : Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = _gradients[banner.colorPreset] ?? _gradients['navy']!;
    final textColor = _textColor();
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
      )),
      if (banner.mediaType == 'image' && banner.imageUrl.isNotEmpty)
        Image.network(banner.imageUrl, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      if (banner.mediaType == 'video' && (banner.mediaUrl?.isNotEmpty ?? false))
        _BillboardVideo(url: banner.mediaUrl!, posterUrl: banner.imageUrl),
      DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            colors.first.withOpacity(banner.overlayOpacity),
            Colors.black.withOpacity(banner.overlayOpacity * 0.55),
            Colors.transparent,
          ],
        ),
      )),
      Padding(
        padding: const EdgeInsets.all(20),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 270),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (banner.title?.isNotEmpty ?? false)
                  _AnimatedBillboardText(
                    text: banner.title!,
                    color: textColor,
                    animation: banner.textAnimation,
                    style: AppTextStyles.titleMedium(textColor).copyWith(
                      fontSize: 19, fontWeight: FontWeight.w800,
                      shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                    ),
                  ),
                if (banner.subtitle?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 7),
                  Text(banner.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall(textColor).copyWith(
                      shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                    )),
                ],
                if ((banner.title?.isNotEmpty ?? false) || (banner.subtitle?.isNotEmpty ?? false))
                  const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.94),
                    foregroundColor: colors.first,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () {
                    final destination = banner.deepLink;
                    if (destination != null && AppRoutes.routes.containsKey(destination)) {
                      Navigator.of(context).pushNamed(destination);
                    } else {
                      onLearnMore();
                    }
                  },
                  child: const Text('Explore'),
                ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

class _AnimatedBillboardText extends StatelessWidget {
  final String text;
  final Color color;
  final String animation;
  final TextStyle style;
  const _AnimatedBillboardText({
    required this.text, required this.color, required this.animation, required this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (animation == 'type') {
      return TweenAnimationBuilder<int>(
        key: ValueKey(text),
        tween: IntTween(begin: 0, end: text.length),
        duration: const Duration(milliseconds: 1500),
        builder: (context, count, _) => Text(text.substring(0, count), maxLines: 2,
            overflow: TextOverflow.ellipsis, style: style),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 700),
      transitionBuilder: (child, value) {
        if (animation == 'slide') {
          return SlideTransition(position: Tween<Offset>(
            begin: const Offset(0, 0.35), end: Offset.zero).animate(value), child: child);
        }
        if (animation == 'scale') {
          return ScaleTransition(scale: CurvedAnimation(parent: value, curve: Curves.easeOutBack), child: child);
        }
        return FadeTransition(opacity: value, child: child);
      },
      child: Text(text, key: ValueKey(text), maxLines: 2,
          overflow: TextOverflow.ellipsis, style: style),
    );
  }
}

class _BillboardVideo extends StatefulWidget {
  final String url;
  final String posterUrl;
  const _BillboardVideo({required this.url, required this.posterUrl});

  @override
  State<_BillboardVideo> createState() => _BillboardVideoState();
}

class _BillboardVideoState extends State<_BillboardVideo> {
  late VideoPlayerController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..setLooping(true)
      ..setVolume(0)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
        _controller.play();
      }).catchError((_) {});
  }

  @override
  void didUpdateWidget(covariant _BillboardVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller.dispose();
      _ready = false;
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..setLooping(true)
        ..setVolume(0)
        ..initialize().then((_) {
          if (!mounted) return;
          setState(() => _ready = true);
          _controller.play();
        }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return widget.posterUrl.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Image.network(widget.posterUrl, fit: BoxFit.cover);
    }
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: _controller.value.size.width,
        height: _controller.value.size.height,
        child: VideoPlayer(_controller),
      ),
    );
  }
}

/// Quick-access row. Reads `settings/dashboard`'s `cards` (kind ==
/// `quick_action`) via [DashboardConfigService.visibleCards] so an admin
/// can add/reorder/hide tiles remotely; falls back to the original five
/// static tiles — now with real taps — when no dashboard doc has been
/// published yet.
class _QuickAccessRow extends StatelessWidget {
  final void Function(String key, String? deepLink) onTileTap;
  final String? educationStage;
  final bool isAdmin;
  const _QuickAccessRow({required this.onTileTap, required this.educationStage, required this.isAdmin});

  static const _palette = [
    AppColors.primaryBlue,
    AppColors.secondaryIndigo,
    AppColors.accentGreen,
    AppColors.highlightOrange,
  ];

  @override
  Widget build(BuildContext context) {
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return StreamBuilder<DashboardConfigModel>(
      stream: DashboardConfigService.instance.watch(),
      builder: (context, snapshot) {
        final configuredCards = DashboardConfigService.instance
            .visibleCards()
            .where((c) => c.kind == 'quick_action' || c.kind == 'feature')
            .toList();

        final allowedFallback = HomeScreen._fallbackQuickAccess
            .where((item) => isAdmin ||
                (educationStage == 'prevarsity' && item.$1 != 'university') ||
                (educationStage == 'university' && !{'jamb', 'waec', 'neco'}.contains(item.$1)))
            .toList();
        final allowedConfigured = configuredCards.where((card) {
          if (isAdmin) return true;
          if (educationStage == 'university') return !{'jamb', 'waec', 'neco'}.contains(card.key);
          if (educationStage == 'prevarsity') return card.key != 'university';
          return false;
        }).toList();
        final useFallback = allowedConfigured.isEmpty;

        return SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: useFallback ? allowedFallback.length : allowedConfigured.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final String key;
              final String title;
              final IconData icon;
              final Color color;
              final String? deepLink;

              if (useFallback) {
                final item = allowedFallback[i];
                key = item.$1;
                title = switch (key) {
                  'university' => 'University',
                  'jamb' => 'JAMB',
                  'waec' => 'WAEC',
                  'neco' => 'NECO',
                  'ai_tutor' => 'AI Tutor',
                  _ => key,
                };
                icon = item.$2;
                color = item.$3;
                deepLink = null;
              } else {
                final card = allowedConfigured[i];
                key = card.key;
                title = card.title;
                icon = HomeScreen._iconByName[card.iconName] ?? Icons.widgets_rounded;
                color = _palette[i % _palette.length];
                deepLink = card.deepLink;
              }

              return SizedBox(
                width: 78,
                child: Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        onTap: () => onTileTap(key, deepLink),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Icon(icon, color: color),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall(bodyColor),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Replaces the hardcoded "Data Structures and Algorithms — 45%" card
/// with real, live content: the most recently published learning
/// materials, via [LearningMaterialRepository.watchRecentlyAdded]. No
/// fake progress bar is shown since no progress-tracking system exists
/// yet (see docs/ARCHITECTURE.md's Phase 4 note).
class _RecentMaterials extends StatelessWidget {
  final ValueChanged<LearningMaterialModel> onOpenMaterial;
  final String? audienceSegment;
  const _RecentMaterials({required this.onOpenMaterial, required this.audienceSegment});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return StreamBuilder<List<LearningMaterialModel>>(
      stream: LearningMaterialRepository().watchRecentlyAdded(limit: 3, audienceSegment: audienceSegment),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return CustomCard(
            child: Text(
              'Could not load recent materials: ${snapshot.error}',
              style: AppTextStyles.bodyMedium(bodyColor),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
          );
        }
        final materials = snapshot.data!;
        if (materials.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: EmptyView(
              message: 'No learning materials have been published yet.',
              icon: Icons.menu_book_outlined,
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < materials.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              CustomCard(
                onTap: () => onOpenMaterial(materials[i]),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: materials[i].type.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(materials[i].type.icon, color: materials[i].type.color),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            materials[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleMedium(textColor),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            materials[i].type.label,
                            style: AppTextStyles.bodySmall(bodyColor),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: bodyColor),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
