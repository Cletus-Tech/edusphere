import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/app_colors.dart';

/// Admin-only source coverage and fallback-feed manager.
class UniversitySourceCoverageScreen extends StatefulWidget {
  const UniversitySourceCoverageScreen({super.key});

  @override
  State<UniversitySourceCoverageScreen> createState() => _UniversitySourceCoverageScreenState();
}

class _UniversitySourceCoverageScreenState extends State<UniversitySourceCoverageScreen> {
  final _client = Supabase.instance.client;
  late final Stream<List<Map<String, dynamic>>> _coverage;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _coverage = _client.from('lenora_university_source_coverage')
        .stream(primaryKey: ['id']).order('university_name');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addChannel(Map<String, dynamic> university) async {
    final name = TextEditingController();
    final url = TextEditingController();
    final notes = TextEditingController();
    String kind = 'official';
    String audience = 'all';
    bool enabled = true;
    int interval = 60;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) => AlertDialog(
        title: Text('Add channel — ${university['university_name']}'),
        content: SizedBox(width: 460, child: SingleChildScrollView(child: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Channel name', hintText: 'Official news / admissions / PRO page'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a channel name' : null),
            const SizedBox(height: 10),
            TextFormField(controller: url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Public URL', hintText: 'https://...'), validator: (v) { final u = Uri.tryParse((v ?? '').trim()); return u == null || u.scheme != 'https' || u.host.isEmpty ? 'Enter a valid HTTPS URL' : null; }),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(value: kind, decoration: const InputDecoration(labelText: 'Source type'), items: const [
              DropdownMenuItem(value: 'official', child: Text('Official university channel')),
              DropdownMenuItem(value: 'publisher', child: Text('Trusted education publisher')),
            ], onChanged: (v) => refresh(() => kind = v ?? 'official')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(value: audience, decoration: const InputDecoration(labelText: 'Audience'), items: const [
              DropdownMenuItem(value: 'all', child: Text('All students')),
              DropdownMenuItem(value: 'pre_university', child: Text('Pre-varsity students')),
              DropdownMenuItem(value: 'tertiary', child: Text('Tertiary students')),
            ], onChanged: (v) => refresh(() => audience = v ?? 'all')),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(value: interval, decoration: const InputDecoration(labelText: 'Check interval'), items: const [
              DropdownMenuItem(value: 30, child: Text('Every 30 minutes')),
              DropdownMenuItem(value: 60, child: Text('Every hour')),
              DropdownMenuItem(value: 180, child: Text('Every 3 hours')),
              DropdownMenuItem(value: 360, child: Text('Every 6 hours')),
              DropdownMenuItem(value: 720, child: Text('Every 12 hours')),
              DropdownMenuItem(value: 1440, child: Text('Daily')),
            ], onChanged: (v) => refresh(() => interval = v ?? 60)),
            const SizedBox(height: 10),
            TextFormField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Verification notes (optional)', hintText: 'How this channel was confirmed')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Enable automatic collection'), value: enabled, onChanged: (v) => refresh(() => enabled = v)),
            const Text('Only public pages and feeds are accepted. Lenora will not bypass logins, CAPTCHA or paywalls. Collected items remain pending admin review.', style: TextStyle(fontSize: 12)),
          ]),
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () { if (formKey.currentState?.validate() == true) Navigator.pop(dialogContext, true); }, child: const Text('Save channel')),
        ],
      )),
    );
    if (result != true) return;
    try {
      final uri = Uri.parse(url.text.trim());
      final universityName = (university['university_name'] ?? '').toString();
      String? institutionId;
      if (kind == 'official') {
        final normalizedUniversityName = universityName.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
        final institution = await _client.from('academic_institutions').select('id')
            .ilike('name', normalizedUniversityName).limit(1).maybeSingle();
        institutionId = institution?['id']?.toString();
      }
      final sourceType = kind == 'publisher' ? 'publisher' : 'institution';
      final category = kind == 'publisher' ? 'education_news' : 'institution';
      await _client.from('lenora_education_sources').upsert({
        'source_name': name.text.trim(),
        'source_url': uri.toString(),
        'source_domain': uri.host.toLowerCase(),
        'source_category': category,
        'audience': audience,
        'enabled': enabled,
        'check_interval_minutes': interval,
        'source_type': sourceType,
        'trust_level': kind == 'publisher' ? 'specialist' : 'primary',
        'institution_id': institutionId,
        'review_required': true,
        'source_notes': notes.text.trim().isEmpty ? 'Added from University Information Coverage. Confirmed public channel; all collected items require admin review.' : notes.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'source_url');
      final oldUrls = (university['fallback_urls'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
      if (!oldUrls.contains(uri.toString())) oldUrls.add(uri.toString());
      await _client.from('lenora_university_source_coverage').update({
        'fallback_urls': oldUrls,
        'fallback_status': 'partial',
        'coverage_notes': 'Alternative channel registered in Lenora source collection. Items remain subject to admin review.',
        'last_verified_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', university['id'].toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Channel saved to the collection registry. Its first automated check is pending.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save channel: $error')));
    } finally {
      name.dispose(); url.dispose(); notes.dispose();
    }
  }

  Future<void> _pauseChannel(String url) async {
    try {
      final source = await _client.from('lenora_education_sources').select('enabled').eq('source_url', url).maybeSingle();
      final nextEnabled = source?['enabled'] != true;
      await _client.from('lenora_education_sources').update({
        'enabled': nextEnabled, 'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('source_url', url);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(nextEnabled ? 'Collection resumed.' : 'Collection paused. The reference link remains recorded.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not pause channel: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: const Text('University Information Coverage')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _coverage,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Coverage information could not be loaded. Confirm administrator access.\n\n${snapshot.error}', textAlign: TextAlign.center),
          ));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snapshot.data!;
          final blocked = rows.where((e) => e['primary_status'] == 'blocked').length;
          final ready = rows.where((e) => e['fallback_status'] == 'available').length;
          final visibleRows = rows.where((row) => _query.isEmpty ||
            (row['university_name']?.toString().toLowerCase().contains(_query) ?? false) ||
            (row['primary_url']?.toString().toLowerCase().contains(_query) ?? false) ||
            (row['coverage_notes']?.toString().toLowerCase().contains(_query) ?? false)
          ).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Coverage health', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Register public official channels and trusted publishers. A saved link is not marked as working until the collection engine checks it.', style: TextStyle(color: muted)),
              const SizedBox(height: 14),
              Wrap(spacing: 20, runSpacing: 10, children: [
                _Metric(label: 'Tracked', value: '${rows.length}'),
                _Metric(label: 'Primary blocked', value: '$blocked'),
                _Metric(label: 'Fallback configured', value: '$ready'),
              ]),
            ]))),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search university or website',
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
            if (visibleRows.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No universities match this search.'))),
            ...visibleRows.map((row) => _CoverageCard(
              row: row,
              onAdd: () => _addChannel(row),
              onPause: _pauseChannel,
            )),
            const SizedBox(height: 12),
            Text('Collection status is reported separately from publication. New items enter the admin review queue and are never published automatically. Public pages only: no login, CAPTCHA, paywall or access-control bypass.', style: TextStyle(fontSize: 12, color: muted)),
          ]);
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
    Text(label, style: Theme.of(context).textTheme.labelSmall),
  ]);
}

class _CoverageCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final VoidCallback onAdd;
  final ValueChanged<String> onPause;
  const _CoverageCard({required this.row, required this.onAdd, required this.onPause});

  @override
  Widget build(BuildContext context) {
    final primary = (row['primary_status'] ?? 'unknown').toString();
    final fallback = (row['fallback_status'] ?? 'not_configured').toString();
    final urls = (row['fallback_urls'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    final primaryColor = primary == 'blocked' ? Colors.redAccent : (primary == 'available' ? AppColors.accentGreen : Colors.orange);
    final fallbackColor = fallback == 'available' ? AppColors.accentGreen : (fallback == 'partial' ? Colors.orange : Colors.redAccent);
    return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((row['university_name'] ?? 'University').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 9),
        Wrap(spacing: 7, runSpacing: 7, children: [
          _StatusChip(label: 'Primary: ${primary.replaceAll('_', ' ')}', color: primaryColor),
          _StatusChip(label: 'Alternatives: ${fallback.replaceAll('_', ' ')}', color: fallbackColor),
        ]),
        if ((row['primary_url'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8), SelectableText('Main website: ${row['primary_url']}', style: TextStyle(fontSize: 11, color: muted)),
        ],
        if (urls.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Registered alternative channels', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ...urls.map((url) => Padding(padding: const EdgeInsets.only(top: 5), child: Row(children: [
            Expanded(child: SelectableText(url, style: TextStyle(fontSize: 12, color: muted))),
            IconButton(tooltip: 'Pause or resume automatic collection', icon: const Icon(Icons.pause_circle_outline), onPressed: () => onPause(url)),
          ]))),
        ] else ...[
          const SizedBox(height: 8), Text('No alternative collection channel is configured yet.', style: TextStyle(fontSize: 12, color: muted)),
        ],
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
          onPressed: onAdd, icon: const Icon(Icons.add_link), label: const Text('Add alternative channel'),
        )),
        if ((row['coverage_notes'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8), Text(row['coverage_notes'].toString(), style: TextStyle(fontSize: 12, color: muted)),
        ],
        if (row['last_verified_at'] != null) Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text('Coverage record updated: ${row['last_verified_at']}', style: TextStyle(fontSize: 10, color: muted)),
        ),
      ]),
    ));
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
  );
}
