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
  final _searchController = TextEditingController();
  bool _showPublishedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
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
        title: const Text('University catalogue'),
        actions: [
          IconButton(
            tooltip: 'Bulk import institutions',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkInstitutionImportScreen())),
          ),
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: () => setState(() {})),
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
          if (snapshot.hasError) return ErrorView(message: 'Could not load the institution catalogue. Check your admin access and connection. ${snapshot.error}');
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final verifiedCount = rows.where((r) => r['published'] == true && r['verification_status'] == 'verified').length;
          final query = _searchController.text.trim().toLowerCase();
          final visibleRows = rows.where((item) {
            final isPublished = item['published'] == true && item['verification_status'] == 'verified';
            final matchesStatus = !_showPublishedOnly || isPublished;
            final searchable = '${item['name'] ?? ''} ${item['state_region'] ?? ''} ${item['ownership_type'] ?? ''}'.toLowerCase();
            return matchesStatus && (query.isEmpty || searchable.contains(query));
          }).toList();

          return RefreshIndicator(
            onRefresh: () async { if (mounted) setState(() {}); },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Institution records', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 5),
                        Text('Manage the schools that appear in Lenora search.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(child: _CatalogueMetric(label: 'All records', value: '${rows.length}')),
                            const SizedBox(width: 10),
                            Expanded(child: _CatalogueMetric(label: 'Verified & live', value: '$verifiedCount')),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Imported records stay as drafts until their official details are checked.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkInstitutionImportScreen())),
                            icon: const Icon(Icons.upload_file_rounded),
                            label: const Text('Bulk import institutions'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search institution or state',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty ? null : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () { _searchController.clear(); setState(() {}); },
                      icon: const Icon(Icons.close_rounded),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('All records')),
                    ButtonSegment(value: true, label: Text('Verified & live')),
                  ],
                  selected: {_showPublishedOnly},
                  onSelectionChanged: (value) => setState(() => _showPublishedOnly = value.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('${visibleRows.length} institutions', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkInstitutionImportScreen())),
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('Import'),
                    ),
                  ],
                ),
                if (rows.isEmpty)
                  const EmptyView(icon: Icons.account_balance_outlined, message: 'No institutions yet. Add one or use bulk import.')
                else if (visibleRows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(child: Text('No institutions match this search.')),
                  )
                else
                  ...visibleRows.map((item) {
                    final published = item['published'] == true && item['verification_status'] == 'verified';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        leading: const CircleAvatar(child: Icon(Icons.account_balance_rounded)),
                        title: Text(item['name'] as String? ?? 'Unnamed institution', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${(item['ownership_type'] ?? 'other').toString().toUpperCase()} · ${item['state_region'] ?? 'State not set'}\n${published ? 'Published and verified' : 'Draft / not visible to students'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: published ? AppColors.success : AppColors.textSecondary),
                          ),
                        ),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Institution actions',
                          onSelected: (value) {
                            if (value == 'edit') _editInstitution(item);
                            if (value == 'publish') _togglePublication(item);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                            PopupMenuItem(value: 'publish', child: Text(published ? 'Unpublish' : 'Mark verified & publish')),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CatalogueMetric extends StatelessWidget {
  final String label;
  final String value;
  const _CatalogueMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.accentGreen.withOpacity(.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
      ],
    ),
  );
}
