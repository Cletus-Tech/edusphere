import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Editorial queue for automatically collected education news.
/// Nothing enters the student feed until an administrator verifies it.
class EducationNewsReviewScreen extends StatefulWidget {
  const EducationNewsReviewScreen({super.key});

  @override
  State<EducationNewsReviewScreen> createState() => _EducationNewsReviewScreenState();
}

class _EducationNewsReviewScreenState extends State<EducationNewsReviewScreen> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();
  String _query = '';
  late final Stream<List<Map<String, dynamic>>> _queue;
  bool _bulkReviewing = false;
  bool _scanning = false;
  Map<String, dynamic>? _lastScan;

  @override
  void initState() {
    super.initState();
    _queue = _client
        .from('academic_news')
        .stream(primaryKey: ['id'])
        .eq('editorial_status', 'pending_review')
        .order('created_at', ascending: false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _reviewPayload(bool approve, {dynamic publishedAt}) {
    final now = DateTime.now().toUtc().toIso8601String();
    return {
      'published': approve,
      'verification_status': approve ? 'verified' : 'rejected',
      'editorial_status': approve ? 'approved' : 'rejected',
      'reviewed_by': _client.auth.currentUser?.id,
      'reviewed_at': now,
      'published_at': approve ? now : publishedAt,
      'updated_at': now,
    };
  }

  Future<void> _review(Map<String, dynamic> item, bool approve) async {
    final id = item['id']?.toString();
    if (id == null) return;
    try {
      await _client.from('academic_news').update(
        _reviewPayload(approve, publishedAt: item['published_at']),
      ).eq('id', id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(approve ? 'Story approved and published.' : 'Story rejected.'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update story: $e')),
      );
    }
  }

  Future<void> _reviewAll(
    List<Map<String, dynamic>> items,
    bool approve,
  ) async {
    if (items.isEmpty || _bulkReviewing) return;
    final action = approve ? 'verify and publish' : 'reject';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? 'Verify all pending stories?' : 'Reject all pending stories?'),
        content: Text(
          'This will $action all ${items.length} stories currently waiting in this review queue. '
          '${approve ? 'They will become visible to eligible students.' : 'They will not be published.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(approve ? 'Verify all' : 'Reject all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ids = items.map((item) => item['id']).where((id) => id != null).toList();
    if (ids.isEmpty) return;
    setState(() => _bulkReviewing = true);
    try {
      await _client.from('academic_news').update(_reviewPayload(approve))
          .inFilter('id', ids);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${ids.length} stories ${approve ? 'verified and published' : 'rejected'}.'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bulk review failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _bulkReviewing = false);
    }
  }


  Future<void> _scanConnectedSources() async {
    if (_scanning) return;
    setState(() { _scanning = true; _lastScan = null; });
    try {
      final response = await _client.functions.invoke('lenora-education-monitor', body: {'force': true});
      final data = response.data;
      if (response.status < 200 || response.status >= 300 || data is! Map) {
        throw Exception(data is Map ? data['error'] ?? 'The scan could not be completed.' : 'Invalid scan response.');
      }
      if (!mounted) return;
      setState(() => _lastScan = Map<String, dynamic>.from(data));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Scan complete: $added new stories added to review.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('News scan failed: $error')));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _openSource(String? value) async {
    if (value == null || value.isEmpty) return;
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Education News Review')),
    body: StreamBuilder<List<Map<String, dynamic>>>(
      stream: _queue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load review queue. Check administrator permissions.\n${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!
            .where((x) => x['editorial_status'] == 'pending_review' ||
                x['verification_status'] == 'pending_review')
            .toList();
        final visibleItems = items.where((item) {
          if (_query.isEmpty) return true;
          final title = item['title']?.toString().toLowerCase() ?? '';
          final source = item['source_name']?.toString().toLowerCase() ?? '';
          return title.contains(_query) || source.contains(_query);
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Automatic source checker', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('Check every enabled education website and publisher. New findings are saved as pending stories for your review; nothing is published automatically.'),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: _scanning ? null : _scanConnectedSources,
                    icon: _scanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.travel_explore),
                    label: Text(_scanning ? 'Scanning connected sources…' : 'Scan Connected Sources'),
                  )),
                  if (_lastScan != null) ...[
                    const SizedBox(height: 10),
                    Text('Last scan: ${_lastScan!['sourcesProcessed'] ?? 0} sources processed • ${_lastScan!['report'] is List ? (_lastScan!['report'] as List).fold<int>(0, (sum, row) => sum + ((row is Map ? row['found'] : 0) as num? ?? 0).toInt()) : 0} items found • ${_lastScan!['report'] is List ? (_lastScan!['report'] as List).fold<int>(0, (sum, row) => sum + ((row is Map ? row['added'] : 0) as num? ?? 0).toInt()) : 0} new stories added', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${items.length} stories awaiting review',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search stories or sources',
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
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _bulkReviewing ? null : () => _reviewAll(items, true),
                  icon: _bulkReviewing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.done_all),
                  label: const Text('Verify all'),
                ),
                OutlinedButton.icon(
                  onPressed: _bulkReviewing ? null : () => _reviewAll(items, false),
                  icon: const Icon(Icons.block_outlined),
                  label: const Text('Reject all'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: Text('No stories are waiting for review. Run a source scan to discover new updates.'))),
            if (visibleItems.isEmpty && items.isNotEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: Text('No pending stories match this search.')),
              ),
            ...visibleItems.map((item) {
              final source = item['source_name']?.toString() ?? 'Unknown source';
              final excerpt = item['source_excerpt']?.toString() ??
                  item['summary']?.toString() ?? '';
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']?.toString() ?? 'Untitled story',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text('Source: $source', style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 8),
                      Text(excerpt.isEmpty
                          ? 'No source excerpt was captured. Open the original source before deciding.'
                          : excerpt),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => _openSource(item['source_url']?.toString()),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Open original report'),
                      ),
                      const Divider(),
                      const Text(
                        'Check the original report, date, institution and any admission or financial claims before approval. Approval publishes the story to eligible students.',
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: _bulkReviewing ? null : () => _review(item, true),
                            icon: const Icon(Icons.verified_outlined),
                            label: const Text('Verify & publish'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _bulkReviewing ? null : () => _review(item, false),
                            icon: const Icon(Icons.close),
                            label: const Text('Reject'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    ),
  );
}
