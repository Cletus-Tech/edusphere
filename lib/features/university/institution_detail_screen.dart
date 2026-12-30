import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import 'university_programme_search_screen.dart';

/// Institution profile backed by the normalized Supabase catalogue.
class InstitutionDetailScreen extends StatelessWidget {
  final String institutionId;
  const InstitutionDetailScreen({super.key, required this.institutionId});

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    return Scaffold(
      appBar: AppBar(title: const Text('Institution details')),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: client.from('academic_institutions').select()
            .eq('id', institutionId).eq('published', true)
            .eq('verification_status', 'verified').maybeSingle(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
          if (snapshot.hasError) return ErrorView(message: 'Could not load institution details. ${snapshot.error}');
          final row = snapshot.data;
          if (row == null) return const ErrorView(message: 'This institution is not currently published in the verified catalogue.');
          final name = row['name']?.toString() ?? 'Institution';
          final location = [row['city'], row['state_region'], 'Nigeria']
              .where((v) => v != null && v.toString().trim().isNotEmpty).join(', ');
          return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
            Container(width: 64, height: 64,
              decoration: BoxDecoration(color: AppColors.primaryBlue.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.account_balance_rounded, size: 32, color: AppColors.primaryBlue)),
            const SizedBox(height: 18),
            Text(name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(location, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Chip(label: Text((row['ownership_type'] ?? 'Ownership not stated').toString().toUpperCase())),
              Chip(label: Text((row['institution_type'] ?? 'Institution').toString())),
              if (row['year_established'] != null) Chip(label: Text('Established ${row['year_established']}')),
            ]),
            if ((row['official_website'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText('Official website: ${row['official_website']}'),
            ],
            if ((row['official_admissions_url'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText('Admissions: ${row['official_admissions_url']}'),
            ],
            const SizedBox(height: 22),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: client.from('academic_programmes').select('id,name,qualification,department_id')
                  .eq('institution_id', institutionId).eq('published', true).order('name'),
              builder: (context, programmesSnapshot) {
                if (programmesSnapshot.hasError) {
                  return const Text('Programme information is temporarily unavailable.');
                }
                final programmes = programmesSnapshot.data ?? const <Map<String, dynamic>>[];
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Published programmes', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (programmesSnapshot.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator()
                  else if (programmes.isEmpty)
                    const Text('Programme details have not yet been verified and published for this institution.')
                  else
                    ...programmes.map((programme) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.school_outlined),
                      title: Text(programme['name']?.toString() ?? 'Programme'),
                      subtitle: Text((programme['qualification'] ?? '').toString()),
                    )),
                ]);
              },
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const UniversityProgrammeSearchScreen())),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Search admission requirements'),
            ),
            const SizedBox(height: 8),
            const Text('Admission cut-offs and requirements are shown only when their source and session have been verified.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]);
        },
      ),
    );
  }
}
