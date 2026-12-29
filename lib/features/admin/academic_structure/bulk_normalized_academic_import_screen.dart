import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/utils/result.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';

class BulkNormalizedAcademicImportScreen extends StatefulWidget {
  const BulkNormalizedAcademicImportScreen({super.key});

  @override
  State<BulkNormalizedAcademicImportScreen> createState() => _BulkNormalizedAcademicImportScreenState();
}

enum _AcademicImportType { faculty, department, programme, level, term, course }

extension on _AcademicImportType {
  String get label => switch (this) {
    _AcademicImportType.faculty => 'Faculties',
    _AcademicImportType.department => 'Departments',
    _AcademicImportType.programme => 'Programmes',
    _AcademicImportType.level => 'Programme levels',
    _AcademicImportType.term => 'Academic terms',
    _AcademicImportType.course => 'Courses',
  };
  String get help => switch (this) {
    _AcademicImportType.faculty => 'institutionName, name, description, sortOrder',
    _AcademicImportType.department => 'institutionName, facultyName, name, description, sortOrder',
    _AcademicImportType.programme => 'institutionName, departmentName, name, slug, qualification, programmeCode, durationYears',
    _AcademicImportType.level => 'institutionName, programmeName, label, levelCode, sortOrder',
    _AcademicImportType.term => 'institutionName, name, academicYear, termIndex, startsOn, endsOn',
    _AcademicImportType.course => 'institutionName, programmeName, levelLabel, termName, academicYear, courseCode, title, description, creditUnits',
  };
  String get description => switch (this) {
    _AcademicImportType.faculty => 'Creates faculties under existing institutions.',
    _AcademicImportType.department => 'Links departments to an existing faculty at the selected institution.',
    _AcademicImportType.programme => 'Links programmes to existing departments.',
    _AcademicImportType.level => 'Adds levels under existing programmes.',
    _AcademicImportType.term => 'Adds session/semester terms under an institution.',
    _AcademicImportType.course => 'Links course records to programme, level and academic term.',
  };
}

class _BulkNormalizedAcademicImportScreenState extends State<BulkNormalizedAcademicImportScreen> {
  _AcademicImportType? _selected;
  @override
  Widget build(BuildContext context) {
    if (_selected != null) {
      return CsvImportScreen<Map<String, dynamic>>(
        spec: _NormalizedAcademicImportSpec(_selected!),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Bulk Academic Data Import')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(child: Padding(
            padding: EdgeInsets.all(14),
            child: Text('Import academic data directly into the normalized Supabase catalogue. Parent records must exist first. Imported rows remain unpublished drafts until they are checked and published.'),
          )),
          const SizedBox(height: 12),
          ..._AcademicImportType.values.map((type) => Card(
            child: ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: Text(type.label),
              subtitle: Text(type.description),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => setState(() => _selected = type),
            ),
          )),
        ],
      ),
    );
  }
}

String _norm(String s) => s.trim().toLowerCase();
String _pair(String a, String b) => '${_norm(a)}|${_norm(b)}';
String _slug(String s) => s.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');

class _NormalizedAcademicImportSpec implements CsvImportSpec<Map<String, dynamic>>, PreparableImportSpec {
  _NormalizedAcademicImportSpec(this.type);
  final _AcademicImportType type;
  final _db = Supabase.instance.client;
  final Map<String, String> institutions = {};
  final Map<String, String> faculties = {};
  final Map<String, String> departments = {};
  final Map<String, String> programmes = {};
  final Map<String, String> programmeDepartments = {};
  final Map<String, String> levels = {};
  final Map<String, String> terms = {};

  @override
  Future<void> prepare() async {
    final results = await Future.wait([
      _db.from('academic_institutions').select('id,name'),
      _db.from('academic_faculties').select('id,institution_id,name'),
      _db.from('academic_departments').select('id,institution_id,faculty_id,name'),
      _db.from('academic_programmes').select('id,institution_id,department_id,name'),
      _db.from('academic_programme_levels').select('id,programme_id,label'),
      _db.from('academic_terms').select('id,institution_id,name,academic_year'),
    ]);
    institutions.clear(); faculties.clear(); departments.clear(); programmes.clear(); programmeDepartments.clear(); levels.clear(); terms.clear();
    for (final r in results[0] as List) { institutions[_norm(r['name'].toString())] = r['id'].toString(); }
    for (final r in results[1] as List) { faculties[_pair(r['institution_id'].toString(), r['name'].toString())] = r['id'].toString(); }
    for (final r in results[2] as List) {
      departments[_pair(r['institution_id'].toString(), r['name'].toString())] = r['id'].toString();
      if (r['faculty_id'] != null) departments[_pair('faculty:${r['faculty_id']}', r['name'].toString())] = r['id'].toString();
    }
    for (final r in results[3] as List) {
      programmes[_pair(r['institution_id'].toString(), r['name'].toString())] = r['id'].toString();
      programmes[_pair('department:${r['department_id']}', r['name'].toString())] = r['id'].toString();
      if (r['department_id'] != null) programmeDepartments[r['id'].toString()] = r['department_id'].toString();
    }
    for (final r in results[4] as List) { levels[_pair(r['programme_id'].toString(), r['label'].toString())] = r['id'].toString(); }
    for (final r in results[5] as List) { terms[_pair(r['institution_id'].toString(), '${r['name']} ${r['academic_year']}')] = r['id'].toString(); }
  }

  @override
  String get screenTitle => 'Bulk Import ${type.label}';
  @override
  String get formatHelpTitle => 'CSV or JSON format';
  @override
  List<String> get allowedExtensions => const ['csv', 'json'];
  @override
  List<String> get columnOrder => type.help.split(', ').toList();
  @override
  String get formatHelpBody => 'Use one row per record. Fields in order:\n\n${columnOrder.join(', ')}\n\n${type.description}\n\nInstitution and parent names must match existing records. The importer checks parent links before upload. New records are saved as unpublished drafts.';

  @override
  ImportRowResult<Map<String, dynamic>> parseRow(CsvRow row) {
    final f = row.fields.map((v) => v.trim()).toList();
    if (f.length < columnOrder.length) return ImportRowResult.invalid(row.rowNumber, 'Expected ${columnOrder.length} columns: ${columnOrder.join(', ')}.');
    String val(int i) => f[i];
    String? required(String v, String label) => v.isEmpty ? '$label is required.' : null;
    final schoolName = val(0);
    final schoolId = institutions[_norm(schoolName)];
    if (schoolId == null) return ImportRowResult.invalid(row.rowNumber, 'Institution "$schoolName" was not found.');
    final payload = <String, dynamic>{'institution_id': schoolId, 'published': false};
    String? error;
    switch (type) {
      case _AcademicImportType.faculty:
        error = required(val(1), 'Faculty name');
        if (error == null) payload.addAll({'name': val(1), 'slug': _slug(val(1)), 'description': val(2).isEmpty ? null : val(2), 'sort_order': int.tryParse(val(3)) ?? 0});
      case _AcademicImportType.department:
        final facultyId = faculties[_pair(schoolId, val(1))];
        if (facultyId == null) error = 'Faculty "${val(1)}" was not found under "$schoolName".';
        error ??= required(val(2), 'Department name');
        if (error == null) payload.addAll({'faculty_id': facultyId, 'name': val(2), 'slug': _slug(val(2)), 'description': val(3).isEmpty ? null : val(3), 'sort_order': int.tryParse(val(4)) ?? 0});
      case _AcademicImportType.programme:
        final departmentId = departments[_pair(schoolId, val(1))];
        if (departmentId == null) error = 'Department "${val(1)}" was not found under "$schoolName".';
        error ??= required(val(2), 'Programme name');
        if (error == null) payload.addAll({'department_id': departmentId, 'name': val(2), 'slug': val(3).isEmpty ? _slug(val(2)) : _slug(val(3)), 'qualification': val(4).isEmpty ? null : val(4), 'programme_code': val(5).isEmpty ? null : val(5), 'duration_years': double.tryParse(val(6)), 'sort_order': 0});
      case _AcademicImportType.level:
        final programmeId = programmes[_pair(schoolId, val(1))];
        if (programmeId == null) error = 'Programme "${val(1)}" was not found under "$schoolName".';
        error ??= required(val(2), 'Level label');
        if (error == null) payload.addAll({'programme_id': programmeId, 'label': val(2), 'level_code': val(3).isEmpty ? null : val(3), 'sort_order': int.tryParse(val(4)) ?? 0});
      case _AcademicImportType.term:
        error = required(val(1), 'Term name');
        error ??= required(val(2), 'Academic year');
        final termIndex = int.tryParse(val(3));
        if (error == null && (termIndex == null || termIndex < 1)) error = 'Term index must be a positive integer.';
        if (error == null) payload.addAll({'name': val(1), 'academic_year': val(2), 'term_index': termIndex, 'starts_on': val(4).isEmpty ? null : val(4), 'ends_on': val(5).isEmpty ? null : val(5)});
      case _AcademicImportType.course:
        final programmeId = programmes[_pair(schoolId, val(1))];
        if (programmeId == null) error = 'Programme "${val(1)}" was not found under "$schoolName".';
        final levelId = programmeId == null ? null : levels[_pair(programmeId, val(2))];
        if (error == null && levelId == null) error = 'Level "${val(2)}" was not found under programme "${val(1)}".';
        final termId = terms[_pair(schoolId, '${val(3)} ${val(4)}')];
        if (error == null && termId == null) error = 'Term "${val(3)}" for academic year "${val(4)}" was not found.';
        error ??= required(val(5), 'Course code');
        error ??= required(val(6), 'Course title');
        final units = val(8).isEmpty ? null : double.tryParse(val(8));
        if (error == null && val(8).isNotEmpty && units == null) error = 'Credit units must be numeric.';
        if (error == null) payload.addAll({'programme_id': programmeId, 'department_id': programmeDepartments[programmeId], 'programme_level_id': levelId, 'term_id': termId, 'course_code': val(5).toUpperCase(), 'title': val(6), 'description': val(7).isEmpty ? null : val(7), 'credit_units': units, 'status': 'draft'});
    }
    if (error != null) return ImportRowResult.invalid(row.rowNumber, error);
    return ImportRowResult.valid(row.rowNumber, payload);
  }

  @override
  Future<Result<void>> save(Map<String, dynamic> item) async {
    final table = switch (type) {
      _AcademicImportType.faculty => 'academic_faculties',
      _AcademicImportType.department => 'academic_departments',
      _AcademicImportType.programme => 'academic_programmes',
      _AcademicImportType.level => 'academic_programme_levels',
      _AcademicImportType.term => 'academic_terms',
      _AcademicImportType.course => 'academic_courses',
    };
    try {
      await _db.from(table).insert(item);
      return const Result.success(null);
    } catch (e) {
      return Result.failure(e.toString());
    }
  }

  @override
  String describeValid(Map<String, dynamic> item) {
    final label = item['name'] ?? item['label'] ?? item['title'] ?? item['course_code'];
    return '${type.label}: $label';
  }

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: AuditModules.academicStructure,
      targetCollection: 'academic_${type.name}',
      targetId: 'bulk-import',
      targetTitle: 'Bulk imported $uploadedCount ${type.label}',
    );
  }
}
