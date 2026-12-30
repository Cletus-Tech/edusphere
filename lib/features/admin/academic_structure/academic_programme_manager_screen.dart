import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Admin editor for the normalized programme catalogue used by student search.
/// New programme records are drafts until an administrator verifies and publishes them.
class AcademicProgrammeManagerScreen extends StatefulWidget {
  const AcademicProgrammeManagerScreen({super.key});

  @override
  State<AcademicProgrammeManagerScreen> createState() => _AcademicProgrammeManagerScreenState();
}

class _AcademicProgrammeManagerScreenState extends State<AcademicProgrammeManagerScreen> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  List<Map<String, dynamic>> _institutions = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _programmes = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _client.from('academic_institutions').select('id,name,verification_status,published').order('name'),
        _client.from('academic_departments').select('id,institution_id,name,published').order('name'),
        _client.from('academic_programmes').select('id,institution_id,department_id,name,slug,qualification,programme_code,duration_years,published').order('name'),
      ]);
      if (!mounted) return;
      setState(() {
        _institutions = List<Map<String, dynamic>>.from(results[0] as List);
        _departments = List<Map<String, dynamic>>.from(results[1] as List);
        _programmes = List<Map<String, dynamic>>.from(results[2] as List);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  String _slug(String value) => value.toLowerCase().trim()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  Future<void> _edit([Map<String, dynamic>? existing]) async {
    if (_institutions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add or import institutions first.')));
      return;
    }
    final name = TextEditingController(text: existing?['name']?.toString() ?? '');
    final slug = TextEditingController(text: existing?['slug']?.toString() ?? '');
    final qualification = TextEditingController(text: existing?['qualification']?.toString() ?? 'B.Eng.');
    final code = TextEditingController(text: existing?['programme_code']?.toString() ?? '');
    final duration = TextEditingController(text: existing?['duration_years']?.toString() ?? '5');
    String institutionId = existing?['institution_id']?.toString() ?? _institutions.first['id'].toString();
    String? departmentId = existing?['department_id']?.toString();
    if (!_departments.any((d) => d['id'].toString() == departmentId && d['institution_id'].toString() == institutionId)) {
      departmentId = _departments.where((d) => d['institution_id'].toString() == institutionId).isEmpty
          ? null
          : _departments.firstWhere((d) => d['institution_id'].toString() == institutionId)['id'].toString();
    }
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final departments = _departments.where((d) => d['institution_id'].toString() == institutionId).toList();
          return AlertDialog(
            title: Text(existing == null ? 'Add programme' : 'Edit programme'),
            content: SizedBox(width: 460, child: SingleChildScrollView(
              child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: institutionId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Institution'),
                  items: _institutions.map((i) => DropdownMenuItem(value: i['id'].toString(), child: Text(i['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: existing != null ? null : (v) {
                    if (v != null) setDialogState(() {
                      institutionId = v;
                      final matches = _departments.where((d) => d['institution_id'].toString() == v).toList();
                      departmentId = matches.isEmpty ? null : matches.first['id'].toString();
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: departmentId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Department'),
                  items: departments.map((d) => DropdownMenuItem(value: d['id'].toString(), child: Text(d['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setDialogState(() => departmentId = v),
                  validator: (_) => departmentId == null ? 'Create a department first' : null,
                ),
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Official programme name'), onChanged: (v) { if (slug.text.isEmpty || slug.text == _slug(name.text)) slug.text = _slug(v); }, validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
                TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'Unique slug'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
                TextFormField(controller: qualification, decoration: const InputDecoration(labelText: 'Qualification (e.g. B.Eng.)')),
                TextFormField(controller: code, decoration: const InputDecoration(labelText: 'Programme code (optional)')),
                TextFormField(controller: duration, decoration: const InputDecoration(labelText: 'Duration in years'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                if (departments.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 10), child: Text('This institution has no departments yet. Add its faculty and department before adding a programme.', style: TextStyle(color: Colors.deepOrange))),
              ])),
            )),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
              FilledButton(onPressed: departments.isEmpty ? null : () {
                if (formKey.currentState?.validate() ?? false) Navigator.pop(dialogContext, true);
              }, child: const Text('Save draft')),
            ],
          );
        },
      ),
    );
    if (saved != true || !mounted) return;
    final years = double.tryParse(duration.text.trim());
    try {
      final payload = <String, dynamic>{
        'institution_id': institutionId,
        'department_id': departmentId,
        'name': name.text.trim(),
        'slug': slug.text.trim().isEmpty ? _slug(name.text) : slug.text.trim(),
        'qualification': qualification.text.trim().isEmpty ? null : qualification.text.trim(),
        'programme_code': code.text.trim().isEmpty ? null : code.text.trim(),
        'duration_years': years,
        'published': existing?['published'] ?? false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (existing == null) {
        await _client.from('academic_programmes').insert(payload);
      } else {
        await _client.from('academic_programmes').update(payload).eq('id', existing['id']);
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Programme saved. Verify its official details before publishing.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save programme: $e')));
    }
  }

  Future<void> _toggle(Map<String, dynamic> programme) async {
    try {
      await _client.from('academic_programmes').update({
        'published': programme['published'] != true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', programme['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update programme: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final visible = _programmes.where((p) {
      final institution = _institutions.where((i) => i['id'].toString() == p['institution_id'].toString()).firstOrNull;
      final department = _departments.where((d) => d['id'].toString() == p['department_id'].toString()).firstOrNull;
      final text = '${p['name'] ?? ''} ${institution?['name'] ?? ''} ${department?['name'] ?? ''} ${p['qualification'] ?? ''}'.toLowerCase();
      return query.isEmpty || text.contains(query);
    }).toList();
    final published = _programmes.where((p) => p['published'] == true).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Programmes'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh'),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Add programme'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load academic catalogue. $_error')))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    children: [
                      Card(child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Programme catalogue', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('Programmes are linked to an institution and department. New records stay unpublished until verified.', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 14),
                          Row(children: [
                            Expanded(child: _ProgrammeMetric(label: 'Programmes', value: '${_programmes.length}')),
                            const SizedBox(width: 10),
                            Expanded(child: _ProgrammeMetric(label: 'Departments', value: '${_departments.length}')),
                            const SizedBox(width: 10),
                            Expanded(child: _ProgrammeMetric(label: 'Published', value: '$published')),
                          ]),
                        ]),
                      )),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search programme, school or department',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: query.isEmpty ? null : IconButton(onPressed: () { _searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close_rounded)),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('${visible.length} programmes', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: Text(_programmes.isEmpty ? 'No programmes have been added yet.' : 'No programmes match your search.')),
                        )
                      else
                        ...visible.map((p) {
                          final institution = _institutions.where((i) => i['id'].toString() == p['institution_id'].toString()).firstOrNull;
                          final department = _departments.where((d) => d['id'].toString() == p['department_id'].toString()).firstOrNull;
                          final isPublished = p['published'] == true;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                              leading: const CircleAvatar(child: Icon(Icons.school_outlined)),
                              title: Text(p['name']?.toString() ?? 'Unnamed programme', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${institution?['name'] ?? 'Institution'} · ${department?['name'] ?? 'Department'}\n${p['qualification'] ?? 'Qualification not set'} · ${isPublished ? 'Published' : 'Draft'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                tooltip: 'Programme actions',
                                onSelected: (v) { if (v == 'edit') _edit(p); if (v == 'publish') _toggle(p); },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(value: 'edit', child: Text('Edit programme')),
                                  PopupMenuItem(value: 'publish', child: Text(isPublished ? 'Unpublish' : 'Publish programme')),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}

class _ProgrammeMetric extends StatelessWidget {
  final String label;
  final String value;
  const _ProgrammeMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .55), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]),
  );
}
