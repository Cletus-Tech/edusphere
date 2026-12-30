import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/enums/institution_type.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'institution_detail_screen.dart';

/// Student-facing institution browser backed by the verified Supabase catalogue.
class InstitutionBrowseScreen extends StatefulWidget {
  final InstitutionType institutionType;
  const InstitutionBrowseScreen({super.key, this.institutionType = InstitutionType.university});
  @override
  State<InstitutionBrowseScreen> createState() => _InstitutionBrowseScreenState();
}

class _InstitutionBrowseScreenState extends State<InstitutionBrowseScreen> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();
  String _query = '';

  String get _type => switch (widget.institutionType) {
    InstitutionType.university => 'university',
    InstitutionType.polytechnic => 'polytechnic',
    InstitutionType.collegeOfEducation => 'college',
    _ => 'other',
  };

  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final stream = _client.from('academic_institutions').stream(primaryKey: ['id']).map((items) {
      final rows = items.where((row) => row['published'] == true &&
          row['verification_status'] == 'verified' &&
          row['institution_type'] == _type).toList();
      rows.sort((a, b) => (a['name'] ?? '').toString()
          .compareTo((b['name'] ?? '').toString()));
      return rows;
    });
    return Scaffold(
      appBar: AppBar(title: Text(widget.institutionType == InstitutionType.university
          ? 'Universities' : widget.institutionType.label)),
      body: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: SearchField(controller: _searchController,
            hintText: 'Search by institution name or state...',
            onChanged: (value) => setState(() => _query = value.trim().toLowerCase())),
        ),
        Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
            if (snapshot.hasError) return ErrorView(message: 'Could not load the verified institution catalogue. ${snapshot.error}');
            var rows = snapshot.data ?? const <Map<String, dynamic>>[];
            if (_query.isNotEmpty) {
              rows = rows.where((row) =>
                (row['name'] ?? '').toString().toLowerCase().contains(_query) ||
                (row['state_region'] ?? '').toString().toLowerCase().contains(_query)).toList();
            }
            if (rows.isEmpty) return EmptyView(
              icon: Icons.account_balance_outlined,
              message: _query.isEmpty ? 'No verified institutions have been published yet.'
                  : 'No institutions match “$_query”.');
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final row = rows[index];
                return Material(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => InstitutionDetailScreen(institutionId: row['id'].toString()))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(children: [
                        Container(width: 44, height: 44,
                          decoration: BoxDecoration(color: AppColors.primaryBlue.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.account_balance_rounded, color: AppColors.primaryBlue)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(row['name']?.toString() ?? 'Institution',
                            style: AppTextStyles.bodyLarge(Theme.of(context).textTheme.bodyLarge?.color ?? AppColors.textPrimary)
                                .copyWith(fontWeight: FontWeight.w600)),
                          Text([
                            if ((row['ownership_type'] ?? '').toString().isNotEmpty) row['ownership_type'].toString().toUpperCase(),
                            if ((row['state_region'] ?? '').toString().isNotEmpty) row['state_region'].toString(),
                          ].join(' · '), style: AppTextStyles.bodySmall(AppColors.textSecondary)),
                        ])),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      ]),
                    ),
                  ),
                );
              },
            );
          },
        )),
      ])),
    );
  }
}
