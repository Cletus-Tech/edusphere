import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';

import '../../../core/enums/learning_material_type.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/result.dart';
import '../../../core/utils/url_launcher_adapter.dart';
import '../../../models/learning_material_model.dart';
import '../../../models/user_model.dart';
import '../../../repositories/learning_material_repository.dart';
import '../../../repositories/personal_feature_repository.dart';
import '../../../repositories/user_repository.dart';
import '../../../services/firebase/auth_service.dart';
import '../../../shared/widgets/app_chip.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

/// Material detail page: content is viewed inside Lenora. Download is a
/// separate, premium-only action and can also be disabled by an admin.
class MaterialDetailScreen extends StatefulWidget {
  final LearningMaterialModel material;
  const MaterialDetailScreen({super.key, required this.material});

  @override
  State<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends State<MaterialDetailScreen> {
  final LearningMaterialRepository _repository = LearningMaterialRepository();
  final UrlLauncherAdapter _launcher = UrlLauncherAdapter();
  bool _opening = false;
  bool _isPremium = false;
  bool _profileLoading = true;

  @override
  void initState() {
    super.initState();
    _repository.incrementView(widget.material.materialId);
    _loadEntitlement();
  }

  Future<void> _loadEntitlement() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _profileLoading = false);
      return;
    }
    final result = await UserRepository().getById(uid);
    if (!mounted) return;
    setState(() {
      _isPremium = switch (result) {
        Success(data: final UserModel? profile) => profile?.isPremium ?? false,
        _ => false,
      };
      _profileLoading = false;
    });
  }

  String? get _contentUrl => widget.material.type == LearningMaterialType.link
      ? widget.material.externalUrl
      : widget.material.fileUrl;

  Future<void> _download() async {
    final material = widget.material;
    if (_profileLoading) return;
    if (!_isPremium) {
      AppSnackbar.error(context, 'Downloads are available to premium members only.');
      return;
    }
    if (!material.downloadsEnabled) {
      AppSnackbar.error(context, 'The administrator has disabled downloads for this material.');
      return;
    }
    final url = material.fileUrl;
    if (url == null || url.isEmpty) {
      AppSnackbar.error(context, 'This material has no downloadable file attached.');
      return;
    }

    setState(() => _opening = true);
    final launched = await _launcher.launch(Uri.parse(url), preferNativeApp: false);
    if (!mounted) return;
    setState(() => _opening = false);
    if (!launched) {
      AppSnackbar.error(context, "Couldn't download this material. Please try again.");
      return;
    }
    await _repository.incrementDownload(material.materialId, title: material.title);
    unawaited(PersonalFeatureRepository().recordDownload(
      title: material.title,
      fileType: material.type.label,
      storagePath: material.fileUrl,
      downloadUrl: material.fileUrl,
    ));
  }

  Future<void> _openExternalLink() async {
    final url = _contentUrl;
    if (url == null || url.isEmpty) {
      AppSnackbar.error(context, 'This material has no link attached yet.');
      return;
    }
    setState(() => _opening = true);
    final launched = await _launcher.launch(Uri.parse(url), preferNativeApp: false);
    if (!mounted) return;
    setState(() => _opening = false);
    if (!launched) AppSnackbar.error(context, "Couldn't open this link. Please try again.");
  }

  Widget _buildViewer(LearningMaterialModel material) {
    final url = material.fileUrl;
    if (material.type == LearningMaterialType.richText) {
      return _ViewerPanel(
        child: SelectableText(
          material.richTextContent?.trim().isNotEmpty == true
              ? material.richTextContent!
              : 'No reading content has been added yet.',
          style: AppTextStyles.bodyLarge(Theme.of(context).textTheme.bodyLarge?.color ?? AppColors.textPrimary),
        ),
      );
    }
    if (material.type == LearningMaterialType.link) {
      return _ViewerPanel(
        child: Column(
          children: [
            const Icon(Icons.link_rounded, size: 42, color: AppColors.primaryBlue),
            const SizedBox(height: 8),
            const Text('External learning resource'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _opening ? null : _openExternalLink,
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Open resource'),
            ),
          ],
        ),
      );
    }
    if (url == null || url.isEmpty) {
      return const _ViewerPanel(child: EmptyView(
        message: 'The administrator has not attached a file to this material yet.',
        icon: Icons.attach_file_rounded,
      ));
    }

    switch (material.type) {
      case LearningMaterialType.pdf:
        return _InlinePdfViewer(url: url);
      case LearningMaterialType.video:
        return _InlineMediaPlayer(url: url, audioOnly: false);
      case LearningMaterialType.audio:
        return _InlineMediaPlayer(url: url, audioOnly: true);
      case LearningMaterialType.image:
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const SizedBox(height: 260, child: Center(child: CircularProgressIndicator())),
              errorBuilder: (_, __, ___) => const _ViewerPanel(
                child: EmptyView(message: 'Image could not be loaded.', icon: Icons.broken_image_outlined),
              ),
            ),
          ),
        );
      case LearningMaterialType.document:
      case LearningMaterialType.presentation:
      case LearningMaterialType.archive:
        return const _ViewerPanel(
          child: EmptyView(
            message: 'This file type does not have an in-app preview yet. Premium members can use the download option if the admin has enabled it.',
            icon: Icons.insert_drive_file_outlined,
          ),
        );
      case LearningMaterialType.link:
      case LearningMaterialType.richText:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final material = widget.material;
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 190,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: material.bannerUrl != null && material.bannerUrl!.isNotEmpty
                  ? Image.network(material.bannerUrl!, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _bannerFallback(material))
                  : _bannerFallback(material),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    AppChip(label: material.type.label, accent: material.type.color),
                    if (material.topic?.isNotEmpty == true) ...[
                      const SizedBox(width: 8),
                      AppChip(label: material.topic!, accent: AppColors.textSecondary),
                    ],
                  ]),
                  const SizedBox(height: 14),
                  Text(material.title, style: AppTextStyles.headlineLarge(textColor)),
                  if (material.description.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(material.description, style: AppTextStyles.bodyLarge(bodyColor)),
                  ],
                  const SizedBox(height: 20),
                  _buildViewer(material),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _Stat(icon: Icons.visibility_outlined, label: '${material.viewCount} views'),
                      _Stat(icon: Icons.download_outlined, label: '${material.downloadCount} downloads'),
                      if (material.fileSizeBytes > 0)
                        _Stat(icon: Icons.sd_storage_outlined, label: FormatUtils.fileSize(material.fileSizeBytes)),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (material.type != LearningMaterialType.link &&
                      material.type != LearningMaterialType.richText) ...[
                    if (_profileLoading)
                      const Center(child: CircularProgressIndicator())
                    else if (_isPremium && material.downloadsEnabled)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _opening ? null : _download,
                          icon: const Icon(Icons.download_rounded),
                          label: Text(_opening ? 'Preparing download…' : 'Download material'),
                        ),
                      )
                    else
                      _DownloadNotice(
                        message: !_isPremium
                            ? 'You can view this material here. Upgrade to Premium to download it.'
                            : 'The administrator has disabled downloads for this material.',
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerFallback(LearningMaterialModel material) => Container(
        color: material.type.color.withOpacity(0.14),
        alignment: Alignment.center,
        child: Icon(material.type.icon, size: 60, color: material.type.color),
      );
}

class _InlinePdfViewer extends StatefulWidget {
  final String url;
  const _InlinePdfViewer({required this.url});

  @override
  State<_InlinePdfViewer> createState() => _InlinePdfViewerState();
}

class _InlinePdfViewerState extends State<_InlinePdfViewer> {
  late final PdfControllerPinch _controller;

  @override
  void initState() {
    super.initState();
    _controller = PdfControllerPinch(
      document: PdfDocument.openData(http.get(Uri.parse(widget.url)).then((response) {
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('Unable to load PDF (${response.statusCode}).');
        }
        return response.bodyBytes;
      })),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 620,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: PdfViewPinch(controller: _controller),
        ),
      );
}

class _InlineMediaPlayer extends StatefulWidget {
  final String url;
  final bool audioOnly;
  const _InlineMediaPlayer({required this.url, required this.audioOnly});

  @override
  State<_InlineMediaPlayer> createState() => _InlineMediaPlayerState();
}

class _InlineMediaPlayerState extends State<_InlineMediaPlayer> {
  late final VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {
        if (mounted) setState(() => _failed = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const _ViewerPanel(child: EmptyView(
        message: 'This media could not be loaded. Check your connection or ask the admin to replace the file.',
        icon: Icons.error_outline_rounded,
      ));
    }
    if (!_controller.value.isInitialized) {
      return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
    }
    if (widget.audioOnly) {
      return _ViewerPanel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.graphic_eq_rounded, size: 54, color: AppColors.primaryBlue),
            const SizedBox(height: 12),
            IconButton.filled(
              onPressed: () => setState(() {
                _controller.value.isPlaying ? _controller.pause() : _controller.play();
              }),
              iconSize: 34,
              icon: Icon(_controller.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
            ),
            const SizedBox(height: 12),
            VideoProgressIndicator(_controller, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 8)),
            Text(_durationLabel(_controller.value.position, _controller.value.duration)),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: VideoPlayer(_controller),
          ),
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _controller.value.isPlaying ? _controller.pause() : _controller.play();
                }),
                icon: Icon(_controller.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              Expanded(child: VideoProgressIndicator(_controller, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 8))),
              const SizedBox(width: 10),
              Text(_durationLabel(_controller.value.position, _controller.value.duration)),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }

  String _durationLabel(Duration position, Duration duration) =>
      '${_clock(position)} / ${_clock(duration)}';

  String _clock(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '${hours.toString().padLeft(2, '0')}:$minutes:$seconds' : '$minutes:$seconds';
  }
}

class _ViewerPanel extends StatelessWidget {
  final Widget child;
  const _ViewerPanel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );
}

class _DownloadNotice extends StatelessWidget {
  final String message;
  const _DownloadNotice({required this.message});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primaryBlue.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Stat({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: bodyColor),
        const SizedBox(width: 6),
        Text(label, style: AppTextStyles.bodySmall(bodyColor)),
      ],
    );
  }
}
