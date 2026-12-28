import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/academic_news_model.dart';
import '../../repositories/academic_news_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../shared/widgets/custom_card.dart';
import '../../shared/widgets/state_views.dart';

class EducationUpdatesScreen extends StatelessWidget {
  final String? audience;
  const EducationUpdatesScreen({super.key, this.audience});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Education Updates')),
    body: StreamBuilder<List<AcademicNewsModel>>(
      stream: AcademicNewsRepository().watchPublishedNews(audience: audience, limit: 50),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const ErrorView(message: 'Education updates could not be loaded. Please try again.');
        if (!snapshot.hasData) return const LoadingView();
        final items = snapshot.data!;
        if (items.isEmpty) return const EmptyView(
          message: 'There are no verified updates yet. Announcements from trusted education sources will appear here.',
          icon: Icons.newspaper_rounded);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28), itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) => _NewsCard(item: items[index], onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => EducationNewsDetailScreen(item: items[index])))),
        );
      },
    ),
  );
}

class EducationUpdatesPreview extends StatelessWidget {
  final String? audience;
  final VoidCallback onSeeAll;
  const EducationUpdatesPreview({super.key, required this.audience, required this.onSeeAll});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<AcademicNewsModel>>(
    stream: AcademicNewsRepository().watchPublishedNews(audience: audience, limit: 4),
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Education updates are temporarily unavailable.');
      if (!snapshot.hasData) return const SizedBox(height: 88, child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)));
      final items = snapshot.data!;
      if (items.isEmpty) return CustomCard(onTap: onSeeAll, child: Row(children: [
        const Icon(Icons.auto_awesome_outlined, color: AppColors.accentGreen, size: 28),
        const SizedBox(width: 12),
        const Expanded(child: Text('Verified education announcements will appear here automatically.')),
        const Icon(Icons.chevron_right_rounded),
      ]));
      return Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _NewsCard(item: items[i], onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => EducationNewsDetailScreen(item: items[i])))),
        ],
      ]);
    },
  );
}

class _NewsCard extends StatelessWidget {
  final AcademicNewsModel item;
  final VoidCallback onTap;
  const _NewsCard({required this.item, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    return CustomCard(onTap: onTap, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 46, height: 46,
        decoration: BoxDecoration(color: AppColors.accentGreen.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.newspaper_rounded, color: AppColors.accentGreen)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Flexible(child: Text(item.categoryLabel.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall(AppColors.accentGreen).copyWith(fontWeight: FontWeight.w700, letterSpacing: .5))),
          const Spacer(), Text(item.relativeDate, style: AppTextStyles.bodySmall(bodyColor)),
        ]),
        const SizedBox(height: 5),
        Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.titleMedium(textColor)),
        const SizedBox(height: 4),
        Text(item.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall(bodyColor)),
        if ((item.sourceName ?? '').isNotEmpty) ...[
          const SizedBox(height: 7),
          Text('Source: ' + item.sourceName!, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall(bodyColor).copyWith(fontWeight: FontWeight.w600)),
        ],
      ])),
      Icon(Icons.chevron_right_rounded, color: bodyColor),
    ]));
  }
}

class EducationNewsDetailScreen extends StatelessWidget {
  final AcademicNewsModel item;
  const EducationNewsDetailScreen({super.key, required this.item});
  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    return Scaffold(appBar: AppBar(title: const Text('Update details')), body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
        Text(item.categoryLabel.toUpperCase(), style: AppTextStyles.bodySmall(AppColors.accentGreen).copyWith(fontWeight: FontWeight.w700, letterSpacing: .6)),
        const SizedBox(height: 10), Text(item.title, style: AppTextStyles.headlineSmall(textColor)),
        const SizedBox(height: 10), Text(item.relativeDate + ' • ' + (item.sourceName ?? 'Education source'), style: AppTextStyles.bodySmall(bodyColor)),
        const SizedBox(height: 20), Text(item.summary, style: AppTextStyles.titleMedium(textColor)),
        if (item.body.trim().isNotEmpty) ...[
          const SizedBox(height: 16), SelectableText(item.body, style: AppTextStyles.bodyMedium(bodyColor)),
        ],
        if ((item.sourceUrl ?? '').isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Original source', style: AppTextStyles.titleMedium(textColor)),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.tryParse(item.sourceUrl!);
              if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('The original source link could not be opened.')),
                  );
                }
              }
            },
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text(item.sourceName ?? 'Read original announcement'),
          ),
        ],
        const SizedBox(height: 18), Text('Lenora links each update to its original publisher.', style: AppTextStyles.bodySmall(bodyColor)),
      ],
    ));
  }
}
