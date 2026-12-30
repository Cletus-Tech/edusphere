import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Real-time administrator queue for candidate face-visibility incidents.
/// The database RLS policies restrict this stream to admins and candidates
/// can only read their own incident records.
class CbtMalpracticeIncidentsScreen extends StatefulWidget {
  const CbtMalpracticeIncidentsScreen({super.key});

  @override
  State<CbtMalpracticeIncidentsScreen> createState() => _CbtMalpracticeIncidentsScreenState();
}

class _CbtMalpracticeIncidentsScreenState extends State<CbtMalpracticeIncidentsScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _incidents = _client
      .from('lenora_cbt_malpractice_incidents')
      .stream(primaryKey: ['id'])
      .order('detected_at', ascending: false);
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Malpractice Alerts')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _incidents,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Could not load malpractice alerts.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final incidents = snapshot.data!;
          final visible = incidents.where((incident) =>
            _query.isEmpty ||
            (incident['candidate_id']?.toString().toLowerCase().contains(_query) ?? false) ||
            (incident['exam_id']?.toString().toLowerCase().contains(_query) ?? false) ||
            (incident['status']?.toString().toLowerCase().contains(_query) ?? false)
          ).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search candidate, exam or status',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () { _searchController.clear(); setState(() => _query = ''); },
                      icon: const Icon(Icons.close),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              Expanded(
                child: incidents.isEmpty
                  ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No malpractice incidents have been reported. New alerts will appear here in real time.')))
                  : visible.isEmpty
                    ? const Center(child: Text('No incidents match this search.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: visible.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => _IncidentCard(incident: visible[index], client: _client),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  final Map<String, dynamic> incident;
  final SupabaseClient client;

  const _IncidentCard({required this.incident, required this.client});

  Future<void> _setStatus(BuildContext context, String status) async {
    try {
      final response = await client.functions.invoke(
        'gigatic-cbt-proctoring',
        body: {
          'action': 'admin_review',
          'session_id': incident['session_id'],
          'incident_id': incident['id'],
          'status': status,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        throw Exception('The administrator review could not be saved.');
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incident review updated.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this incident.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = incident['details'] is Map
        ? Map<String, dynamic>.from(incident['details'] as Map)
        : <String, dynamic>{};
    final explanation = (incident['candidate_explanation'] as String?)?.trim();
    final status = incident['status'] as String? ?? 'pending_review';
    final date = DateTime.tryParse(incident['detected_at']?.toString() ?? '')?.toLocal();
    final candidate = incident['candidate_id']?.toString() ?? 'Unknown';
    final candidateShort = candidate.length > 10 ? candidate.substring(0, 10) : candidate;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.deepOrange),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Face not detected', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                Chip(label: Text(status.replaceAll('_', ' '))),
              ],
            ),
            const SizedBox(height: 8),
            Text('Candidate: $candidateShort'),
            Text('Exam: ${incident['exam_id'] ?? '—'}'),
            Text('Session: ${incident['session_id'] ?? '—'}'),
            Text('Detected: ${date?.toString() ?? 'Unknown time'}'),
            Text('Evidence: ${details['face_count'] ?? 'not supplied'} face(s); ${details['detection_source'] ?? 'device detector'}'),
            const SizedBox(height: 12),
            Text(
              explanation == null || explanation.isEmpty
                  ? 'Candidate explanation: not yet submitted.'
                  : 'Candidate explanation: $explanation',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: status == 'under_review' ? null : () => _setStatus(context, 'under_review'),
                  child: const Text('Review'),
                ),
                OutlinedButton(
                  onPressed: status == 'cleared' ? null : () => _setStatus(context, 'cleared'),
                  child: const Text('Clear'),
                ),
                FilledButton(
                  onPressed: status == 'confirmed' ? null : () => _setStatus(context, 'confirmed'),
                  child: const Text('Confirm'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'AI/camera alerts are evidence for review, not a final finding by themselves.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
