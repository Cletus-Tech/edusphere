import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AcademicAdmissionCriteriaManagerScreen extends StatefulWidget {
  const AcademicAdmissionCriteriaManagerScreen({super.key});

  @override
  State<AcademicAdmissionCriteriaManagerScreen> createState() => _AcademicAdmissionCriteriaManagerScreenState();
}

class _AcademicAdmissionCriteriaManagerScreenState extends State<AcademicAdmissionCriteriaManagerScreen> {
  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();
  bool _publishedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  List<Map<String, dynamic>> _institutions = [];
  List<Map<String, dynamic>> _programmes = [];
  List<Map<String, dynamic>> _criteria = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await Future.wait([
        _client.from('academic_institutions').select('id,name').order('name'),
        _client.from('academic_programmes').select('id,institution_id,name').order('name'),
        _client.from('academic_admission_criteria').select('*').order('admission_session', ascending: false),
      ]);
      if (!mounted) return;
      setState(() {
        _institutions = List<Map<String, dynamic>>.from(data[0] as List);
        _programmes = List<Map<String, dynamic>>.from(data[1] as List);
        _criteria = List<Map<String, dynamic>>.from(data[2] as List);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  List<String> _csv(String value) => value.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).toList();

  Future<void> _add() async {
    if (_institutions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add institutions first.')));
      return;
    }
    final session = TextEditingController(text: '2026/2027');
    final jamb = TextEditingController();
    final cutoff = TextEditingController();
    final screening = TextEditingController();
    final subjects = TextEditingController();
    final olevel = TextEditingController(text: 'English Language, Mathematics');
    final extra = TextEditingController();
    final sourceName = TextEditingController();
    final sourceUrl = TextEditingController();
    String institutionId = _institutions.first['id'].toString();
    String scope = 'programme';
    String? programmeId;
    String cutoffType = 'departmental_merit';
    String verification = 'unverified';
    bool? postUtme;
    final key = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) {
        final programmes = _programmes.where((p) => p['institution_id'].toString() == institutionId).toList();
        return AlertDialog(
          title: const Text('Add admission information'),
          content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: institutionId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Institution'),
                items: _institutions.map((i) => DropdownMenuItem(value: i['id'].toString(), child: Text(i['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) { if (v != null) setDialogState(() { institutionId = v; programmeId = null; }); },
              ),
              DropdownButtonFormField<String>(
                value: scope,
                decoration: const InputDecoration(labelText: 'Criteria applies to'),
                items: const [DropdownMenuItem(value: 'programme', child: Text('Specific programme')), DropdownMenuItem(value: 'institution', child: Text('Whole institution'))],
                onChanged: (v) => setDialogState(() { scope = v ?? 'programme'; programmeId = null; }),
              ),
              if (scope == 'programme')
                DropdownButtonFormField<String>(
                  value: programmeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Programme'),
                  items: programmes.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text(p['name'].toString(), overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setDialogState(() => programmeId = v),
                  validator: (_) => scope == 'programme' && programmeId == null ? 'Select a programme' : null,
                ),
              TextFormField(controller: session, decoration: const InputDecoration(labelText: 'Admission session'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
              TextFormField(controller: jamb, decoration: const InputDecoration(labelText: 'JAMB minimum score (optional)'), keyboardType: TextInputType.number),
              TextFormField(controller: cutoff, decoration: const InputDecoration(labelText: 'Historical cut-off score (optional)'), keyboardType: TextInputType.number),
              DropdownButtonFormField<String>(
                value: cutoffType,
                decoration: const InputDecoration(labelText: 'Cut-off type'),
                items: const [
                  DropdownMenuItem(value: 'general', child: Text('General')),
                  DropdownMenuItem(value: 'departmental_merit', child: Text('Departmental merit')),
                  DropdownMenuItem(value: 'catchment', child: Text('Catchment')),
                  DropdownMenuItem(value: 'el_ds', child: Text('ELDS')),
                  DropdownMenuItem(value: 'screening_aggregate', child: Text('Screening aggregate')),
                  DropdownMenuItem(value: 'other', child: Text('Other')),
                ],
                onChanged: (v) => setDialogState(() => cutoffType = v ?? 'other'),
              ),
              DropdownButtonFormField<bool?>(
                value: postUtme,
                decoration: const InputDecoration(labelText: 'Post-UTME required?'),
                items: const [
                  DropdownMenuItem<bool?>(value: null, child: Text('Not confirmed')),
                  DropdownMenuItem<bool?>(value: true, child: Text('Yes')),
                  DropdownMenuItem<bool?>(value: false, child: Text('No')),
                ],
                onChanged: (v) => setDialogState(() => postUtme = v),
              ),
              TextFormField(controller: screening, decoration: const InputDecoration(labelText: 'Screening method')),
              TextFormField(controller: subjects, decoration: const InputDecoration(labelText: 'UTME subjects (comma-separated)')),
              TextFormField(controller: olevel, decoration: const InputDecoration(labelText: 'O’Level requirements (comma-separated)')),
              TextFormField(controller: extra, decoration: const InputDecoration(labelText: 'Additional requirements'), maxLines: 2),
              TextFormField(controller: sourceName, decoration: const InputDecoration(labelText: 'Official source name')),
              TextFormField(controller: sourceUrl, decoration: const InputDecoration(labelText: 'Official source URL'), keyboardType: TextInputType.url),
              DropdownButtonFormField<String>(
                value: verification,
                decoration: const InputDecoration(labelText: 'Verification status'),
                items: const [
                  DropdownMenuItem(value: 'unverified', child: Text('Unverified draft')),
                  DropdownMenuItem(value: 'verified', child: Text('Verified')),
                  DropdownMenuItem(value: 'disputed', child: Text('Disputed')),
                  DropdownMenuItem(value: 'outdated', child: Text('Outdated')),
                ],
                onChanged: (v) => setDialogState(() => verification = v ?? 'unverified'),
              ),
              const Padding(padding: EdgeInsets.only(top: 10), child: Text('Only verified records with an official source can be published to student search. Historical cut-offs are labelled by session and are not guarantees.', style: TextStyle(fontSize: 12))),
            ]),
          ))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () {
              final valid = key.currentState?.validate() ?? false;
              final j = int.tryParse(jamb.text.trim());
              final c = int.tryParse(cutoff.text.trim());
              if (!valid) return;
              if (jamb.text.trim().isNotEmpty && (j == null || j < 0 || j > 400)) return;
              if (cutoff.text.trim().isNotEmpty && (c == null || c < 0 || c > 400)) return;
              if (verification == 'verified' && sourceUrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            }, child: const Text('Save')),
          ],
        );
      }),
    );
    if (saved != true || !mounted) return;
    final j = int.tryParse(jamb.text.trim());
    final c = int.tryParse(cutoff.text.trim());
    final isVerified = verification == 'verified' && sourceUrl.text.trim().isNotEmpty;
    try {
      await _client.from('academic_admission_criteria').insert({
        'institution_id': institutionId,
        'programme_id': scope == 'programme' ? programmeId : null,
        'criteria_scope': scope,
        'admission_session': session.text.trim(),
        'jamb_minimum_score': j,
        'historical_cutoff_score': c,
        'cutoff_type': cutoffType,
        'post_utme_required': postUtme,
        'screening_method': screening.text.trim().isEmpty ? null : screening.text.trim(),
        'utme_subject_requirements': _csv(subjects.text),
        'olevel_requirements': _csv(olevel.text),
        'additional_requirements': extra.text.trim().isEmpty ? null : extra.text.trim(),
        'source_name': sourceName.text.trim().isEmpty ? null : sourceName.text.trim(),
        'source_url': sourceUrl.text.trim().isEmpty ? null : sourceUrl.text.trim(),
        'verification_status': verification,
        'published': isVerified,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save admission information: $e')));
    }
  }

  Future<void> _toggle(Map<String, dynamic> row) async {
    final publish = row['published'] != true && row['verification_status'] == 'verified' && (row['source_url'] ?? '').toString().isNotEmpty;
    if (row['published'] != true && !publish) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verify the record and add its official source URL before publishing.')));
      return;
    }
    try {
      await _client.from('academic_admission_criteria').update({
        'published': publish,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', row['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update record: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final visible = _criteria.where((row) {
      final school = _institutions.where((i) => i['id'].toString() == row['institution_id'].toString()).firstOrNull;
      final programme = _programmes.where((p) => p['id'].toString() == (row['programme_id'] ?? '').toString()).firstOrNull;
      final published = row['published'] == true;
      final text = '${school?['name'] ?? ''} ${programme?['name'] ?? ''} ${row['admission_session'] ?? ''} ${row['verification_status'] ?? ''}'.toLowerCase();
      return (!_publishedOnly || published) && (query.isEmpty || text.contains(query));
    }).toList();
    final publishedCount = _criteria.where((r) => r['published'] == true).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Admission requirements'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh'),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add criteria')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load admission records. $_error')))
        : RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              Card(child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Admission information', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Keep entry requirements tied to the correct school, programme and admission session.', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _AdmissionMetric(label: 'All records', value: '${_criteria.length}')),
                    const SizedBox(width: 10),
                    Expanded(child: _AdmissionMetric(label: 'Published', value: '$publishedCount')),
                  ]),
                  const SizedBox(height: 10),
                  Text('Only verified records with an official source URL can be published.', style: Theme.of(context).textTheme.bodySmall),
                ]),
              )),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search school, programme or session',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isEmpty ? null : IconButton(onPressed: () { _searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close_rounded)),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('All records')),
                  ButtonSegment(value: true, label: Text('Published')),
                ],
                selected: {_publishedOnly},
                onSelectionChanged: (value) => setState(() => _publishedOnly = value.first),
              ),
              const SizedBox(height: 12),
              Text('${visible.length} records', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Center(child: Text(_criteria.isEmpty ? 'No admission criteria have been added yet.' : 'No records match your search.')),
                )
              else
                ...visible.map((row) {
                  final school = _institutions.where((i) => i['id'].toString() == row['institution_id'].toString()).firstOrNull;
                  final programme = _programmes.where((p) => p['id'].toString() == (row['programme_id'] ?? '').toString()).firstOrNull;
                  final isPublished = row['published'] == true;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      leading: const CircleAvatar(child: Icon(Icons.fact_check_outlined)),
                      title: Text(school?['name']?.toString() ?? 'Institution', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${programme?['name'] ?? 'Institution-wide'} · ${row['admission_session']}\n${row['verification_status']} · ${isPublished ? 'Published' : 'Draft'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Admission record actions',
                        onSelected: (v) { if (v == 'publish') _toggle(row); },
                        itemBuilder: (_) => [PopupMenuItem(value: 'publish', child: Text(isPublished ? 'Unpublish' : 'Publish if verified'))],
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

class _AdmissionMetric extends StatelessWidget {
  final String label;
  final String value;
  const _AdmissionMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .55), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]),
  );
}
