import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UniversityProgrammeSearchScreen extends StatefulWidget {
  const UniversityProgrammeSearchScreen({super.key});
  @override
  State<UniversityProgrammeSearchScreen> createState() => _UniversityProgrammeSearchScreenState();
}

class _UniversityProgrammeSearchScreenState extends State<UniversityProgrammeSearchScreen> {
  final _search = TextEditingController();
  String? _state;
  String? _courseArea;
  String? _priority;
  String _ownership = '';
  bool _openingResults = false;

  static const _zones = <String, List<String>>{
    'North Central': ['Benue','FCT','Kogi','Kwara','Nasarawa','Niger','Plateau'],
    'North East': ['Adamawa','Bauchi','Borno','Gombe','Taraba','Yobe'],
    'North West': ['Jigawa','Kaduna','Kano','Katsina','Kebbi','Sokoto','Zamfara'],
    'South East': ['Abia','Anambra','Ebonyi','Enugu','Imo'],
    'South South': ['Akwa Ibom','Bayelsa','Cross River','Delta','Edo','Rivers'],
    'South West': ['Ekiti','Lagos','Ogun','Ondo','Osun','Oyo'],
  };
  static const _courses = ['Engineering and Technology','Medicine and Health Sciences','Education','Agriculture','Business and Management','Law','Sciences','Arts and Humanities','Social Sciences','Environmental Sciences','Other professional fields'];
  static const _priorities = ['Close to home','Preferred course','Engineering and technology','Medicine and health','Education','Explore all universities'];

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<String?> _select(String title, List<String> options, String? selected) async {
    return showModalBottomSheet<String>(
      context: context, showDragHandle: true, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: SizedBox(
        height: MediaQuery.of(ctx).size.height * .72,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Text(title, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          Expanded(child: ListView(children: [
            ListTile(title: const Text('No preference'), trailing: selected == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, '__none__')),
            ...options.map((v) => ListTile(title: Text(v), trailing: selected == v ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, v))),
          ])),
        ]),
      )),
    );
  }

  Future<void> _pickLocation() async {
    final options = _zones.entries.expand((e) => [e.key, ...e.value]).toList();
    final result = await _select('Choose a location', options, _state);
    if (result != null) {
      setState(() => _state = result == '__none__' ? null : result);
      _maybeOpenCompletedPreferences();
    }
  }

  Future<void> _pickCourse() async {
    final v = await _select('Choose a course area', _courses, _courseArea);
    if (v != null) {
      setState(() => _courseArea = v == '__none__' ? null : v);
      _maybeOpenCompletedPreferences();
    }
  }

  Future<void> _pickPriority() async {
    final v = await _select('What matters most to you?', _priorities, _priority);
    if (v != null) {
      setState(() => _priority = v == '__none__' ? null : v);
      _maybeOpenCompletedPreferences();
    }
  }

  String get _query {
    final typed = _search.text.trim();
    if (typed.isNotEmpty) return typed;
    if (_state != null) return _state!;
    if (_courseArea != null) return _courseArea!;
    return switch (_priority) {
      'Engineering and technology' => 'Engineering',
      'Medicine and health' => 'Medicine',
      'Education' => 'Education',
      _ => '',
    };
  }

  void _reset() => setState(() {
    _search.clear(); _state = null; _courseArea = null; _priority = null; _ownership = '';
    _openingResults = false;
  });

  void _maybeOpenCompletedPreferences() {
    // Auto-open only when all three optional preference categories have a value.
    // Users who skip any category can still use the visible search button.
    if (_state != null && _courseArea != null && _priority != null) {
      _showResults();
    }
  }

  Future<void> _showResults() async {
    if (_openingResults || !mounted) return;
    _openingResults = true;
    try {
      await Navigator.of(context).push(PageRouteBuilder(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => _UniversitySearchResultsPage(
          query: _query,
          ownership: _ownership,
          location: _state,
          courseArea: _courseArea,
          priority: _priority,
        ),
      ));
    } finally {
      // A route transition can fail during teardown; never leave the
      // preference page permanently locked against opening results again.
      _openingResults = false;
    }
  }

  Widget _choiceTile({required IconData icon, required String title, required String value, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(12),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
          child: Row(children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ])),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Find a University'), actions: [
        TextButton(onPressed: _reset, child: const Text('Reset')),
      ]),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
        children: [
          Text('Find your university', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Tell us what you are looking for. You can leave every option blank and search all available universities.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 28),
          Text('SEARCH', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _showResults(),
            decoration: InputDecoration(
              hintText: 'University, course or keyword',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 28),
          Text('OPTIONAL PREFERENCES', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _choiceTile(icon: Icons.place_outlined, title: 'Preferred location', value: _state ?? 'Anywhere in Nigeria', onTap: _pickLocation),
          const SizedBox(height: 10),
          _choiceTile(icon: Icons.menu_book_outlined, title: 'Course area', value: _courseArea ?? 'Any course area', onTap: _pickCourse),
          const SizedBox(height: 10),
          _choiceTile(icon: Icons.tune, title: 'Your priority', value: _priority ?? 'No specific priority', onTap: _pickPriority),
          const SizedBox(height: 24),
          Text('INSTITUTION TYPE', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ownershipOption('All', ''), _ownershipOption('Federal', 'federal'),
            _ownershipOption('State', 'state'), _ownershipOption('Private', 'private'),
          ]),
          const SizedBox(height: 32),
          SizedBox(height: 54, child: FilledButton(
            onPressed: _showResults,
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('Show matching universities'), SizedBox(width: 8), Icon(Icons.arrow_forward),
            ]),
          )),
          const SizedBox(height: 12),
          Center(child: Text('You can change your preferences at any time.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        ],
      )),
    );
  }

  Widget _ownershipOption(String label, String value) => ChoiceChip(
    label: Text(label), selected: _ownership == value,
    onSelected: (_) => setState(() => _ownership = value),
  );
}

class _UniversitySearchResultsPage extends StatefulWidget {
  final String query;
  final String ownership;
  final String? location;
  final String? courseArea;
  final String? priority;
  const _UniversitySearchResultsPage({required this.query, required this.ownership, this.location, this.courseArea, this.priority});
  @override
  State<_UniversitySearchResultsPage> createState() => _UniversitySearchResultsPageState();
}

class _UniversitySearchResultsPageState extends State<_UniversitySearchResultsPage> {
  List<Map<String, dynamic>> _results = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await Supabase.instance.client.rpc('search_university_programmes', params: {
        'search_text': widget.query,
        'ownership_filter': widget.ownership.isEmpty ? null : widget.ownership,
      });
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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('University results')),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Try again')),
            ])))
          : _results.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.search_off, size: 42),
                const SizedBox(height: 14),
                Text(widget.query.isEmpty ? 'No verified university programmes are available yet.' : 'No published programme matched “${widget.query}”.',
                  textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 14),
                OutlinedButton.icon(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.tune), label: const Text('Edit search')),
              ])))
            : Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: Row(children: [
                  Expanded(child: Text('${_results.length} matching results', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  TextButton.icon(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                ])),
                Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _ProgrammeResultCard(row: _results[index]),
                ))),
              ]),
    );
  }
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
    return Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(row['institution_name']?.toString() ?? 'University', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (location.isNotEmpty) Text(location, style: theme.textTheme.bodySmall),
        const Divider(height: 22),
        Text((row['programme_name'] ?? '').toString().isEmpty ? 'Programme details not yet added' : row['programme_name'].toString(),
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        if ((row['department_name'] ?? '').toString().isNotEmpty) Text('Department: ${row['department_name']}', style: theme.textTheme.bodySmall),
        if ((row['programme_name'] ?? '').toString().isEmpty)
          const Text('This institution is listed, but its programme catalogue has not yet been verified and published.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 10),
        if (criteria.isEmpty)
          const Text('Admission requirements have not yet been verified and published for this programme.', style: TextStyle(fontSize: 12))
        else
          ...criteria.map((raw) => _AdmissionCriteriaView(criteria: Map<String, dynamic>.from(raw as Map))),
        if ((row['official_website'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          SelectableText('Official website: ${row['official_website']}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
        ],
      ],
    )));
  }
}

class _AdmissionCriteriaView extends StatelessWidget {
  final Map<String, dynamic> criteria;
  const _AdmissionCriteriaView({required this.criteria});
  @override
  Widget build(BuildContext context) {
    final subjects = (criteria['utme_subject_requirements'] as List?) ?? const [];
    final olevel = (criteria['olevel_requirements'] as List?) ?? const [];
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Verified admission information · ${criteria['admission_session'] ?? 'Session not stated'}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
      if (criteria['jamb_minimum_score'] != null) Text('JAMB minimum: ${criteria['jamb_minimum_score']}'),
      if (criteria['historical_cutoff_score'] != null) Text('Historical ${criteria['cutoff_type'] ?? 'cut-off'}: ${criteria['historical_cutoff_score']} (not a guaranteed current cut-off)'),
      if (criteria['post_utme_required'] != null) Text(criteria['post_utme_required'] == true ? 'Post-UTME: Required' : 'Post-UTME: Not required'),
      if ((criteria['screening_method'] ?? '').toString().isNotEmpty) Text('Screening: ${criteria['screening_method']}'),
      if (subjects.isNotEmpty) Text('UTME subjects: ${subjects.join(', ')}'),
      if (olevel.isNotEmpty) Text('O’Level: ${olevel.join(', ')}'),
      if ((criteria['additional_requirements'] ?? '').toString().isNotEmpty) Text(criteria['additional_requirements'].toString()),
      if ((criteria['source_name'] ?? '').toString().isNotEmpty) Text('Source: ${criteria['source_name']}', style: Theme.of(context).textTheme.bodySmall),
      if ((criteria['source_url'] ?? '').toString().isNotEmpty) SelectableText(criteria['source_url'].toString(), style: Theme.of(context).textTheme.bodySmall),
    ]));
  }
}
