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
  List<Map<String, dynamic>> _results = [];
  String _ownership = '';
  String _query = '';
  String? _priority;
  String? _zone;
  String? _state;
  String? _specialisation;
  bool _loading = false;
  String? _error;

  static const _statesByZone = <String, List<String>>{
    'North Central': ['Benue','FCT','Kogi','Kwara','Nasarawa','Niger','Plateau'],
    'North East': ['Adamawa','Bauchi','Borno','Gombe','Taraba','Yobe'],
    'North West': ['Jigawa','Kaduna','Kano','Katsina','Kebbi','Sokoto','Zamfara'],
    'South East': ['Abia','Anambra','Ebonyi','Enugu','Imo'],
    'South South': ['Akwa Ibom','Bayelsa','Cross River','Delta','Edo','Rivers'],
    'South West': ['Ekiti','Lagos','Ogun','Ondo','Osun','Oyo'],
  };

  static const _specialisations = [
    'Engineering and Technology','Medicine and Health Sciences','Education',
    'Agriculture','Business and Management','Law','Sciences',
    'Arts and Humanities','Social Sciences','Environmental Sciences',
    'Other professional fields',
  ];

  static const _priorities = [
    'Close to home','Preferred course','Engineering and technology',
    'Medicine and health','Education','Explore all universities',
  ];

  @override
  void initState() { super.initState(); _runSearch(); }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  String get _effectiveQuery {
    final typed = _controller.text.trim();
    if (typed.isNotEmpty) return typed;
    if (_state != null) return _state!;
    if (_specialisation != null) return _specialisation!;
    if (_zone != null) return _zone!;
    return switch (_priority) {
      'Engineering and technology' => 'Engineering',
      'Medicine and health' => 'Medicine',
      'Education' => 'Education',
      _ => '',
    };
  }

  Future<void> _runSearch() async {
    setState(() { _loading = true; _error = null; _query = _effectiveQuery; });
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

  Future<void> _choose({
    required String title,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onSelected,
  }) async {
    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .68,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text(title, style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Expanded(child: ListView(
                children: [
                  RadioListTile<String?>(
                    value: null, groupValue: selected,
                    title: const Text('No preference'),
                    onChanged: (_) => Navigator.pop(sheetContext, '__none__'),
                  ),
                  ...options.map((option) => RadioListTile<String?>(
                    value: option, groupValue: selected,
                    title: Text(option),
                    onChanged: (_) => Navigator.pop(sheetContext, option),
                  )),
                ],
              )),
            ],
          ),
        ),
      ),
    );
    if (result == null) return;
    onSelected(result == '__none__' ? null : result);
    if (mounted) setState(() {});
  }

  Future<void> _chooseLocation() async {
    final result = await showModalBottomSheet<String?>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (sheetContext) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .72,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Text('Preferred location', style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          Expanded(child: ListView(children: [
            RadioListTile<String?>(value: null, groupValue: _state,
              title: const Text('Anywhere in Nigeria'),
              onChanged: (_) => Navigator.pop(sheetContext, '__none__')),
            ..._statesByZone.entries.expand((entry) => [
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(entry.key, style: Theme.of(sheetContext).textTheme.labelLarge)),
              ...entry.value.map((state) => RadioListTile<String?>(
                value: state, groupValue: _state, title: Text(state),
                onChanged: (_) => Navigator.pop(sheetContext, state),
              )),
            ]),
          ])),
        ]),
      )),
    );
    if (result == null) return;
    setState(() {
      _state = result == '__none__' ? null : result;
      _zone = _state == null ? null : _statesByZone.entries.firstWhere((e) => e.value.contains(_state)).key;
    });
  }

  void _clearFilters() {
    setState(() {
      _priority = null; _zone = null; _state = null; _specialisation = null;
      _ownership = ''; _controller.clear(); _query = '';
    });
    _runSearch();
  }

  String _filterLabel(String? value, String fallback) => value ?? fallback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Find a University')),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          children: [
            Text('Your next step starts here.', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Search universities and programmes across Nigeria. You can search directly or add optional preferences.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 22),
            TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _runSearch(),
              decoration: InputDecoration(
                hintText: 'Enter a university or course',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty ? null : IconButton(
                  tooltip: 'Clear search text',
                  onPressed: () { _controller.clear(); setState(() {}); _runSearch(); },
                  icon: const Icon(Icons.close),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: Text('Refine your search', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              TextButton(onPressed: _clearFilters, child: const Text('Reset')),
            ]),
            const SizedBox(height: 8),
            _filterButton(
              icon: Icons.location_on_outlined,
              title: 'Location',
              value: _state ?? _zone ?? 'Anywhere in Nigeria',
              onTap: _chooseLocation,
            ),
            const SizedBox(height: 10),
            _filterButton(
              icon: Icons.school_outlined,
              title: 'Course area',
              value: _filterLabel(_specialisation, 'Any course area'),
              onTap: () => _choose(title: 'Choose a course area', options: _specialisations,
                selected: _specialisation, onSelected: (v) => _specialisation = v),
            ),
            const SizedBox(height: 10),
            _filterButton(
              icon: Icons.tune,
              title: 'What matters to you?',
              value: _filterLabel(_priority, 'No specific priority'),
              onTap: () => _choose(title: 'Choose your priority', options: _priorities,
                selected: _priority, onSelected: (v) => _priority = v),
            ),
            const SizedBox(height: 20),
            Text('Institution ownership', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _ownershipChip('All', ''),
              _ownershipChip('Federal', 'federal'),
              _ownershipChip('State', 'state'),
              _ownershipChip('Private', 'private'),
            ]),
            const SizedBox(height: 20),
            SizedBox(height: 50, child: FilledButton.icon(
              onPressed: _loading ? null : _runSearch,
              icon: const Icon(Icons.search),
              label: const Text('Search universities'),
            )),
          ],
        )),
        const Divider(height: 1),
        Expanded(flex: 2, child: _loading && _results.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
                mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _runSearch, child: const Text('Try again')),
                ],
              )))
            : _results.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(
                  _query.isEmpty
                    ? 'No verified university programmes have been published yet.'
                    : 'No published programme matched “$_query”. Try another search.',
                  textAlign: TextAlign.center,
                )))
              : RefreshIndicator(onRefresh: _runSearch, child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _ProgrammeResultCard(row: _results[index]),
                )),
        ),
      ])),
    );
  }

  Widget _filterButton({required IconData icon, required String title, required String value, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: theme.dividerColor.withOpacity(.55))),
          child: Row(children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 3),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ])),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }

  Widget _ownershipChip(String label, String value) => ChoiceChip(
    label: Text(label), selected: _ownership == value,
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
            ? 'Programme details not yet added' : row['programme_name'].toString(),
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        if ((row['department_name'] ?? '').toString().isNotEmpty)
          Text('Department: ${row['department_name']}', style: theme.textTheme.bodySmall),
        if ((row['programme_name'] ?? '').toString().isEmpty)
          const Text('This institution is listed, but its programme catalogue has not yet been verified and published.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 10),
        if (criteria.isEmpty)
          const Text('Admission requirements have not yet been verified and published for this programme.', style: TextStyle(fontSize: 12))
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
