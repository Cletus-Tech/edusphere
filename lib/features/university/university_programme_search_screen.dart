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
  String? _priority;
  String? _zone;
  String? _state;
  String? _specialisation;
  String? _learningStyle;
  String _customText = '';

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
  bool _loading = false;
  String? _error;

  @override
  void initState() { super.initState(); _runSearch(); }

  @override
  void dispose() { _debounce?.cancel(); _controller.dispose(); super.dispose(); }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _customText = value.trim();
      _query = _effectiveQuery;
      _runSearch();
    });
  }

  String get _effectiveQuery {
    if (_customText.trim().isNotEmpty) return _customText.trim();
    if (_state != null) return _state!;
    if (_specialisation != null) return _specialisation!;
    if (_zone != null) return _zone!;
    if (_priority != null && _priority != 'Explore all universities') {
      return switch (_priority) {
        'Medical university' => 'Medicine',
        'Strong technology and engineering programmes' => 'Engineering',
        'Strong education programmes' => 'Education',
        _ => '',
      };
    }
    return '';
  }

  void _applyGuidedChoices() {
    _query = _effectiveQuery;
    _controller.text = _customText;
    _runSearch();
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
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: _guidedFinder(context),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
          child: TextField(
            controller: _controller,
            onChanged: _onQueryChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) { _query = v.trim(); _runSearch(); },
            decoration: InputDecoration(
              hintText: 'Optional: type a university, course, state or preference',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controller.text.isEmpty ? null : IconButton(
                tooltip: 'Clear search',
                onPressed: () { _controller.clear(); _customText = ''; _query = _effectiveQuery; _runSearch(); setState(() {}); },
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
            _filterChip('Any ownership', ''), const SizedBox(width: 8),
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

  Widget _guidedFinder(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.explore_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Find My University',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => setState(() {
            _priority = null; _zone = null; _state = null; _specialisation = null;
            _learningStyle = null; _customText = ''; _controller.clear();
            _ownership = ''; _query = '';
            _runSearch();
          }), child: const Text('Clear')),
        ]),
        Text('Answer only what you want. Every question is optional.',
          style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        _choiceSection('What matters most to you?', _priority, [
          'Find a university close to home',
          'Find the best university for my preferred course',
          'Strong technology and engineering programmes',
          'Medical university','Strong education programmes','Explore all universities',
        ], (v) => setState(() => _priority = v)),
        const SizedBox(height: 10),
        _choiceSection('Where would you prefer to study?', _zone, [
          'Anywhere in Nigeria', ..._statesByZone.keys,
        ], (v) => setState(() {
          _zone = v == 'Anywhere in Nigeria' ? null : v;
          if (_state != null && _zone != null && !_statesByZone[_zone]!.contains(_state)) _state = null;
        })),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _state,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Preferred state (optional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: _statesByZone.entries.expand((e) => e.value.map((s) =>
            DropdownMenuItem(value: s, child: Text(s)))).toList(),
          onChanged: (v) => setState(() {
            _state = v;
            if (v != null) {
              _zone = _statesByZone.entries.firstWhere((e) => e.value.contains(v)).key;
            }
          }),
        ),
        const SizedBox(height: 10),
        _choiceSection('What area interests you?', _specialisation, _specialisations,
          (v) => setState(() => _specialisation = v)),
        const SizedBox(height: 10),
        _choiceSection('Preferred learning environment (optional)', _learningStyle, [
          'Practical and hands-on','Research-focused','Broad academic programmes',
          'Specialised professional training','No preference',
        ], (v) => setState(() => _learningStyle = v == 'No preference' ? null : v)),
        const SizedBox(height: 10),
        Text('Not seeing your exact option? Type it here (optional).',
          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _controller,
          onChanged: (v) { _customText = v; _onQueryChanged(v); },
          decoration: const InputDecoration(
            hintText: 'Enter a course, university, town or preference',
            prefixIcon: Icon(Icons.edit_outlined),
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: FilledButton.icon(
            onPressed: _applyGuidedChoices,
            icon: const Icon(Icons.search),
            label: const Text('Find universities'),
          )),
          const SizedBox(width: 8),
          TextButton(onPressed: () {
            setState(() {
              _priority = null; _zone = null; _state = null; _specialisation = null;
              _learningStyle = null; _customText = ''; _controller.clear();
              _query = ''; _ownership = '';
            });
            _runSearch();
          }, child: const Text('Skip all')),
        ]),
      ]),
    );
  }

  Widget _choiceSection(String title, String? selected, List<String> options,
      ValueChanged<String?> onSelected) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      const SizedBox(height: 5),
      Wrap(spacing: 6, runSpacing: 2, children: [
        ChoiceChip(label: const Text('No preference'), selected: selected == null,
          onSelected: (_) => onSelected(null)),
        ...options.map((option) => ChoiceChip(
          label: Text(option), selected: selected == option,
          onSelected: (_) => onSelected(selected == option ? null : option),
        )),
      ]),
    ]);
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
