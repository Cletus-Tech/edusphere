import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/academic_news_model.dart';
import '../../repositories/academic_news_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../shared/widgets/custom_card.dart';
import '../../shared/widgets/state_views.dart';

class EducationUpdatesScreen extends StatefulWidget {
  final String? audience;
  const EducationUpdatesScreen({super.key, this.audience});

  @override
  State<EducationUpdatesScreen> createState() => _EducationUpdatesScreenState();
}

class _EducationUpdatesScreenState extends State<EducationUpdatesScreen> {
  final _searchController = TextEditingController();
  String _category = 'all';
  String? _organization;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesCategory(AcademicNewsModel item) {
    if (_category == 'all') return true;
    final text = [
      item.title, item.summary, item.body, ...item.tags,
    ].join(' ').toLowerCase();
    switch (_category) {
      case 'admission':
        return item.newsType == 'admission' ||
            RegExp(r'\b(admission|post[- ]?utme|screening|jamb caps|cut[- ]off mark)\b').hasMatch(text);
      case 'exam_update':
        return item.newsType == 'exam_update' ||
            RegExp(r'\b(waec|neco|nabteb|jamb|utme|cbt|examination|exam timetable|exam result)\b').hasMatch(text);
      case 'institution_news':
        return item.newsType == 'institution_news' ||
            RegExp(r'\b(university|universities|polytechnic|campus|matriculation|senate|academic calendar)\b').hasMatch(text);
      case 'scholarship':
        return item.newsType == 'scholarship' ||
            RegExp(r'\b(scholarship|bursary|nelfund|student loan|grant|financial aid)\b').hasMatch(text);
      case 'deadline':
        return item.newsType == 'deadline' ||
            RegExp(r'\b(deadline|closing date|application closes|last date to apply|applications close)\b').hasMatch(text);
      default:
        return item.newsType == _category;
    }
  }

  List<AcademicNewsModel> _filterItems(List<AcademicNewsModel> items) {
    final query = _searchController.text.trim().toLowerCase();
    return items.where((item) {
      final categoryMatches = _matchesCategory(item);
      final organizationMatches = _organization == null ||
          item.sourceName == _organization;
      final searchable = [
        item.title, item.summary, item.body, item.sourceName ?? '',
        item.categoryLabel, ...item.tags,
      ].join(' ').toLowerCase();
      return categoryMatches && organizationMatches &&
          (query.isEmpty || searchable.contains(query));
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Education News'),
      actions: [
        IconButton(
          tooltip: 'Clear search and filters',
          onPressed: () => setState(() {
            _searchController.clear();
            _category = 'all';
            _organization = null;
          }),
          icon: const Icon(Icons.filter_alt_off_rounded),
        ),
      ],
    ),
    body: StreamBuilder<List<AcademicNewsModel>>(
      stream: AcademicNewsRepository().watchPublishedNews(
        audience: widget.audience, limit: 100,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const ErrorView(message: 'Education news could not be loaded. Please try again.');
        }
        if (!snapshot.hasData) return const LoadingView();
        final allItems = snapshot.data!;
        final organizations = allItems
            .map((item) => item.sourceName)
            .whereType<String>()
            .where((name) => name.trim().isNotEmpty)
            .toSet().toList()..sort();
        final items = _filterItems(allItems);

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryBlue, AppColors.primaryBlue.withValues(alpha: .82)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Stay informed. Stay ahead.',
                    style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  SizedBox(height: 5),
                  Text('Education updates, admissions information and opportunities in one place.',
                    style: TextStyle(color: Colors.white70, height: 1.4)),
                  SizedBox(height: 10),
                  Row(children: [
                    Icon(Icons.verified_outlined, color: Colors.white, size: 16),
                    SizedBox(width: 6),
                    Text('Curated for the Lenora community',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search news, keywords, exams or organisations',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () => setState(() => _searchController.clear()),
                  icon: const Icon(Icons.close_rounded),
                ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 12),
            if (organizations.isNotEmpty)
              DropdownButtonFormField<String>(
                value: _organization,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Organisation / news source',
                  prefixIcon: const Icon(Icons.account_balance_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                ),
                items: [
                  const DropdownMenuItem<String>(value: null, child: Text('All organisations')),
                  ...organizations.map((name) => DropdownMenuItem<String>(
                    value: name, child: Text(name, overflow: TextOverflow.ellipsis),
                  )),
                ],
                onChanged: (value) => setState(() => _organization = value),
              ),
            const SizedBox(height: 13),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _NewsCategoryChip(label: 'All', value: 'all', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
                _NewsCategoryChip(label: 'Admissions', value: 'admission', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
                _NewsCategoryChip(label: 'Exams', value: 'exam_update', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
                _NewsCategoryChip(label: 'Universities', value: 'institution_news', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
                _NewsCategoryChip(label: 'Scholarships', value: 'scholarship', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
                _NewsCategoryChip(label: 'Deadlines', value: 'deadline', selected: _category,
                  onSelected: (value) => setState(() => _category = value)),
              ]),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(child: Text(
                  _searchController.text.trim().isEmpty && _category == 'all' && _organization == null
                    ? 'Latest updates' : 'Search results',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                )),
                Text('${items.length} stories', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 10),
            if (allItems.isEmpty)
              const EmptyView(
                message: 'There are no published education updates yet. Approved announcements will appear here.',
                icon: Icons.newspaper_rounded,
              )
            else if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Column(children: [
                  Icon(Icons.search_off_rounded, size: 42, color: Colors.grey),
                  SizedBox(height: 10),
                  Text('No matching news found. Try another keyword or organisation.'),
                ]),
              )
            else
              ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: _NewsCard(item: item, onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EducationNewsDetailScreen(item: item)),
                )),
              )),
            const SizedBox(height: 12),
            const _NewsFooter(),
          ],
        );
      },
    ),
  );
}

class _NewsCategoryChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final ValueChanged<String> onSelected;
  const _NewsCategoryChip({required this.label, required this.value,
    required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: ChoiceChip(
      label: Text(label),
      selected: selected == value,
      onSelected: (_) => onSelected(value),
      visualDensity: VisualDensity.compact,
    ),
  );
}

class _NewsFooter extends StatelessWidget {
  const _NewsFooter();

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .42),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: .35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.menu_book_rounded, color: AppColors.accentGreen, size: 20),
          const SizedBox(width: 8),
          Text('Lenora News Desk', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 7),
        Text(
          'We organise education updates from official institutions and credited publishers to make important information easier to find. Always follow the original source for official instructions.',
          style: TextStyle(color: muted, height: 1.5, fontSize: 12),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Lenora editorial standards'),
              content: const Text(
                'Lenora aims to distinguish official announcements from reported news, credit original sources and link readers to the issuing organisation or publisher. Summaries should be written in Lenora’s own words. Important dates, requirements and claims must be checked before publication. If you notice an error, please report it so it can be reviewed and corrected.',
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
            ),
          ),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text('About our editorial standards'),
        ),
        const Divider(height: 18),
        Center(child: Text('Powered by Lenora  •  Learn. Grow. Achieve.',
          style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600))),
      ]),
    );
  }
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
              color: Theme.of(context).dividerColor.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty)
                    ? Image.network(
                        item.imageUrl!,
                        width: 76,
                        height: 76,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 76,
                          height: 76,
                          color: AppColors.accentGreen.withValues(alpha: 0.10),
                          child: const Icon(Icons.image_not_supported_outlined,
                            color: AppColors.accentGreen, size: 25),
                        ),
                      )
                    : Container(
                        width: 76,
                        height: 76,
                        color: AppColors.accentGreen.withValues(alpha: 0.10),
                        child: const Icon(Icons.newspaper_rounded,
                          color: AppColors.accentGreen, size: 25),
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
                            color: AppColors.accentGreen.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            item.categoryLabel.toUpperCase(),
                            style: AppTextStyles.bodySmall(AppColors.accentGreen)
                                .copyWith(
                              fontSize: 8,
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
                color: bodyColor.withValues(alpha: 0.7),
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
              color: AppColors.accentGreen.withValues(alpha: .10),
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
                color: bodyColor.withValues(alpha: .6), shape: BoxShape.circle,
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
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withValues(alpha: .35)),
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
