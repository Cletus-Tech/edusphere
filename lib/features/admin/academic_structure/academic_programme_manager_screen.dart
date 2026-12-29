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
    return Scaffold(
      appBar: AppBar(title: const Text('Programmes & Departments'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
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
                      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_programmes.length} programmes · ${_departments.length} departments', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        const Text('Create programmes only after confirming the institution and department from official university sources. New records remain unpublished drafts.'),
                      ]))),
                      if (_programmes.isEmpty)
                        const Padding(padding: EdgeInsets.all(24), child: Text('No programmes have been added yet.')),
                      ..._programmes.map((p) {
                        final institution = _institutions.where((i) => i['id'].toString() == p['institution_id'].toString()).firstOrNull;
                        final department = _departments.where((d) => d['id'].toString() == p['department_id'].toString()).firstOrNull;
                        return Card(child: ListTile(
                          title: Text(p['name']?.toString() ?? 'Unnamed programme'),
                          subtitle: Text('${institution?['name'] ?? 'Institution'} · ${department?['name'] ?? 'Department'} · ${p['published'] == true ? 'Published' : 'Draft'}'),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) { if (v == 'edit') _edit(p); if (v == 'publish') _toggle(p); },
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(value: 'publish', child: Text(p['published'] == true ? 'Unpublish' : 'Publish programme')),
                            ],
                          ),
                        ));
                      }),
                    ],
                  ),
                ),
    );
  }
}
