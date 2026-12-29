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
  late final Stream<List<Map<String, dynamic>>> _queue;

  @override
  void initState() {
    super.initState();
    _queue = _client.from('academic_news').stream(primaryKey: ['id']).eq('published', false).order('created_at', ascending: false);
  }

  Future<void> _review(Map<String, dynamic> item, bool approve) async {
    final id = item['id']?.toString();
    if (id == null) return;
    try {
      await _client.from('academic_news').update({
        'published': approve,
        'verification_status': approve ? 'verified' : 'rejected',
        'editorial_status': approve ? 'approved' : 'rejected',
        'reviewed_by': _client.auth.currentUser?.id,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
        'published_at': approve ? DateTime.now().toUtc().toIso8601String() : item['published_at'],
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(approve ? 'Story approved and published.' : 'Story rejected.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update story: $e')));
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
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load review queue. Check administrator permissions.\n${snapshot.error}')));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!.where((x) => x['editorial_status'] == 'pending_review' || x['verification_status'] == 'pending_review').toList();
        if (items.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No stories are waiting for review.')));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final source = item['source_name']?.toString() ?? 'Unknown source';
            final excerpt = item['source_excerpt']?.toString() ?? item['summary']?.toString() ?? '';
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item['title']?.toString() ?? 'Untitled story', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Source: $source', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Text(excerpt.isEmpty ? 'No source excerpt was captured. Open the original source before deciding.' : excerpt),
                  const SizedBox(height: 8),
                  TextButton.icon(onPressed: () => _openSource(item['source_url']?.toString()), icon: const Icon(Icons.open_in_new), label: const Text('Open original report')),
                  const Divider(),
                  const Text('Check the original report, date, institution and any admission or financial claims before approval. Approval publishes the story to eligible students.'),
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, children: [
                    FilledButton.icon(onPressed: () => _review(item, true), icon: const Icon(Icons.verified_outlined), label: const Text('Verify & publish')),
                    OutlinedButton.icon(onPressed: () => _review(item, false), icon: const Icon(Icons.close), label: const Text('Reject')),
                  ]),
                ]),
              ),
            );
          },
        );
      },
    ),
  );
}
