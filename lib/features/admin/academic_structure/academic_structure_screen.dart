import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import 'bulk_institution_import_screen.dart';

/// Admin institution catalogue backed by the normalized Supabase source
/// used by Lenora's university search. This intentionally replaces the
/// retired Firestore institution hierarchy entry point.
class AcademicStructureScreen extends StatefulWidget {
  const AcademicStructureScreen({super.key});

  @override
  State<AcademicStructureScreen> createState() => _AcademicStructureScreenState();
}

class _AcademicStructureScreenState extends State<AcademicStructureScreen> {
  final _client = Supabase.instance.client;
  late final Stream<List<Map<String, dynamic>>> _institutions = _client
      .from('academic_institutions')
      .stream(primaryKey: ['id'])
      .order('name');

  Future<void> _editInstitution([Map<String, dynamic>? current]) async {
    final name = TextEditingController(text: current?['name'] as String? ?? '');
    final slug = TextEditingController(text: current?['slug'] as String? ?? '');
    final state = TextEditingController(text: current?['state_region'] as String? ?? '');
    final website = TextEditingController(text: current?['official_website'] as String? ?? '');
    var ownership = current?['ownership_type'] as String? ?? 'other';
    var type = current?['institution_type'] as String? ?? 'university';
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(current == null ? 'Add institution' : 'Edit institution'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Official institution name'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
                TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'Unique slug (e.g. federal-university-of-technology-akure)'), validator: (v) => v == null || !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(v.trim()) ? 'Use lowercase words separated by hyphens' : null),
                TextFormField(controller: state, decoration: const InputDecoration(labelText: 'State / FCT')),
                TextFormField(controller: website, decoration: const InputDecoration(labelText: 'Official website URL'), keyboardType: TextInputType.url),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Institution type'),
                  items: const [DropdownMenuItem(value: 'university', child: Text('University')), DropdownMenuItem(value: 'polytechnic', child: Text('Polytechnic')), DropdownMenuItem(value: 'college', child: Text('College')), DropdownMenuItem(value: 'other', child: Text('Other'))],
                  onChanged: (v) { if (v != null) setDialogState(() => type = v); },
                ),
                DropdownButtonFormField<String>(
                  value: ownership,
                  decoration: const InputDecoration(labelText: 'Ownership'),
                  items: const [DropdownMenuItem(value: 'federal', child: Text('Federal')), DropdownMenuItem(value: 'state', child: Text('State')), DropdownMenuItem(value: 'private', child: Text('Private')), DropdownMenuItem(value: 'other', child: Text('Other / unknown'))],
                  onChanged: (v) { if (v != null) setDialogState(() => ownership = v); },
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () { if (form.currentState?.validate() ?? false) Navigator.pop(dialogContext, true); }, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final websiteValue = website.text.trim();
    if (websiteValue.isNotEmpty && (Uri.tryParse(websiteValue)?.hasScheme != true || Uri.tryParse(websiteValue)?.hasAuthority != true)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a complete website URL, including https://')));
      return;
    }
    final payload = <String, dynamic>{
      'name': name.text.trim(),
      'slug': slug.text.trim(),
      'institution_type': type,
      'ownership_type': ownership,
      'state_region': state.text.trim().isEmpty ? null : state.text.trim(),
      'official_website': websiteValue.isEmpty ? null : websiteValue,
      'country_code': 'NG',
      'verification_status': current?['verification_status'] ?? 'draft',
      'published': current?['published'] ?? false,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      if (current == null) {
        await _client.from('academic_institutions').insert(payload);
      } else {
        await _client.from('academic_institutions').update(payload).eq('id', current['id']);
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Institution saved. Keep it unpublished until its official details are verified.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save institution: $e')));
    }
  }

  Future<void> _togglePublication(Map<String, dynamic> item) async {
    final publish = item['published'] != true;
    try {
      await _client.from('academic_institutions').update({
        'published': publish,
        'verification_status': publish ? 'verified' : 'draft',
        'verified_at': publish ? DateTime.now().toUtc().toIso8601String() : null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', item['id']);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update publication: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('University Catalogue'),
        actions: [
          IconButton(
            tooltip: 'Bulk import institutions',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkInstitutionImportScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _editInstitution,
        icon: const Icon(Icons.add),
        label: const Text('Add institution'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _institutions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
          if (snapshot.hasError) return ErrorView(message: 'Could not load the Supabase institution catalogue. Check your admin access and connection. ${snapshot.error}');
          final rows = snapshot.data ?? const [];
          if (rows.isEmpty) return const EmptyView(icon: Icons.account_balance_outlined, message: 'No institutions in the catalogue yet. Use Bulk Import or Add Institution.');
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              CustomCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('One catalogue for Lenora', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 6),
                Text('${rows.length} institution records · ${rows.where((r) => r['published'] == true && r['verification_status'] == 'verified').length} verified and visible to students.'),
                const SizedBox(height: 8),
                const Text('New imports remain drafts. Verify official details before publishing them to student search.', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkInstitutionImportScreen())),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Bulk upload institutions (CSV / JSON)'),
                )),
              ])),
              const SizedBox(height: 12),
              ...rows.map((item) {
                final published = item['published'] == true && item['verification_status'] == 'verified';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CustomCard(child: Row(children: [
                    const Icon(Icons.account_balance_rounded, color: AppColors.primaryBlue),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item['name'] as String? ?? 'Unnamed institution', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${(item['ownership_type'] ?? 'other').toString().toUpperCase()} · ${item['state_region'] ?? 'State not set'}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      Text(published ? 'Published and verified' : 'Draft / not visible to students', style: TextStyle(fontSize: 12, color: published ? AppColors.success : AppColors.textSecondary)),
                    ])),
                    PopupMenuButton<String>(
                      onSelected: (v) { if (v == 'edit') _editInstitution(item); if (v == 'publish') _togglePublication(item); },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                        PopupMenuItem(value: 'publish', child: Text(published ? 'Unpublish' : 'Mark verified & publish')),
                      ],
                    ),
                  ])),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
