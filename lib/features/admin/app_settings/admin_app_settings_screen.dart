import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/storage_paths.dart';
import '../../../core/enums/user_role.dart';
import '../../../core/utils/result.dart';
import '../../../models/app_settings_models.dart';
import '../../../models/user_model.dart';
import '../../../repositories/settings_repository.dart';
import '../../../repositories/user_repository.dart';
import '../../../services/config/feature_flag_service.dart';
import '../../../services/config/branding_service.dart';
import '../../../services/firebase/auth_service.dart';
import '../../../services/firebase/storage_service.dart';
import '../../../shared/dialogs/app_dialog.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/lenora_brand_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

/// Admin → App Settings. Replaces the Stage 1 `FeaturePlaceholder` with
/// three real tabs over [AppSettingsRepository] / [FeatureFlagService].
///
/// `firestore.rules` requires `isSuperAdmin()` to write `settings/*` and
/// `feature_flags/*`, but only `isAdmin()` for `banners/*` — so Feature
/// Flags and Upload/App Config are gated to super admins here (matching
/// the rule, not looser than it), while Banners is open to any admin who
/// reached this screen.
class AdminAppSettingsScreen extends StatelessWidget {
  const AdminAppSettingsScreen({super.key});

  Future<void> _restoreAllSettings(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Restore all app settings?',
      message: 'This restores branding, dashboard layout, upload limits, app configuration, CBT settings and existing feature flags to their defaults. It does not delete users, learning content, records or billboard slides.',
      confirmLabel: 'Restore defaults',
    );
    if (confirmed != true) return;
    try {
      await AppSettingsRepository().restoreAdminDefaults();
      BrandingService.instance.start();
      if (context.mounted) AppSnackbar.success(context, 'All app settings restored to defaults.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Could not restore app settings: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService().currentUser?.uid;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('App Settings'),
          actions: [
            IconButton(
              tooltip: 'Restore all app settings',
              icon: const Icon(Icons.restart_alt_rounded),
              onPressed: () => _restoreAllSettings(context),
            ),
          ],
          bottom: const TabBar(tabs: [
            Tab(text: 'Feature Flags'),
            Tab(text: 'Banners'),
            Tab(text: 'Uploads & App'),
            Tab(text: 'Branding'),
          ]),
        ),
        body: StreamBuilder<UserModel?>(
          stream: uid == null ? const Stream.empty() : UserRepository().watchUser(uid),
          builder: (context, snapshot) {
            final isSuperAdmin = snapshot.data?.roles.contains(UserRole.superAdmin) ?? false;
            return TabBarView(
              children: [
                isSuperAdmin
                    ? const _FeatureFlagsTab()
                    : const _SuperAdminRequired(section: 'Feature Flags'),
                const _BannersTab(),
                isSuperAdmin
                    ? const _UploadsAndAppTab()
                    : const _SuperAdminRequired(section: 'Uploads & App Config'),
                isSuperAdmin ? const _BrandingTab() : const _SuperAdminRequired(section: 'Branding'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SuperAdminRequired extends StatelessWidget {
  final String section;
  const _SuperAdminRequired({required this.section});

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      message: '$section requires Super Admin access.',
      icon: Icons.lock_outline_rounded,
    );
  }
}

// ---------------------------------------------------------------------
// Branding
// ---------------------------------------------------------------------

class _BrandingTab extends StatefulWidget {
  const _BrandingTab();

  @override
  State<_BrandingTab> createState() => _BrandingTabState();
}

class _BrandingTabState extends State<_BrandingTab> {
  final _title = TextEditingController();
  final _tagline = TextEditingController();
  final _displayTitle = TextEditingController();
  final _displaySubtitle = TextEditingController();
  bool _hydrated = false;
  bool _saving = false;
  bool _displayEnabled = false;
  Uint8List? _logoBytes;
  String? _logoName;
  String? _logoUrl;
  Uint8List? _displayImageBytes;
  String? _displayImageName;
  String? _displayImageUrl;
  String _displayBackground = '#102747';
  String _displayTextColor = '#FFFFFF';
  String _displayAnimation = 'marquee';

  @override
  void dispose() {
    _title.dispose();
    _tagline.dispose();
    _displayTitle.dispose();
    _displaySubtitle.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read that logo image.');
      return;
    }
    setState(() {
      _logoBytes = file.bytes;
      _logoName = file.name;
    });
  }

  Future<void> _pickDisplayImage() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read that display image.');
      return;
    }
    setState(() {
      _displayImageBytes = file.bytes;
      _displayImageName = file.name;
    });
  }

  Future<void> _resetBranding() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Restore original Lenora branding?',
      message: 'This restores the built-in Lenora logo, original app name and tagline, and clears the dynamic identity display. Your uploaded image files are not deleted.',
      confirmLabel: 'Restore original',
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await BrandingService.instance.update(const BrandingSettingsModel());
      if (!mounted) return;
      setState(() {
        _title.text = 'Lenora';
        _tagline.text = 'Learn. Grow. Achieve.';
        _displayTitle.clear();
        _displaySubtitle.clear();
        _displayEnabled = false;
        _logoBytes = null;
        _logoName = null;
        _logoUrl = null;
        _displayImageBytes = null;
        _displayImageName = null;
        _displayImageUrl = null;
        _displayBackground = '#102747';
        _displayTextColor = '#FFFFFF';
        _displayAnimation = 'marquee';
        _saving = false;
      });
      AppSnackbar.success(context, 'Original Lenora branding restored.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnackbar.error(context, 'Could not restore branding: $e');
    }
  }

  Future<void> _save(BrandingSettingsModel current) async {
    setState(() => _saving = true);
    var logoUrl = _logoUrl ?? current.logoUrl;
    var displayImageUrl = _displayImageUrl ?? current.brandDisplayImageUrl;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    if (_logoBytes != null) {
      // Logos are prepared as transparent PNGs before upload. The app keeps
      // the supplied bytes unchanged so it never damages lettering or details.
      final safeName = (_logoName ?? 'lenora_logo.png').replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final result = await StorageService().uploadFile(
        path: 'banners/branding/${stamp}_$safeName',
        bytes: _logoBytes!,
        fileName: safeName,
      );
      if (result case Success(data: final url)) {
        logoUrl = url;
      } else if (result case Failure(message: final message)) {
        if (mounted) {
          setState(() => _saving = false);
          AppSnackbar.error(context, message);
        }
        return;
      }
    }
    if (_displayImageBytes != null && _displayImageName != null) {
      final result = await StorageService().uploadFile(
        path: 'banners/branding/${stamp}_display_${_displayImageName!}',
        bytes: _displayImageBytes!,
        fileName: _displayImageName!,
      );
      if (result case Success(data: final url)) {
        displayImageUrl = url;
      } else if (result case Failure(message: final message)) {
        if (mounted) {
          setState(() => _saving = false);
          AppSnackbar.error(context, message);
        }
        return;
      }
    }
    try {
      await BrandingService.instance.update(BrandingSettingsModel(
        appTitle: _title.text.trim().isEmpty ? 'Lenora' : _title.text.trim(),
        tagline: _tagline.text.trim().isEmpty ? 'Learn. Grow. Achieve.' : _tagline.text.trim(),
        logoUrl: logoUrl,
        splashImageUrl: current.splashImageUrl,
        primaryColorHex: current.primaryColorHex,
        secondaryColorHex: current.secondaryColorHex,
        accentColorHex: current.accentColorHex,
        announcementBannerIds: current.announcementBannerIds,
        brandDisplayEnabled: _displayEnabled,
        brandDisplayTitle: _displayTitle.text.trim(),
        brandDisplaySubtitle: _displaySubtitle.text.trim(),
        brandDisplayImageUrl: displayImageUrl,
        brandDisplayBackgroundHex: _displayBackground,
        brandDisplayTextColorHex: _displayTextColor,
        brandDisplayAnimation: _displayAnimation,
      ));
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'Could not save branding: $e');
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    AppSnackbar.success(context, 'App identity and dynamic display updated.');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BrandingSettingsModel>(
      stream: BrandingService.instance.watch(),
      initialData: BrandingService.instance.current,
      builder: (context, snapshot) {
        final branding = snapshot.data ?? BrandingService.instance.current;
        if (!_hydrated) {
          _title.text = branding.appTitle;
          _tagline.text = branding.tagline;
          _logoUrl = branding.logoUrl;
          _displayTitle.text = branding.brandDisplayTitle;
          _displaySubtitle.text = branding.brandDisplaySubtitle;
          _displayImageUrl = branding.brandDisplayImageUrl;
          _displayEnabled = branding.brandDisplayEnabled;
          _displayBackground = branding.brandDisplayBackgroundHex;
          _displayTextColor = branding.brandDisplayTextColorHex;
          _displayAnimation = branding.brandDisplayAnimation;
          _hydrated = true;
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CustomCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('App identity', style: AppTextStyles.titleMedium(
                    Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary)),
                const SizedBox(height: 8),
                if (_logoBytes != null)
                  const Text('New logo selected — plain edge background will be made transparent on save.')
                else if ((_logoUrl ?? '').isNotEmpty)
                  Image.network(_logoUrl!, height: 76, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 42))
                else
                  const LenoraBrandMark(height: 54, showTagline: true),
                TextButton.icon(
                  onPressed: _pickLogo,
                  icon: const Icon(Icons.upload_file_rounded),
                  label: Text(_logoBytes == null ? 'Upload logo (auto-remove plain background)' : 'Change logo'),
                ),
                const SizedBox(height: 8),
                AppTextField(controller: _title, hintText: 'App name'),
                const SizedBox(height: 12),
                AppTextField(controller: _tagline, hintText: 'Tagline'),
                const SizedBox(height: 16),
                const Divider(),
                Text('Dynamic identity display', style: AppTextStyles.titleMedium(
                    Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary)),
                const SizedBox(height: 4),
                const Text('Create a seasonal strip or announcement below the logo. Changes appear across the app without another APK.'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show dynamic display'),
                  value: _displayEnabled,
                  onChanged: (value) => setState(() => _displayEnabled = value),
                ),
                AppTextField(controller: _displayTitle, hintText: 'Display headline (e.g. Merry Christmas)'),
                const SizedBox(height: 10),
                AppTextField(controller: _displaySubtitle, hintText: 'Supporting message (optional)'),
                const SizedBox(height: 8),
                if (_displayImageBytes != null)
                  Image.memory(_displayImageBytes!, height: 100, width: double.infinity, fit: BoxFit.cover)
                else if ((_displayImageUrl ?? '').isNotEmpty)
                  Image.network(_displayImageUrl!, height: 100, width: double.infinity, fit: BoxFit.cover),
                TextButton.icon(
                  onPressed: _pickDisplayImage,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(_displayImageBytes == null ? 'Upload display background' : 'Change display background'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _displayBackground,
                  decoration: const InputDecoration(labelText: 'Display background colour'),
                  items: const [
                    DropdownMenuItem(value: '#102747', child: Text('Midnight navy')),
                    DropdownMenuItem(value: '#0B6B57', child: Text('Evergreen / Christmas')),
                    DropdownMenuItem(value: '#6B2338', child: Text('Burgundy')),
                    DropdownMenuItem(value: '#4B3478', child: Text('Royal purple')),
                    DropdownMenuItem(value: '#F2E8D5', child: Text('Warm ivory')),
                  ],
                  onChanged: (value) => setState(() => _displayBackground = value ?? '#102747'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _displayTextColor,
                  decoration: const InputDecoration(labelText: 'Display text colour'),
                  items: const [
                    DropdownMenuItem(value: '#FFFFFF', child: Text('White')),
                    DropdownMenuItem(value: '#FFD166', child: Text('Gold')),
                    DropdownMenuItem(value: '#102747', child: Text('Navy')),
                  ],
                  onChanged: (value) => setState(() => _displayTextColor = value ?? '#FFFFFF'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _displayAnimation,
                  decoration: const InputDecoration(labelText: 'Display transition'),
                  items: const [
                    DropdownMenuItem(value: 'fade', child: Text('Fade')),
                    DropdownMenuItem(value: 'slide', child: Text('Slide')),
                    DropdownMenuItem(value: 'zoom', child: Text('Zoom')),
                    DropdownMenuItem(value: 'marquee', child: Text('News ticker — continuous horizontal scroll')),
                    DropdownMenuItem(value: 'bounce', child: Text('Bounce')),
                    DropdownMenuItem(value: 'pulse', child: Text('Pulse')),
                    DropdownMenuItem(value: 'sway', child: Text('Gentle sway')),
                  ],
                  onChanged: (value) => setState(() => _displayAnimation = value ?? 'fade'),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _resetBranding,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Restore original Lenora logo & branding'),
                ),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: 'Save branding and display',
                  isLoading: _saving,
                  onPressed: () => _save(branding),
                ),
              ],
            )),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------
// Feature Flags
// ---------------------------------------------------------------------

class _FeatureFlagsTab extends StatelessWidget {
  const _FeatureFlagsTab();

  static const _labels = {
    FeatureKeys.aiTutor: 'AI Tutor',
    FeatureKeys.community: 'Community',
    FeatureKeys.marketplace: 'Marketplace',
    FeatureKeys.scholarships: 'Scholarships',
    FeatureKeys.jamb: 'JAMB Prep',
    FeatureKeys.waec: 'WAEC Prep',
    FeatureKeys.neco: 'NECO Prep',
    FeatureKeys.cbt: 'CBT / Exams',
    FeatureKeys.parentsPortal: 'Parents Portal',
    FeatureKeys.professionalExams: 'Professional Exams',
  };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, FeatureFlagModel>>(
      stream: FeatureFlagService.instance.watchAll(),
      builder: (context, snapshot) {
        final flags = snapshot.data ?? {};
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _labels.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final key = _labels.keys.elementAt(i);
            final label = _labels[key]!;
            final existing = flags[key];
            final isEnabled = existing?.isEnabled ?? true; // fail-open, matches FeatureFlagService default

            return CustomCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: AppTextStyles.titleMedium(
                            Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary)),
                        if (existing == null)
                          Text('No flag document yet — defaults to enabled',
                              style: AppTextStyles.bodySmall(
                                  Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  Switch(
                    value: isEnabled,
                    onChanged: (value) => FeatureFlagService.instance.updateFlag(FeatureFlagModel(
                      featureKey: key,
                      label: label,
                      isEnabled: value,
                      enabledForInstitutionIds: existing?.enabledForInstitutionIds ?? const {},
                      minAppVersion: existing?.minAppVersion,
                      description: existing?.description,
                    )),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------
// Banners
// ---------------------------------------------------------------------

class _BannersTab extends StatefulWidget {
  const _BannersTab();

  @override
  State<_BannersTab> createState() => _BannersTabState();
}

class _BannersTabState extends State<_BannersTab> {
  bool _bulkUploading = false;

  Future<void> _bulkAddImages() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || !mounted) return;
    setState(() => _bulkUploading = true);
    var added = 0;
    for (final file in picked.files) {
      if (file.bytes == null) continue;
      final id = BannerRepository().newId();
      final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final uploaded = await StorageService().uploadFile(
        path: StoragePaths.appBanner(id, safeName),
        bytes: file.bytes!,
        fileName: safeName,
      );
      if (uploaded case Success(data: final url)) {
        try {
          await BannerRepository().saveBanner(BannerModel(
            bannerId: id,
            imageUrl: url,
            mediaType: 'image',
            title: file.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
            ctaLabel: 'Explore',
            isActive: true,
            order: DateTime.now().millisecondsSinceEpoch ~/ 1000 + added,
          ));
          added++;
        } catch (_) {
          // Continue uploading the remaining selected slides.
        }
      }
    }
    if (!mounted) return;
    setState(() => _bulkUploading = false);
    AppSnackbar.success(
      context,
      'Added $added of ${picked.files.length} billboard slides. Edit each slide to configure its actions and schedule.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<BannerModel>>(
        stream: BannerRepository().watchAllForAdmin(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(message: 'Could not load banners: ${snapshot.error}');
          }
          if (!snapshot.hasData) return const LoadingView();
          final banners = snapshot.data!;
          if (banners.isEmpty) {
            return const EmptyView(
              message: 'No banners yet.',
              icon: Icons.view_carousel_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: banners.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _BannerTile(banner: banners[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: _bulkUploading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.add_rounded),
        label: Text(_bulkUploading ? 'Uploading…' : 'Add banner'),
        onPressed: _bulkUploading
            ? null
            : () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const _BannerEditorSheet(),
                ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: OutlinedButton.icon(
          onPressed: _bulkUploading ? null : _bulkAddImages,
          icon: const Icon(Icons.collections_outlined),
          label: const Text('Upload multiple billboard images'),
        ),
      ),
    );
  }
}

class _BannerTile extends StatelessWidget {
  final BannerModel banner;
  const _BannerTile({required this.banner});

  Future<void> _delete(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Delete banner?',
      message: 'This removes it from the home screen immediately.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed == true) await BannerRepository().removeBanner(banner);
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return CustomCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: banner.imageUrl.isEmpty
                ? Container(width: 56, height: 56, color: AppColors.primaryBlue.withOpacity(0.1))
                : Image.network(banner.imageUrl, width: 56, height: 56, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(banner.title ?? '(untitled)', style: AppTextStyles.titleMedium(textColor)),
          ),
          IconButton(
            tooltip: 'Edit slide',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => _BannerEditorSheet(banner: banner),
            ),
          ),
          Switch(
            value: banner.isActive,
            onChanged: (value) => BannerRepository().saveBanner(
              BannerModel(
                bannerId: banner.bannerId,
                imageUrl: banner.imageUrl,
                mediaUrl: banner.mediaUrl,
                mediaType: banner.mediaType,
                title: banner.title,
                subtitle: banner.subtitle,
                deepLink: banner.deepLink,
                externalUrl: banner.externalUrl,
                ctaLabel: banner.ctaLabel,
                secondaryCtaLabel: banner.secondaryCtaLabel,
                secondaryExternalUrl: banner.secondaryExternalUrl,
                secondaryDeepLink: banner.secondaryDeepLink,
                textAnimation: banner.textAnimation,
                transitionStyle: banner.transitionStyle,
                colorPreset: banner.colorPreset,
                textColor: banner.textColor,
                overlayOpacity: banner.overlayOpacity,
                durationSeconds: banner.durationSeconds,
                order: banner.order,
                isActive: value,
                startsAt: banner.startsAt,
                endsAt: banner.endsAt,
              ),
              previous: banner,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
            onPressed: () => _delete(context),
          ),
        ],
      ),
    );
  }
}

class _BannerEditorSheet extends StatefulWidget {
  final BannerModel? banner;
  const _BannerEditorSheet({this.banner});

  @override
  State<_BannerEditorSheet> createState() => _BannerEditorSheetState();
}

class _BannerEditorSheetState extends State<_BannerEditorSheet> {
  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();
  final _deepLinkController = TextEditingController();
  final _externalUrlController = TextEditingController();
  final _ctaLabelController = TextEditingController(text: 'Explore');
  final _secondaryCtaLabelController = TextEditingController();
  final _secondaryExternalUrlController = TextEditingController();
  final _secondaryDeepLinkController = TextEditingController();
  Uint8List? _imageBytes;
  String? _imageFileName;
  Uint8List? _videoBytes;
  String? _videoFileName;
  String _mediaType = 'image';
  String _textAnimation = 'fade';
  String _transitionStyle = 'fade';
  String _colorPreset = 'navy';
  String _textColor = '#FFFFFF';
  double _overlayOpacity = 0.42;
  int _durationSeconds = 6;
  bool _saving = false;
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _isActive = true;
  late final TextEditingController _orderController;

  @override
  void initState() {
    super.initState();
    final banner = widget.banner;
    _orderController = TextEditingController(text: '${banner?.order ?? 0}');
    if (banner != null) {
      _titleController.text = banner.title ?? '';
      _subtitleController.text = banner.subtitle ?? '';
      _deepLinkController.text = banner.deepLink ?? '';
      _externalUrlController.text = banner.externalUrl ?? '';
      _ctaLabelController.text = banner.ctaLabel;
      _secondaryCtaLabelController.text = banner.secondaryCtaLabel ?? '';
      _secondaryExternalUrlController.text = banner.secondaryExternalUrl ?? '';
      _secondaryDeepLinkController.text = banner.secondaryDeepLink ?? '';
      _mediaType = banner.mediaType;
      _textAnimation = banner.textAnimation;
      _transitionStyle = banner.transitionStyle;
      _colorPreset = banner.colorPreset;
      _textColor = banner.textColor;
      _overlayOpacity = banner.overlayOpacity;
      _durationSeconds = banner.durationSeconds;
      _startsAt = banner.startsAt;
      _endsAt = banner.endsAt;
      _isActive = banner.isActive;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _deepLinkController.dispose();
    _externalUrlController.dispose();
    _ctaLabelController.dispose();
    _secondaryCtaLabelController.dispose();
    _secondaryExternalUrlController.dispose();
    _secondaryDeepLinkController.dispose();
    _orderController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read the selected image. Choose it again.');
      return;
    }
    setState(() {
      _imageBytes = file.bytes;
      _imageFileName = file.name;
    });
  }

  Future<void> _pickVideo() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.video, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read the selected video. Choose it again.');
      return;
    }
    setState(() {
      _videoBytes = file.bytes;
      _videoFileName = file.name;
    });
  }

  Future<String?> _upload(Uint8List bytes, String name, String bannerId) async {
    final result = await StorageService().uploadFile(
      path: StoragePaths.appBanner(bannerId, name),
      bytes: bytes,
      fileName: name,
    );
    if (result case Success(data: final url)) return url;
    if (result case Failure(message: final message)) {
      if (mounted) AppSnackbar.error(context, message);
    }
    return null;
  }

  bool _isSupportedWebUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        uri.host.contains('.');
  }

  Future<void> _save() async {
    if (_mediaType == 'image' && _imageBytes == null) {
      AppSnackbar.error(context, 'Choose an image for this billboard slide.');
      return;
    }
    if (_mediaType == 'video' && (_videoBytes == null || _imageBytes == null)) {
      AppSnackbar.error(context, 'Choose a video and its poster image.');
      return;
    }
    if (_mediaType == 'text' && _titleController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Add a title for this text-only slide.');
      return;
    }
    final primaryUrl = _externalUrlController.text.trim();
    final primaryRoute = _deepLinkController.text.trim();
    if (primaryUrl.isEmpty && primaryRoute.isEmpty) {
      AppSnackbar.error(context, 'Add a destination URL or an internal app route for the primary action button.');
      return;
    }
    if (primaryUrl.isNotEmpty && !_isSupportedWebUrl(primaryUrl)) {
      AppSnackbar.error(context, 'Enter a valid external URL beginning with https:// or http://.');
      return;
    }
    final secondaryLabel = _secondaryCtaLabelController.text.trim();
    final secondaryUrl = _secondaryExternalUrlController.text.trim();
    final secondaryRoute = _secondaryDeepLinkController.text.trim();
    if (secondaryLabel.isNotEmpty && secondaryUrl.isEmpty && secondaryRoute.isEmpty) {
      AppSnackbar.error(context, 'Add a destination URL or internal route for the second action button.');
      return;
    }
    if (secondaryUrl.isNotEmpty && !_isSupportedWebUrl(secondaryUrl)) {
      AppSnackbar.error(context, 'Enter a valid second external URL beginning with https:// or http://.');
      return;
    }
    setState(() => _saving = true);
    final bannerId = widget.banner?.bannerId ?? BannerRepository().newId();
    var imageUrl = widget.banner?.imageUrl ?? '';
    String? mediaUrl = widget.banner?.mediaUrl;
    if (_imageBytes != null && _imageFileName != null) {
      final uploaded = await _upload(_imageBytes!, _imageFileName!, bannerId);
      if (uploaded == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      imageUrl = uploaded;
    }
    if (_mediaType == 'video' && _videoBytes != null && _videoFileName != null) {
      mediaUrl = await _upload(_videoBytes!, _videoFileName!, bannerId);
      if (mediaUrl == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
    }
    try {
      await BannerRepository().saveBanner(BannerModel(
        bannerId: bannerId,
        imageUrl: imageUrl,
        mediaUrl: mediaUrl,
        mediaType: _mediaType,
        title: _titleController.text.trim().isEmpty ? null : _titleController.text.trim(),
        subtitle: _subtitleController.text.trim().isEmpty ? null : _subtitleController.text.trim(),
        deepLink: _deepLinkController.text.trim().isEmpty ? null : _deepLinkController.text.trim(),
        externalUrl: _externalUrlController.text.trim().isEmpty ? null : _externalUrlController.text.trim(),
        ctaLabel: _ctaLabelController.text.trim().isEmpty ? 'Explore' : _ctaLabelController.text.trim(),
        secondaryCtaLabel: _secondaryCtaLabelController.text.trim().isEmpty ? null : _secondaryCtaLabelController.text.trim(),
        secondaryExternalUrl: _secondaryExternalUrlController.text.trim().isEmpty ? null : _secondaryExternalUrlController.text.trim(),
        secondaryDeepLink: _secondaryDeepLinkController.text.trim().isEmpty ? null : _secondaryDeepLinkController.text.trim(),
        textAnimation: _textAnimation,
        transitionStyle: _transitionStyle,
        colorPreset: _colorPreset,
        textColor: _textColor,
        overlayOpacity: _overlayOpacity,
        durationSeconds: _durationSeconds,
        order: int.tryParse(_orderController.text.trim()) ?? 0,
        isActive: _isActive,
        startsAt: _startsAt,
        endsAt: _endsAt,
      ), previous: widget.banner);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'Could not save billboard slide: $e');
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _pickSchedule({required bool isStart}) async {
    final current = isStart ? _startsAt : _endsAt;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!isStart && _startsAt != null && selected.isBefore(_startsAt!)) {
      AppSnackbar.error(context, 'End time must be after the start time.');
      return;
    }
    if (isStart && _endsAt != null && selected.isAfter(_endsAt!)) {
      AppSnackbar.error(context, 'Start time must be before the end time.');
      return;
    }
    setState(() { if (isStart) { _startsAt = selected; } else { _endsAt = selected; } });
  }

  Widget _choice(String label, String value, List<DropdownMenuItem<String>> items,
      ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(labelText: label),
      items: items,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.banner == null ? 'New Billboard Slide' : 'Edit Billboard Slide', style: AppTextStyles.headlineLarge(
                Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text('Build an image, video, or animated text promotion for the home dashboard.'),
            const SizedBox(height: 14),
            _choice('Slide content', _mediaType, const [
              DropdownMenuItem(value: 'image', child: Text('Image billboard')),
              DropdownMenuItem(value: 'video', child: Text('Video billboard')),
              DropdownMenuItem(value: 'text', child: Text('Animated text only')),
            ], (v) => setState(() => _mediaType = v ?? 'image')),
            if (_imageBytes != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_imageBytes!, height: 120, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            if (_mediaType != 'text')
              TextButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(_imageBytes == null
                    ? (_mediaType == 'video' ? 'Choose video poster image' : 'Choose billboard image')
                    : 'Change poster / image'),
              ),
            if (_mediaType == 'video')
              TextButton.icon(
                onPressed: _pickVideo,
                icon: const Icon(Icons.video_library_outlined),
                label: Text(_videoFileName ?? 'Choose video file'),
              ),
            const SizedBox(height: 8),
            AppTextField(controller: _titleController, hintText: 'Headline / title'),
            const SizedBox(height: 12),
            AppTextField(controller: _subtitleController, hintText: 'Supporting text (optional)'),
            const SizedBox(height: 12),
            const SizedBox(height: 18),
            Text('PRIMARY ACTION BUTTON', style: AppTextStyles.titleMedium(Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 8),
            AppTextField(controller: _ctaLabelController, hintText: 'Action button title (e.g. Buy Now, Apply Now)'),
            const SizedBox(height: 12),
            AppTextField(controller: _externalUrlController, hintText: 'Destination website URL (https://example.com)'),
            const SizedBox(height: 4),
            const Text('Enter the full website link that should open when this button is tapped.'),
            const SizedBox(height: 10),
            AppTextField(controller: _deepLinkController, hintText: 'Internal Lenora route (optional alternative)'),
            const SizedBox(height: 18),
            Text('SECOND ACTION BUTTON (OPTIONAL)', style: AppTextStyles.titleMedium(Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 8),
            AppTextField(controller: _secondaryCtaLabelController, hintText: 'Second action button title (e.g. View Details)'),
            const SizedBox(height: 12),
            AppTextField(controller: _secondaryExternalUrlController, hintText: 'Second destination website URL (https://example.com)'),
            const SizedBox(height: 4),
            const Text('This link opens when the second button is tapped.'),
            const SizedBox(height: 10),
            AppTextField(controller: _secondaryDeepLinkController, hintText: 'Second internal Lenora route (optional alternative)'),
            const SizedBox(height: 12),
            _choice('Text entrance effect', _textAnimation, const [
              DropdownMenuItem(value: 'fade', child: Text('Fade in')),
              DropdownMenuItem(value: 'slide', child: Text('Slide in')),
              DropdownMenuItem(value: 'scale', child: Text('Zoom in')),
              DropdownMenuItem(value: 'type', child: Text('Typing effect')),
            ], (v) => setState(() => _textAnimation = v ?? 'fade')),
            const SizedBox(height: 12),
            _choice('Slide transition', _transitionStyle, const [
              DropdownMenuItem(value: 'fade', child: Text('Cross fade')),
              DropdownMenuItem(value: 'slide', child: Text('Slide')),
              DropdownMenuItem(value: 'scale', child: Text('Zoom')),
            ], (v) => setState(() => _transitionStyle = v ?? 'fade')),
            const SizedBox(height: 12),
            _choice('Color grading', _colorPreset, const [
              DropdownMenuItem(value: 'navy', child: Text('Midnight navy')),
              DropdownMenuItem(value: 'ocean', child: Text('Ocean blue')),
              DropdownMenuItem(value: 'emerald', child: Text('Emerald green')),
              DropdownMenuItem(value: 'royal', child: Text('Royal purple')),
              DropdownMenuItem(value: 'sunset', child: Text('Warm sunset')),
              DropdownMenuItem(value: 'mono', child: Text('Monochrome')),
            ], (v) => setState(() => _colorPreset = v ?? 'navy')),
            const SizedBox(height: 12),
            _choice('Headline color', _textColor, const [
              DropdownMenuItem(value: '#FFFFFF', child: Text('White')),
              DropdownMenuItem(value: '#FFD166', child: Text('Warm gold')),
              DropdownMenuItem(value: '#C8F1FF', child: Text('Ice blue')),
            ], (v) => setState(() => _textColor = v ?? '#FFFFFF')),
            const SizedBox(height: 8),
            Text('Overlay strength: ${(_overlayOpacity * 100).round()}%'),
            Slider(value: _overlayOpacity, min: 0, max: 0.9,
                onChanged: (v) => setState(() => _overlayOpacity = v)),
            Text('Slide duration: $_durationSeconds seconds'),
            Slider(value: _durationSeconds.toDouble(), min: 3, max: 30, divisions: 27,
                onChanged: (v) => setState(() => _durationSeconds = v.round())),
            const SizedBox(height: 12),
            TextField(
              controller: _orderController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Display order', helperText: 'Lower numbers appear first.'),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Publish this slide'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start displaying'),
              subtitle: Text(_startsAt == null ? 'Immediately' : _startsAt!.toLocal().toString()),
              trailing: const Icon(Icons.schedule),
              onTap: () => _pickSchedule(isStart: true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Stop displaying'),
              subtitle: Text(_endsAt == null ? 'No end date' : _endsAt!.toLocal().toString()),
              trailing: const Icon(Icons.event_busy_outlined),
              onTap: () => _pickSchedule(isStart: false),
            ),
            if (_startsAt != null || _endsAt != null)
              TextButton(
                onPressed: () => setState(() { _startsAt = null; _endsAt = null; }),
                child: const Text('Clear schedule'),
              ),
            const SizedBox(height: 16),
            PrimaryButton(label: widget.banner == null ? 'Publish billboard slide' : 'Save changes', isLoading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Uploads & App Config
// ---------------------------------------------------------------------

class _UploadsAndAppTab extends StatelessWidget {
  const _UploadsAndAppTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _UploadSettingsCard(),
        SizedBox(height: 16),
        _AppConfigCard(),
      ],
    );
  }
}

class _UploadSettingsCard extends StatefulWidget {
  const _UploadSettingsCard();

  @override
  State<_UploadSettingsCard> createState() => _UploadSettingsCardState();
}

class _UploadSettingsCardState extends State<_UploadSettingsCard> {
  final _maxSizeController = TextEditingController();
  final _extensionsController = TextEditingController();
  final _concurrentController = TextEditingController();
  bool _backgroundEnabled = false;
  bool _saving = false;
  UploadSettingsModel? _loaded;

  void _hydrate(UploadSettingsModel model) {
    if (_loaded != null) return; // only seed controllers once per live doc
    _loaded = model;
    _maxSizeController.text = model.maxFileSizeMb.toString();
    _extensionsController.text = model.allowedExtensions.join(', ');
    _concurrentController.text = model.maxConcurrentUploads.toString();
    _backgroundEnabled = model.backgroundUploadsEnabled;
  }

  Future<void> _save() async {
    if (_loaded == null) return;
    setState(() => _saving = true);
    final updated = UploadSettingsModel(
      maxFileSizeMb: int.tryParse(_maxSizeController.text.trim()) ?? _loaded!.maxFileSizeMb,
      allowedExtensions: _extensionsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      maxConcurrentUploads: int.tryParse(_concurrentController.text.trim()) ?? _loaded!.maxConcurrentUploads,
      backgroundUploadsEnabled: _backgroundEnabled,
    );
    await AppSettingsRepository().saveUploadSettings(updated, previous: _loaded);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _loaded = updated;
    });
    AppSnackbar.success(context, 'Upload settings saved.');
  }

  @override
  void dispose() {
    _maxSizeController.dispose();
    _extensionsController.dispose();
    _concurrentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return StreamBuilder<UploadSettingsModel>(
      stream: AppSettingsRepository().watchUploadSettings(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const CustomCard(child: LoadingView());
        }
        _hydrate(snapshot.data!);

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Upload Limits', style: AppTextStyles.titleMedium(textColor)),
              const SizedBox(height: 12),
              AppTextField(
                controller: _maxSizeController,
                hintText: 'Max file size (MB)',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              AppTextField(controller: _extensionsController, hintText: 'Allowed extensions (comma-separated)'),
              const SizedBox(height: 10),
              AppTextField(
                controller: _concurrentController,
                hintText: 'Max concurrent uploads',
                keyboardType: TextInputType.number,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Background uploads'),
                value: _backgroundEnabled,
                onChanged: (v) => setState(() => _backgroundEnabled = v),
              ),
              const SizedBox(height: 8),
              PrimaryButton(label: 'Save upload settings', isLoading: _saving, onPressed: _save),
            ],
          ),
        );
      },
    );
  }
}

class _AppConfigCard extends StatefulWidget {
  const _AppConfigCard();

  @override
  State<_AppConfigCard> createState() => _AppConfigCardState();
}

class _AppConfigCardState extends State<_AppConfigCard> {
  final _messageController = TextEditingController();
  final _minVersionController = TextEditingController();
  final _latestVersionController = TextEditingController();
  bool _maintenanceMode = false;
  bool _saving = false;
  AppConfigModel? _loaded;

  void _hydrate(AppConfigModel model) {
    if (_loaded != null) return;
    _loaded = model;
    _messageController.text = model.maintenanceMessage ?? '';
    _minVersionController.text = model.minSupportedVersion ?? '';
    _latestVersionController.text = model.latestVersion ?? '';
    _maintenanceMode = model.maintenanceMode;
  }

  Future<void> _save() async {
    if (_loaded == null) return;
    setState(() => _saving = true);
    final updated = AppConfigModel(
      maintenanceMode: _maintenanceMode,
      maintenanceMessage: _messageController.text.trim().isEmpty ? null : _messageController.text.trim(),
      minSupportedVersion: _minVersionController.text.trim().isEmpty ? null : _minVersionController.text.trim(),
      latestVersion: _latestVersionController.text.trim().isEmpty ? null : _latestVersionController.text.trim(),
    );
    await AppSettingsRepository().saveAppConfig(updated, previous: _loaded);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _loaded = updated;
    });
    AppSnackbar.success(context, 'App settings saved.');
  }

  @override
  void dispose() {
    _messageController.dispose();
    _minVersionController.dispose();
    _latestVersionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return StreamBuilder<AppConfigModel>(
      stream: AppSettingsRepository().watchAppConfig(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const CustomCard(child: LoadingView());
        }
        _hydrate(snapshot.data!);

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('App Config', style: AppTextStyles.titleMedium(textColor)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Maintenance mode'),
                value: _maintenanceMode,
                onChanged: (v) => setState(() => _maintenanceMode = v),
              ),
              AppTextField(controller: _messageController, hintText: 'Maintenance message (optional)'),
              const SizedBox(height: 10),
              AppTextField(controller: _minVersionController, hintText: 'Minimum supported version (optional)'),
              const SizedBox(height: 10),
              AppTextField(controller: _latestVersionController, hintText: 'Latest version (optional)'),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Save app settings', isLoading: _saving, onPressed: _save),
            ],
          ),
        );
      },
    );
  }
}
), ''),
            ctaLabel: 'Explore',
            isActive: true,
            order: DateTime.now().millisecondsSinceEpoch ~/ 1000 + added,
          ));
          added++;
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() => _bulkUploading = false);
    AppSnackbar.success(context, 'Added $added of ${picked.files.length} billboard slides. Edit each slide to configure its button and schedule.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<BannerModel>>(
        stream: BannerRepository().watchAllForAdmin(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(message: 'Could not load banners: ${snapshot.error}');
          }
          if (!snapshot.hasData) return const LoadingView();
          final banners = snapshot.data!;
          if (banners.isEmpty) {
            return const EmptyView(message: 'No banners yet.', icon: Icons.view_carousel_outlined);
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: banners.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _BannerTile(banner: banners[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add banner'),
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (_) => const _BannerEditorSheet(),
        ),
      ),
    );
  }
}

class _BannerTile extends StatelessWidget {
  final BannerModel banner;
  const _BannerTile({required this.banner});

  Future<void> _delete(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Delete banner?',
      message: 'This removes it from the home screen immediately.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed == true) await BannerRepository().removeBanner(banner);
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return CustomCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: banner.imageUrl.isEmpty
                ? Container(width: 56, height: 56, color: AppColors.primaryBlue.withOpacity(0.1))
                : Image.network(banner.imageUrl, width: 56, height: 56, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(banner.title ?? '(untitled)', style: AppTextStyles.titleMedium(textColor)),
          ),
          IconButton(
            tooltip: 'Edit slide',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => _BannerEditorSheet(banner: banner),
            ),
          ),
          Switch(
            value: banner.isActive,
            onChanged: (value) => BannerRepository().saveBanner(
              BannerModel(
                bannerId: banner.bannerId,
                imageUrl: banner.imageUrl,
                mediaUrl: banner.mediaUrl,
                mediaType: banner.mediaType,
                title: banner.title,
                subtitle: banner.subtitle,
                deepLink: banner.deepLink,
                externalUrl: banner.externalUrl,
                ctaLabel: banner.ctaLabel,
                textAnimation: banner.textAnimation,
                transitionStyle: banner.transitionStyle,
                colorPreset: banner.colorPreset,
                textColor: banner.textColor,
                overlayOpacity: banner.overlayOpacity,
                durationSeconds: banner.durationSeconds,
                order: banner.order,
                isActive: value,
                startsAt: banner.startsAt,
                endsAt: banner.endsAt,
              ),
              previous: banner,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
            onPressed: () => _delete(context),
          ),
        ],
      ),
    );
  }
}

class _BannerEditorSheet extends StatefulWidget {
  final BannerModel? banner;
  const _BannerEditorSheet({this.banner});

  @override
  State<_BannerEditorSheet> createState() => _BannerEditorSheetState();
}

class _BannerEditorSheetState extends State<_BannerEditorSheet> {
  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();
  final _deepLinkController = TextEditingController();
  final _externalUrlController = TextEditingController();
  final _ctaLabelController = TextEditingController(text: 'Explore');
  Uint8List? _imageBytes;
  String? _imageFileName;
  Uint8List? _videoBytes;
  String? _videoFileName;
  String _mediaType = 'image';
  String _textAnimation = 'fade';
  String _transitionStyle = 'fade';
  String _colorPreset = 'navy';
  String _textColor = '#FFFFFF';
  double _overlayOpacity = 0.42;
  int _durationSeconds = 6;
  bool _saving = false;
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _isActive = true;
  late final TextEditingController _orderController;

  @override
  void initState() {
    super.initState();
    final banner = widget.banner;
    _orderController = TextEditingController(text: '${banner?.order ?? 0}');
    if (banner != null) {
      _titleController.text = banner.title ?? '';
      _subtitleController.text = banner.subtitle ?? '';
      _deepLinkController.text = banner.deepLink ?? '';
      _externalUrlController.text = banner.externalUrl ?? '';
      _ctaLabelController.text = banner.ctaLabel;
      _mediaType = banner.mediaType;
      _textAnimation = banner.textAnimation;
      _transitionStyle = banner.transitionStyle;
      _colorPreset = banner.colorPreset;
      _textColor = banner.textColor;
      _overlayOpacity = banner.overlayOpacity;
      _durationSeconds = banner.durationSeconds;
      _startsAt = banner.startsAt;
      _endsAt = banner.endsAt;
      _isActive = banner.isActive;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _deepLinkController.dispose();
    _externalUrlController.dispose();
    _ctaLabelController.dispose();
    _orderController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read the selected image. Choose it again.');
      return;
    }
    setState(() {
      _imageBytes = file.bytes;
      _imageFileName = file.name;
    });
  }

  Future<void> _pickVideo() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.video, withData: true);
    if (picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null) {
      AppSnackbar.error(context, 'Could not read the selected video. Choose it again.');
      return;
    }
    setState(() {
      _videoBytes = file.bytes;
      _videoFileName = file.name;
    });
  }

  Future<String?> _upload(Uint8List bytes, String name, String bannerId) async {
    final result = await StorageService().uploadFile(
      path: StoragePaths.appBanner(bannerId, name),
      bytes: bytes,
      fileName: name,
    );
    if (result case Success(data: final url)) return url;
    if (result case Failure(message: final message)) {
      if (mounted) AppSnackbar.error(context, message);
    }
    return null;
  }

  Future<void> _save() async {
    if (_mediaType == 'image' && _imageBytes == null) {
      AppSnackbar.error(context, 'Choose an image for this billboard slide.');
      return;
    }
    if (_mediaType == 'video' && (_videoBytes == null || _imageBytes == null)) {
      AppSnackbar.error(context, 'Choose a video and its poster image.');
      return;
    }
    if (_mediaType == 'text' && _titleController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Add a title for this text-only slide.');
      return;
    }
    setState(() => _saving = true);
    final bannerId = widget.banner?.bannerId ?? BannerRepository().newId();
    var imageUrl = widget.banner?.imageUrl ?? '';
    String? mediaUrl = widget.banner?.mediaUrl;
    if (_imageBytes != null && _imageFileName != null) {
      final uploaded = await _upload(_imageBytes!, _imageFileName!, bannerId);
      if (uploaded == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      imageUrl = uploaded;
    }
    if (_mediaType == 'video' && _videoBytes != null && _videoFileName != null) {
      mediaUrl = await _upload(_videoBytes!, _videoFileName!, bannerId);
      if (mediaUrl == null) {
        if (mounted) setState(() => _saving = false);
        return;
      }
    }
    try {
      await BannerRepository().saveBanner(BannerModel(
        bannerId: bannerId,
        imageUrl: imageUrl,
        mediaUrl: mediaUrl,
        mediaType: _mediaType,
        title: _titleController.text.trim().isEmpty ? null : _titleController.text.trim(),
        subtitle: _subtitleController.text.trim().isEmpty ? null : _subtitleController.text.trim(),
        deepLink: _deepLinkController.text.trim().isEmpty ? null : _deepLinkController.text.trim(),
        externalUrl: _externalUrlController.text.trim().isEmpty ? null : _externalUrlController.text.trim(),
        ctaLabel: _ctaLabelController.text.trim().isEmpty ? 'Explore' : _ctaLabelController.text.trim(),
        textAnimation: _textAnimation,
        transitionStyle: _transitionStyle,
        colorPreset: _colorPreset,
        textColor: _textColor,
        overlayOpacity: _overlayOpacity,
        durationSeconds: _durationSeconds,
        order: int.tryParse(_orderController.text.trim()) ?? 0,
        isActive: _isActive,
        startsAt: _startsAt,
        endsAt: _endsAt,
      ), previous: widget.banner);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'Could not save billboard slide: $e');
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _pickSchedule({required bool isStart}) async {
    final current = isStart ? _startsAt : _endsAt;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!isStart && _startsAt != null && selected.isBefore(_startsAt!)) {
      AppSnackbar.error(context, 'End time must be after the start time.');
      return;
    }
    if (isStart && _endsAt != null && selected.isAfter(_endsAt!)) {
      AppSnackbar.error(context, 'Start time must be before the end time.');
      return;
    }
    setState(() { if (isStart) { _startsAt = selected; } else { _endsAt = selected; } });
  }

  Widget _choice(String label, String value, List<DropdownMenuItem<String>> items,
      ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(labelText: label),
      items: items,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.banner == null ? 'New Billboard Slide' : 'Edit Billboard Slide', style: AppTextStyles.headlineLarge(
                Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text('Build an image, video, or animated text promotion for the home dashboard.'),
            const SizedBox(height: 14),
            _choice('Slide content', _mediaType, const [
              DropdownMenuItem(value: 'image', child: Text('Image billboard')),
              DropdownMenuItem(value: 'video', child: Text('Video billboard')),
              DropdownMenuItem(value: 'text', child: Text('Animated text only')),
            ], (v) => setState(() => _mediaType = v ?? 'image')),
            if (_imageBytes != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_imageBytes!, height: 120, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            if (_mediaType != 'text')
              TextButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(_imageBytes == null
                    ? (_mediaType == 'video' ? 'Choose video poster image' : 'Choose billboard image')
                    : 'Change poster / image'),
              ),
            if (_mediaType == 'video')
              TextButton.icon(
                onPressed: _pickVideo,
                icon: const Icon(Icons.video_library_outlined),
                label: Text(_videoFileName ?? 'Choose video file'),
              ),
            const SizedBox(height: 8),
            AppTextField(controller: _titleController, hintText: 'Headline / title'),
            const SizedBox(height: 12),
            AppTextField(controller: _subtitleController, hintText: 'Supporting text (optional)'),
            const SizedBox(height: 12),
            AppTextField(controller: _ctaLabelController, hintText: 'Button text (e.g. Buy Now, Apply Now, Learn More)'),
            const SizedBox(height: 12),
            AppTextField(controller: _externalUrlController, hintText: 'External website URL (https://...)'),
            const SizedBox(height: 12),
            AppTextField(controller: _deepLinkController, hintText: 'Internal app route (optional; used if no external URL)'),
            const SizedBox(height: 12),
            _choice('Text entrance effect', _textAnimation, const [
              DropdownMenuItem(value: 'fade', child: Text('Fade in')),
              DropdownMenuItem(value: 'slide', child: Text('Slide in')),
              DropdownMenuItem(value: 'scale', child: Text('Zoom in')),
              DropdownMenuItem(value: 'type', child: Text('Typing effect')),
            ], (v) => setState(() => _textAnimation = v ?? 'fade')),
            const SizedBox(height: 12),
            _choice('Slide transition', _transitionStyle, const [
              DropdownMenuItem(value: 'fade', child: Text('Cross fade')),
              DropdownMenuItem(value: 'slide', child: Text('Slide')),
              DropdownMenuItem(value: 'scale', child: Text('Zoom')),
            ], (v) => setState(() => _transitionStyle = v ?? 'fade')),
            const SizedBox(height: 12),
            _choice('Color grading', _colorPreset, const [
              DropdownMenuItem(value: 'navy', child: Text('Midnight navy')),
              DropdownMenuItem(value: 'ocean', child: Text('Ocean blue')),
              DropdownMenuItem(value: 'emerald', child: Text('Emerald green')),
              DropdownMenuItem(value: 'royal', child: Text('Royal purple')),
              DropdownMenuItem(value: 'sunset', child: Text('Warm sunset')),
              DropdownMenuItem(value: 'mono', child: Text('Monochrome')),
            ], (v) => setState(() => _colorPreset = v ?? 'navy')),
            const SizedBox(height: 12),
            _choice('Headline color', _textColor, const [
              DropdownMenuItem(value: '#FFFFFF', child: Text('White')),
              DropdownMenuItem(value: '#FFD166', child: Text('Warm gold')),
              DropdownMenuItem(value: '#C8F1FF', child: Text('Ice blue')),
            ], (v) => setState(() => _textColor = v ?? '#FFFFFF')),
            const SizedBox(height: 8),
            Text('Overlay strength: ${(_overlayOpacity * 100).round()}%'),
            Slider(value: _overlayOpacity, min: 0, max: 0.9,
                onChanged: (v) => setState(() => _overlayOpacity = v)),
            Text('Slide duration: $_durationSeconds seconds'),
            Slider(value: _durationSeconds.toDouble(), min: 3, max: 30, divisions: 27,
                onChanged: (v) => setState(() => _durationSeconds = v.round())),
            const SizedBox(height: 12),
            TextField(
              controller: _orderController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Display order', helperText: 'Lower numbers appear first.'),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Publish this slide'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start displaying'),
              subtitle: Text(_startsAt == null ? 'Immediately' : _startsAt!.toLocal().toString()),
              trailing: const Icon(Icons.schedule),
              onTap: () => _pickSchedule(isStart: true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Stop displaying'),
              subtitle: Text(_endsAt == null ? 'No end date' : _endsAt!.toLocal().toString()),
              trailing: const Icon(Icons.event_busy_outlined),
              onTap: () => _pickSchedule(isStart: false),
            ),
            if (_startsAt != null || _endsAt != null)
              TextButton(
                onPressed: () => setState(() { _startsAt = null; _endsAt = null; }),
                child: const Text('Clear schedule'),
              ),
            const SizedBox(height: 16),
            PrimaryButton(label: widget.banner == null ? 'Publish billboard slide' : 'Save changes', isLoading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Uploads & App Config
// ---------------------------------------------------------------------

class _UploadsAndAppTab extends StatelessWidget {
  const _UploadsAndAppTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _UploadSettingsCard(),
        SizedBox(height: 16),
        _AppConfigCard(),
      ],
    );
  }
}

class _UploadSettingsCard extends StatefulWidget {
  const _UploadSettingsCard();

  @override
  State<_UploadSettingsCard> createState() => _UploadSettingsCardState();
}

class _UploadSettingsCardState extends State<_UploadSettingsCard> {
  final _maxSizeController = TextEditingController();
  final _extensionsController = TextEditingController();
  final _concurrentController = TextEditingController();
  bool _backgroundEnabled = false;
  bool _saving = false;
  UploadSettingsModel? _loaded;

  void _hydrate(UploadSettingsModel model) {
    if (_loaded != null) return; // only seed controllers once per live doc
    _loaded = model;
    _maxSizeController.text = model.maxFileSizeMb.toString();
    _extensionsController.text = model.allowedExtensions.join(', ');
    _concurrentController.text = model.maxConcurrentUploads.toString();
    _backgroundEnabled = model.backgroundUploadsEnabled;
  }

  Future<void> _save() async {
    if (_loaded == null) return;
    setState(() => _saving = true);
    final updated = UploadSettingsModel(
      maxFileSizeMb: int.tryParse(_maxSizeController.text.trim()) ?? _loaded!.maxFileSizeMb,
      allowedExtensions: _extensionsController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      maxConcurrentUploads: int.tryParse(_concurrentController.text.trim()) ?? _loaded!.maxConcurrentUploads,
      backgroundUploadsEnabled: _backgroundEnabled,
    );
    await AppSettingsRepository().saveUploadSettings(updated, previous: _loaded);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _loaded = updated;
    });
    AppSnackbar.success(context, 'Upload settings saved.');
  }

  @override
  void dispose() {
    _maxSizeController.dispose();
    _extensionsController.dispose();
    _concurrentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return StreamBuilder<UploadSettingsModel>(
      stream: AppSettingsRepository().watchUploadSettings(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const CustomCard(child: LoadingView());
        }
        _hydrate(snapshot.data!);

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Upload Limits', style: AppTextStyles.titleMedium(textColor)),
              const SizedBox(height: 12),
              AppTextField(
                controller: _maxSizeController,
                hintText: 'Max file size (MB)',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              AppTextField(controller: _extensionsController, hintText: 'Allowed extensions (comma-separated)'),
              const SizedBox(height: 10),
              AppTextField(
                controller: _concurrentController,
                hintText: 'Max concurrent uploads',
                keyboardType: TextInputType.number,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Background uploads'),
                value: _backgroundEnabled,
                onChanged: (v) => setState(() => _backgroundEnabled = v),
              ),
              const SizedBox(height: 8),
              PrimaryButton(label: 'Save upload settings', isLoading: _saving, onPressed: _save),
            ],
          ),
        );
      },
    );
  }
}

class _AppConfigCard extends StatefulWidget {
  const _AppConfigCard();

  @override
  State<_AppConfigCard> createState() => _AppConfigCardState();
}

class _AppConfigCardState extends State<_AppConfigCard> {
  final _messageController = TextEditingController();
  final _minVersionController = TextEditingController();
  final _latestVersionController = TextEditingController();
  bool _maintenanceMode = false;
  bool _saving = false;
  AppConfigModel? _loaded;

  void _hydrate(AppConfigModel model) {
    if (_loaded != null) return;
    _loaded = model;
    _messageController.text = model.maintenanceMessage ?? '';
    _minVersionController.text = model.minSupportedVersion ?? '';
    _latestVersionController.text = model.latestVersion ?? '';
    _maintenanceMode = model.maintenanceMode;
  }

  Future<void> _save() async {
    if (_loaded == null) return;
    setState(() => _saving = true);
    final updated = AppConfigModel(
      maintenanceMode: _maintenanceMode,
      maintenanceMessage: _messageController.text.trim().isEmpty ? null : _messageController.text.trim(),
      minSupportedVersion: _minVersionController.text.trim().isEmpty ? null : _minVersionController.text.trim(),
      latestVersion: _latestVersionController.text.trim().isEmpty ? null : _latestVersionController.text.trim(),
    );
    await AppSettingsRepository().saveAppConfig(updated, previous: _loaded);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _loaded = updated;
    });
    AppSnackbar.success(context, 'App settings saved.');
  }

  @override
  void dispose() {
    _messageController.dispose();
    _minVersionController.dispose();
    _latestVersionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    return StreamBuilder<AppConfigModel>(
      stream: AppSettingsRepository().watchAppConfig(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const CustomCard(child: LoadingView());
        }
        _hydrate(snapshot.data!);

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('App Config', style: AppTextStyles.titleMedium(textColor)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Maintenance mode'),
                value: _maintenanceMode,
                onChanged: (v) => setState(() => _maintenanceMode = v),
              ),
              AppTextField(controller: _messageController, hintText: 'Maintenance message (optional)'),
              const SizedBox(height: 10),
              AppTextField(controller: _minVersionController, hintText: 'Minimum supported version (optional)'),
              const SizedBox(height: 10),
              AppTextField(controller: _latestVersionController, hintText: 'Latest version (optional)'),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Save app settings', isLoading: _saving, onPressed: _save),
            ],
          ),
        );
      },
    );
  }
}
