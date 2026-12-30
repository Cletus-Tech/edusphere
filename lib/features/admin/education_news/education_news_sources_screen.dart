import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

/// Admin control panel for Lenora's national education-news source network.
/// Source credentials and the monitor's private trigger secret are never
/// exposed to the client; admins can only inspect sources and enable/disable
/// them through the table's existing RLS policies.
class EducationNewsSourcesScreen extends StatefulWidget {
  const EducationNewsSourcesScreen({super.key});

  @override
  State<EducationNewsSourcesScreen> createState() => _EducationNewsSourcesScreenState();
}

class _EducationNewsSourcesScreenState extends State<EducationNewsSourcesScreen> {
  final _client = Supabase.instance.client;
  String _filter = 'all';
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  late final Stream<List<Map<String, dynamic>>> _sources;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _sources = _client
        .from('lenora_education_sources')
        .stream(primaryKey: ['id'])
        .order('source_name');
  }

  Future<void> _setEnabled(Map<String, dynamic> source, bool enabled) async {
    try {
      await _client
          .from('lenora_education_sources')
          .update({'enabled': enabled, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', source['id'] as String);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(enabled ? 'Source enabled.' : 'Source paused.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update source: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineSmall?.color ?? AppColors.textPrimary;
    final muted = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: const Text('Education News Sources')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _sources,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Unable to load news sources. Check admin permissions and try again.\n\n${snapshot.error}',
                  textAlign: TextAlign.center),
            ));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final all = snapshot.data!;
          final enabledCount = all.where((s) => s['enabled'] == true).length;
          final publishers = all.where((s) => s['source_type'] == 'publisher').length;
          final institutions = all.where((s) => s['source_type'] == 'institution').length;
          final filtered = all.where((s) {
            final matchesFilter = switch (_filter) {
              'enabled' => s['enabled'] == true,
              'paused' => s['enabled'] != true,
              'publisher' => s['source_type'] == 'publisher',
              'institution' => s['source_type'] == 'institution',
              _ => true,
            };
            final matchesQuery = _query.isEmpty ||
                (s['source_name']?.toString().toLowerCase().contains(_query) ?? false) ||
                (s['source_url']?.toString().toLowerCase().contains(_query) ?? false) ||
                (s['source_notes']?.toString().toLowerCase().contains(_query) ?? false);
            return matchesFilter && matchesQuery;
          }).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Lenora News Desk', style: AppTextStyles.titleMedium(textColor)),
                  const SizedBox(height: 6),
                  Text('Manage official authorities, newspaper publishers, specialist education outlets and university newsrooms.',
                      style: AppTextStyles.bodySmall(muted)),
                  const SizedBox(height: 14),
                  Row(children: [
                    _Metric(label: 'Enabled', value: '$enabledCount', color: AppColors.accentGreen),
                    const SizedBox(width: 18),
                    _Metric(label: 'Publishers', value: '$publishers', color: AppColors.primaryBlue),
                    const SizedBox(width: 18),
                    _Metric(label: 'Universities', value: '$institutions', color: AppColors.secondaryIndigo),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search source name or website',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () { _searchController.clear(); setState(() => _query = ''); },
                    icon: const Icon(Icons.close),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _FilterChip(label: 'All', value: 'all', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                  _FilterChip(label: 'Enabled', value: 'enabled', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                  _FilterChip(label: 'Paused', value: 'paused', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                  _FilterChip(label: 'Newspapers', value: 'publisher', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                  _FilterChip(label: 'Universities', value: 'institution', selected: _filter, onTap: (v) => setState(() => _filter = v)),
                ]),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: Text('No sources in this filter.')),
                ),
              ...filtered.map((source) => _SourceCard(
                    source: source,
                    onChanged: (value) => _setEnabled(source, value),
                  )),
              const SizedBox(height: 12),
              Text(
                'Editorial safeguards: Lenora stores only a short excerpt, credits and links to the original publisher, and does not republish full newspaper articles. Important admission, fee and deadline claims still require verification. University notices remain institution-targeted.',
                style: AppTextStyles.bodySmall(muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Metric({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ]);
}

class _FilterChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final ValueChanged<String> onTap;
  const _FilterChip({required this.label, required this.value, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: selected == value, onSelected: (_) => onTap(value)),
      );
}

class _SourceCard extends StatelessWidget {
  final Map<String, dynamic> source;
  final ValueChanged<bool> onChanged;
  const _SourceCard({required this.source, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final enabled = source['enabled'] == true;
    final type = (source['source_type'] ?? 'official').toString();
    final status = (source['last_status'] ?? 'never_checked').toString();
    final lastChecked = source['last_checked_at']?.toString();
    final notes = (source['source_notes'] ?? '').toString();
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((source['source_name'] ?? 'Unnamed source').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text((source['source_url'] ?? '').toString(), style: TextStyle(fontSize: 11, color: muted),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ])),
            Switch(value: enabled, onChanged: onChanged),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Chip(label: Text(type.toUpperCase()), visualDensity: VisualDensity.compact),
            Chip(label: Text((source['trust_level'] ?? 'primary').toString()), visualDensity: VisualDensity.compact),
            Chip(label: Text('Audience: ${source['audience'] ?? 'all'}'), visualDensity: VisualDensity.compact),
            Chip(label: Text('Status: $status'), visualDensity: VisualDensity.compact),
          ]),
          if (lastChecked != null) Text('Last checked: $lastChecked', style: TextStyle(fontSize: 11, color: muted)),
          Text('Last run: ${source['last_items_found'] ?? 0} found • ${source['last_items_added'] ?? 0} added', style: TextStyle(fontSize: 11, color: muted)),
          if (type == 'publisher' && !enabled) ...[
            const SizedBox(height: 5),
            const Text('Paused by admin. Publisher digest and attribution safeguards remain active when enabled.', style: TextStyle(fontSize: 11, color: Colors.orange)),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(notes, style: TextStyle(fontSize: 12, color: muted)),
          ],
          if ((source['last_error'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('Last error: ${source['last_error']}', style: const TextStyle(fontSize: 11, color: Colors.redAccent)),
          ],
        ]),
      ),
    );
  }
}
