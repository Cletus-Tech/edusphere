import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AcademicFacultyDepartmentManagerScreen extends StatefulWidget {
  const AcademicFacultyDepartmentManagerScreen({super.key});

  @override
  State<AcademicFacultyDepartmentManagerScreen> createState() => _AcademicFacultyDepartmentManagerScreenState();
}

class _AcademicFacultyDepartmentManagerScreenState extends State<AcademicFacultyDepartmentManagerScreen> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _institutions = [];
  List<Map<String, dynamic>> _faculties = [];
  List<Map<String, dynamic>> _departments = [];
  String? _institutionId;
  String _kind = 'faculty';
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final values = await Future.wait([
        _client.from('academic_institutions').select('id,name').order('name'),
        _client.from('academic_faculties').select('id,institution_id,name,slug,description,published').order('name'),
        _client.from('academic_departments').select('id,institution_id,faculty_id,name,slug,description,published').order('name'),
      ]);
      if (!mounted) return;
      setState(() {
        _institutions = List<Map<String, dynamic>>.from(values[0] as List);
        _faculties = List<Map<String, dynamic>>.from(values[1] as List);
        _departments = List<Map<String, dynamic>>.from(values[2] as List);
        _institutionId ??= _institutions.isEmpty ? null : _institutions.first['id'].toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  String _slug(String value) => value.toLowerCase().trim()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');

  Future<void> _edit([Map<String, dynamic>? current]) async {
    if (_institutionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add institutions first.')));
      return;
    }
    final name = TextEditingController(text: current?['name']?.toString() ?? '');
    final slug = TextEditingController(text: current?['slug']?.toString() ?? '');
    final description = TextEditingController(text: current?['description']?.toString() ?? '');
    String institutionId = current?['institution_id']?.toString() ?? _institutionId!;
    String? facultyId = current?['faculty_id']?.toString();
    final key = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) {
        final facultyOptions = _faculties.where((f) => f['institution_id'].toString() == institutionId).toList();
        return AlertDialog(
          title: Text('${current == null ? 'Add' : 'Edit'} ${_kind == 'faculty' ? 'faculty' : 'department'}'),
          content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: institutionId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Institution'),
                items: _institutions.map((i) => DropdownMenuItem(value: i['id'].toString(), child: Text(i['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) { if (v != null) setDialogState(() { institutionId = v; facultyId = null; }); },
              ),
              if (_kind == 'department')
                DropdownButtonFormField<String>(
                  value: facultyOptions.any((f) => f['id'].toString() == facultyId) ? facultyId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Faculty'),
                  items: facultyOptions.map((f) => DropdownMenuItem(value: f['id'].toString(), child: Text(f['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setDialogState(() => facultyId = v),
                  validator: (_) => facultyId == null ? 'Add/select a faculty first' : null,
                ),
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Official name'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
              TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'Unique slug (optional)')),
              TextFormField(controller: description, decoration: const InputDecoration(labelText: 'Description (optional)'), maxLines: 2),
              if (_kind == 'department' && facultyOptions.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 10), child: Text('Create a faculty for this institution first.', style: TextStyle(color: Colors.deepOrange))),
            ]),
          ))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: _kind == 'department' && facultyOptions.isEmpty ? null : () {
              if (key.currentState?.validate() ?? false) Navigator.pop(ctx, true);
            }, child: const Text('Save draft')),
          ],
        );
      }),
    );
    if (saved != true || !mounted) return;
    final table = _kind == 'faculty' ? 'academic_faculties' : 'academic_departments';
    final payload = <String, dynamic>{
      'institution_id': institutionId,
      if (_kind == 'department') 'faculty_id': facultyId,
      'name': name.text.trim(),
      'slug': slug.text.trim().isEmpty ? _slug(name.text) : slug.text.trim(),
      'description': description.text.trim().isEmpty ? null : description.text.trim(),
      'published': current?['published'] ?? false,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      if (current == null) {
        await _client.from(table).insert(payload);
      } else {
        await _client.from(table).update(payload).eq('id', current['id']);
      }
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save record: $e')));
    }
  }

  Future<void> _toggle(Map<String, dynamic> item) async {
    final table = _kind == 'faculty' ? 'academic_faculties' : 'academic_departments';
    try {
      await _client.from(table).update({'published': item['published'] != true, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', item['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update publication: $e')));
    }
  }

  Widget _summaryMetric(String label, String value, IconData icon) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(label, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
        ])),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final rows = (_kind == 'faculty' ? _faculties : _departments)
        .where((r) => _institutionId == null || r['institution_id'].toString() == _institutionId)
        .where((r) => query.isEmpty || r['name'].toString().toLowerCase().contains(query) || (r['slug']?.toString().toLowerCase().contains(query) ?? false) || (r['description']?.toString().toLowerCase().contains(query) ?? false))
        .toList();
    final publishedCount = rows.where((r) => r['published'] == true).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Faculties & Departments'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: Text('Add ${_kind == 'faculty' ? 'faculty' : 'department'}')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load catalogue. $_error')))
        : Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                value: _institutionId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Institution', border: OutlineInputBorder(), prefixIcon: Icon(Icons.account_balance_outlined)),
                items: _institutions.map((i) => DropdownMenuItem(value: i['id'].toString(), child: Text(i['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) => setState(() => _institutionId = v),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'faculty', label: Text('Faculties')), ButtonSegment(value: 'department', label: Text('Departments'))],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() { _kind = v.first; _searchController.clear(); }),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _summaryMetric('Total ${_kind == 'faculty' ? 'faculties' : 'departments'}', rows.length.toString(), Icons.account_tree_outlined)),
                const SizedBox(width: 10),
                Expanded(child: _summaryMetric('Published', publishedCount.toString(), Icons.public_outlined)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by name or description',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty ? null : IconButton(onPressed: () { _searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close)),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          )),
          Expanded(child: RefreshIndicator(onRefresh: _load, child: rows.isEmpty
            ? ListView(children: [const SizedBox(height: 100), Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(query.isEmpty ? 'No ${_kind}s for this institution yet. Use Add to create the first record.' : 'No matching ${_kind}s. Try another search.', textAlign: TextAlign.center)))])
            : ListView.builder(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), itemCount: rows.length, itemBuilder: (_, index) {
              final item = rows[index];
              final parent = _kind == 'department' ? _faculties.where((f) => f['id'].toString() == item['faculty_id'].toString()).firstOrNull : null;
              return Card(child: ListTile(
                title: Text(item['name'].toString()),
                subtitle: Text('${parent?['name'] ?? (_kind == 'faculty' ? 'Faculty' : 'Faculty not set')} · ${item['published'] == true ? 'Published' : 'Draft'}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) { if (v == 'edit') _edit(item); if (v == 'publish') _toggle(item); },
                  itemBuilder: (_) => [const PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'publish', child: Text(item['published'] == true ? 'Unpublish' : 'Publish'))],
                ),
              ));
            }))),
        ]),
    );
  }
}
