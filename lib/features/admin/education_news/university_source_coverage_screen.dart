import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/app_colors.dart';

/// Admin-only overview of whether each university can still be covered when
/// its main website is unavailable. Alternative channels are only listed
/// after they have been verified and added by an administrator.
class UniversitySourceCoverageScreen extends StatefulWidget {
  const UniversitySourceCoverageScreen({super.key});

  @override
  State<UniversitySourceCoverageScreen> createState() => _UniversitySourceCoverageScreenState();
}

class _UniversitySourceCoverageScreenState extends State<UniversitySourceCoverageScreen> {
  late final Stream<List<Map<String, dynamic>>> _coverage;

  @override
  void initState() {
    super.initState();
    _coverage = Supabase.instance.client
        .from('lenora_university_source_coverage')
        .stream(primaryKey: ['id'])
        .order('university_name');
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: const Text('University Information Coverage')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _coverage,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Coverage information could not be loaded. Confirm that this account has administrator access.\n\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snapshot.data!;
          final blocked = rows.where((e) => e['primary_status'] == 'blocked').length;
          final fallbackReady = rows.where((e) => e['fallback_status'] == 'available').length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withOpacity(.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Coverage health', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('A blocked university website is tracked separately from the availability of verified alternative channels.',
                      style: TextStyle(color: muted)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 20, runSpacing: 10, children: [
                    _CoverageMetric(label: 'Tracked', value: '${rows.length}'),
                    _CoverageMetric(label: 'Primary blocked', value: '$blocked'),
                    _CoverageMetric(label: 'Fallback ready', value: '$fallbackReady'),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              ...rows.map((row) => _CoverageCard(row: row)),
              const SizedBox(height: 12),
              Text(
                'Important: “Primary available” means the institution website is recorded as a public source; it does not mean the automated feed has passed a successful collection test. Alternative sources must be official public channels or clearly labelled trusted publishers. Lenora must not bypass logins, CAPTCHA, paywalls or website access restrictions.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CoverageMetric extends StatelessWidget {
  final String label;
  final String value;
  const _CoverageMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
    Text(label, style: Theme.of(context).textTheme.labelSmall),
  ]);
}

class _CoverageCard extends StatelessWidget {
  final Map<String, dynamic> row;
  const _CoverageCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final primary = (row['primary_status'] ?? 'unknown').toString();
    final fallback = (row['fallback_status'] ?? 'not_configured').toString();
    final urls = (row['fallback_urls'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
    final notes = (row['coverage_notes'] ?? '').toString();
    final muted = Theme.of(context).textTheme.bodySmall?.color ?? AppColors.textSecondary;
    final primaryColor = primary == 'blocked' ? Colors.redAccent : (primary == 'available' ? AppColors.accentGreen : Colors.orange);
    final fallbackColor = fallback == 'available' ? AppColors.accentGreen : (fallback == 'partial' ? Colors.orange : Colors.redAccent);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((row['university_name'] ?? 'University').toString(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 9),
          Wrap(spacing: 7, runSpacing: 7, children: [
            _StatusChip(label: 'Primary: ${primary.replaceAll('_', ' ')}', color: primaryColor),
            _StatusChip(label: 'Alternatives: ${fallback.replaceAll('_', ' ')}', color: fallbackColor),
          ]),
          if ((row['primary_url'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Main website: ${row['primary_url']}', style: TextStyle(fontSize: 11, color: muted)),
          ],
          if (urls.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Verified alternative channels', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            ...urls.map((url) => Padding(
              padding: const EdgeInsets.only(top: 3),
              child: SelectableText(url, style: TextStyle(fontSize: 12, color: muted)),
            )),
          ] else ...[
            const SizedBox(height: 8),
            Text('No verified alternative channel is configured yet.', style: TextStyle(fontSize: 12, color: muted)),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(notes, style: TextStyle(fontSize: 12, color: muted)),
          ],
          if (row['last_verified_at'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text('Coverage record checked: ${row['last_verified_at']}', style: TextStyle(fontSize: 10, color: muted)),
            ),
        ]),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
  );
}
