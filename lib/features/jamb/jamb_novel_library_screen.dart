import 'package:flutter/material.dart';

import '../../models/learning_material_model.dart';
import '../../repositories/learning_material_repository.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../learn/learning_materials/material_detail_screen.dart';
import 'jamb_novel_reader_screen.dart';
import '../learn/learning_materials/widgets/material_card.dart';

/// Dedicated student library for the prescribed JAMB Literature-in-English
/// novel and any supporting reading materials. Admins publish items through
/// the existing Learning Materials CMS with examTrack = "JAMB" and a
/// "novel" or "jamb-novel" tag.
class JambNovelLibraryScreen extends StatelessWidget {
  const JambNovelLibraryScreen({super.key});

  bool _isJambNovel(LearningMaterialModel material) {
    final track = (material.examTrack ?? '').trim().toLowerCase();
    final tags = material.tags.map((tag) => tag.trim().toLowerCase()).toSet();
    final topic = (material.topic ?? '').trim().toLowerCase();
    return (track == 'jamb' || track == 'utme') &&
        (tags.contains('novel') ||
            tags.contains('jamb-novel') ||
            tags.contains('jamb novel') ||
            topic == 'novel' ||
            topic == 'jamb novel');
  }

  @override
  Widget build(BuildContext context) {
    final repository = LearningMaterialRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('JAMB Novel')),
      body: SafeArea(
        child: StreamBuilder<List<LearningMaterialModel>>(
          stream: repository.watchMaterials(limit: 100),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingView();
            }
            if (snapshot.hasError) {
              return const ErrorView(
                message: 'The JAMB novel library could not be loaded. Please try again.',
              );
            }
            final novels = (snapshot.data ?? const <LearningMaterialModel>[])
                .where(_isJambNovel)
                .toList()
              ..sort((a, b) {
                final order = a.displayOrder.compareTo(b.displayOrder);
                return order != 0 ? order : b.createdAt.compareTo(a.createdAt);
              });

            if (novels.isEmpty) {
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: AppColors.accentGreen.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          size: 32,
                          color: AppColors.accentGreen,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Your JAMB novel library',
                        style: AppTextStyles.headlineSmall(
                          Theme.of(context).textTheme.titleLarge?.color ??
                              AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'The prescribed Literature-in-English novel and its reading resources will appear here when published.',
                        style: AppTextStyles.bodyMedium(
                          Theme.of(context).textTheme.bodyMedium?.color ??
                              AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              itemCount: novels.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final novel = novels[index];
                return MaterialCard(
                  material: novel,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => (novel.richTextContent?.contains('lenora_jamb_novel_v1') == true)
                          ? JambNovelReaderScreen(material: novel)
                          : MaterialDetailScreen(material: novel),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
