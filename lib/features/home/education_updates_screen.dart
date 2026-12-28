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
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ??
        AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ??
        AppColors.textSecondary;

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.45),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.accentGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: AppColors.accentGreen,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentGreen.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'NEWS FLASH',
                            style: AppTextStyles.bodySmall(AppColors.accentGreen)
                                .copyWith(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .7,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          item.relativeDate,
                          style: AppTextStyles.bodySmall(bodyColor).copyWith(
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium(textColor).copyWith(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Tap to read the full update',
                      style: AppTextStyles.bodySmall(bodyColor).copyWith(
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: bodyColor.withOpacity(0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EducationNewsDetailScreen extends StatelessWidget {
  final AcademicNewsModel item;
  const EducationNewsDetailScreen({super.key, required this.item});

  List<String> _readableParagraphs(String raw) {
    final normalized = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();
    if (normalized.isEmpty) return const [];
    final existing = normalized
        .split(RegExp(r'\n\s*\n'))
        .map((part) => part.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((part) => part.length > 25)
        .toList();
    if (existing.length > 1) return existing;

    final sentences = normalized
        .replaceAll('\n', ' ')
        .split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9“"])'))
        .where((part) => part.trim().isNotEmpty)
        .toList();
    if (sentences.length < 4) return [normalized];
    final paragraphs = <String>[];
    for (var i = 0; i < sentences.length; i += 3) {
      paragraphs.add(sentences.skip(i).take(3).join(' ').trim());
    }
    return paragraphs;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = theme.textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    final paragraphs = _readableParagraphs(item.body.trim().isNotEmpty ? item.body : item.summary);
    return Scaffold(
      appBar: AppBar(title: const Text('News & Updates')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.accentGreen.withOpacity(.10),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              item.categoryLabel.toUpperCase(),
              style: AppTextStyles.bodySmall(AppColors.accentGreen).copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            item.title,
            style: AppTextStyles.headlineSmall(textColor).copyWith(
              fontSize: 25,
              height: 1.22,
              fontWeight: FontWeight.w800,
              letterSpacing: -.45,
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 14, color: bodyColor),
              const SizedBox(width: 5),
              Text(item.relativeDate, style: AppTextStyles.bodySmall(bodyColor)),
              const SizedBox(width: 10),
              Container(width: 4, height: 4, decoration: BoxDecoration(
                color: bodyColor.withOpacity(.6), shape: BoxShape.circle,
              )),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.sourceName ?? 'Education news desk',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall(bodyColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceVariant.withOpacity(.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withOpacity(.35)),
            ),
            child: Text(
              item.summary.trim().isNotEmpty ? item.summary : item.title,
              style: AppTextStyles.titleMedium(textColor).copyWith(
                fontSize: 16,
                height: 1.55,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 26),
          for (var i = 0; i < paragraphs.length; i++) ...[
            if (i > 0) const SizedBox(height: 17),
            Text(
              paragraphs[i],
              textAlign: TextAlign.start,
              style: AppTextStyles.bodyMedium(bodyColor).copyWith(
                fontSize: 15.5,
                height: 1.82,
                letterSpacing: .08,
              ),
            ),
          ],
          if ((item.sourceUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 30),
            const Divider(),
            const SizedBox(height: 12),
            Text('Source and verification', style: AppTextStyles.titleMedium(textColor)),
            const SizedBox(height: 5),
            Text(
              'This update is presented in Lenora for easier reading. Visit the publisher only if you need the original notice or supporting documents.',
              style: AppTextStyles.bodySmall(bodyColor).copyWith(height: 1.55),
            ),
            const SizedBox(height: 8),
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
              label: Text('Open original ' + (item.sourceName ?? 'source')),
            ),
          ],
        ],
      ),
    );
  }
}
