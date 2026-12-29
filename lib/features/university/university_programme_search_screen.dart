import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UniversityProgrammeSearchScreen extends StatefulWidget {
  const UniversityProgrammeSearchScreen({super.key});
  @override
  State<UniversityProgrammeSearchScreen> createState() => _UniversityProgrammeSearchScreenState();
}

class _UniversityProgrammeSearchScreenState extends State<UniversityProgrammeSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  String _ownership = '';
  String _query = '';
  bool _loading = false;
  String? _error;

  @override
  void initState() { super.initState(); _runSearch(); }

  @override
  void dispose() { _debounce?.cancel(); _controller.dispose(); super.dispose(); }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = value.trim();
      _runSearch();
    });
  }

  Future<void> _runSearch() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await Supabase.instance.client.rpc(
        'search_university_programmes',
        params: {'search_text': _query, 'ownership_filter': _ownership.isEmpty ? null : _ownership},
      );
      if (!mounted) return;
      setState(() {
        _results = (response as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'University search is temporarily unavailable. Please try again.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find a University & Course')),
      body: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
          child: TextField(
            controller: _controller,
            onChanged: _onQueryChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) { _query = v.trim(); _runSearch(); },
            decoration: InputDecoration(
              hintText: 'Try electrical, FUTA electrical, or electrical requirements',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controller.text.isEmpty ? null : IconButton(
                tooltip: 'Clear search',
                onPressed: () { _controller.clear(); _query = ''; _runSearch(); setState(() {}); },
                icon: const Icon(Icons.close_rounded),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        SizedBox(height: 44, child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          scrollDirection: Axis.horizontal,
          children: [
            _filterChip('All', ''), const SizedBox(width: 8),
            _filterChip('Federal', 'federal'), const SizedBox(width: 8),
            _filterChip('State', 'state'), const SizedBox(width: 8),
            _filterChip('Private', 'private'),
          ],
        )),
        const SizedBox(height: 6),
        Expanded(child: _loading && _results.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _runSearch, child: const Text('Try again')),
              ]))
            : _results.isEmpty
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Text(_query.isEmpty
                    ? 'No verified university programmes have been published yet.'
                    : 'No published programme matched “$_query”. Try fewer or different keywords.',
                    textAlign: TextAlign.center),
                ))
              : RefreshIndicator(
                  onRefresh: _runSearch,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _ProgrammeResultCard(row: _results[index]),
                  ),
                )),
      ])),
    );
  }

  Widget _filterChip(String label, String value) => ChoiceChip(
    label: Text(label),
    selected: _ownership == value,
    onSelected: (_) { setState(() => _ownership = value); _runSearch(); },
  );
}

class _ProgrammeResultCard extends StatelessWidget {
  final Map<String, dynamic> row;
  const _ProgrammeResultCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final criteria = (row['admission_criteria'] as List?) ?? const [];
    final theme = Theme.of(context);
    final location = [
      if ((row['ownership_type'] ?? '').toString().isNotEmpty) row['ownership_type'].toString(),
      if ((row['state_region'] ?? '').toString().isNotEmpty) row['state_region'].toString(),
    ].join(' · ');
    return Card(margin: EdgeInsets.zero, child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(row['institution_name']?.toString() ?? 'University',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (location.isNotEmpty) Text(location, style: theme.textTheme.bodySmall),
        const Divider(height: 20),
        Text((row['programme_name'] ?? '').toString().isEmpty
            ? 'Programme details not yet added'
            : row['programme_name'].toString(),
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        if ((row['department_name'] ?? '').toString().isNotEmpty)
          Text('Department: ${row['department_name']}', style: theme.textTheme.bodySmall),
        if ((row['programme_name'] ?? '').toString().isEmpty)
          const Text('This institution is listed, but its programme catalogue has not yet been verified and published.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 10),
        if (criteria.isEmpty)
          const Text('Admission requirements have not yet been verified and published for this programme.',
            style: TextStyle(fontSize: 12))
        else
          ...criteria.map((raw) => _AdmissionCriteriaView(criteria: Map<String, dynamic>.from(raw as Map))),
        if ((row['official_website'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          SelectableText('Official website: ${row['official_website']}',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
        ],
      ]),
    ));
  }
}

class _AdmissionCriteriaView extends StatelessWidget {
  final Map<String, dynamic> criteria;
  const _AdmissionCriteriaView({required this.criteria});

  @override
  Widget build(BuildContext context) {
    final subjects = (criteria['utme_subject_requirements'] as List?) ?? const [];
    final olevel = (criteria['olevel_requirements'] as List?) ?? const [];
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Verified admission information · ${criteria['admission_session'] ?? 'Session not stated'}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        if (criteria['jamb_minimum_score'] != null) Text('JAMB minimum: ${criteria['jamb_minimum_score']}'),
        if (criteria['historical_cutoff_score'] != null)
          Text('Historical ${criteria['cutoff_type'] ?? 'cut-off'}: ${criteria['historical_cutoff_score']} (not a guaranteed current cut-off)'),
        if (criteria['post_utme_required'] != null)
          Text(criteria['post_utme_required'] == true ? 'Post-UTME: Required' : 'Post-UTME: Not required'),
        if ((criteria['screening_method'] ?? '').toString().isNotEmpty)
          Text('Screening: ${criteria['screening_method']}'),
        if (subjects.isNotEmpty) Text('UTME subjects: ${subjects.join(', ')}'),
        if (olevel.isNotEmpty) Text('O’Level: ${olevel.join(', ')}'),
        if ((criteria['additional_requirements'] ?? '').toString().isNotEmpty)
          Text(criteria['additional_requirements'].toString()),
        if ((criteria['source_name'] ?? '').toString().isNotEmpty)
          Text('Source: ${criteria['source_name']}', style: Theme.of(context).textTheme.bodySmall),
        if ((criteria['source_url'] ?? '').toString().isNotEmpty)
          SelectableText(criteria['source_url'].toString(), style: Theme.of(context).textTheme.bodySmall),
      ],
    ));
  }
}
