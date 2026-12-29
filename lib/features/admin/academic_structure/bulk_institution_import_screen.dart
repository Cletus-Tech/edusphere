import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/utils/result.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';

/// Imports institution catalogue rows into the normalized Supabase
/// academic_institutions table used by Lenora's university search.
/// Older six-column files remain supported; ownershipType and
/// officialWebsite are optional seventh/eighth columns.
class BulkInstitutionImportScreen extends StatelessWidget {
  const BulkInstitutionImportScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      CsvImportScreen<Map<String, dynamic>>(spec: _InstitutionImportSpec());
}

class _InstitutionImportSpec implements CsvImportSpec<Map<String, dynamic>> {
  final SupabaseClient _client = Supabase.instance.client;

  @override
  String get screenTitle => 'Bulk Import Institutions';

  @override
  List<String> get allowedExtensions => const ['csv', 'json'];

  @override
  List<String> get columnOrder => const [
        'name',
        'shortName',
        'type',
        'state',
        'country',
        'isActive',
        'ownershipType',
        'officialWebsite',
      ];

  @override
  String get formatHelpTitle => 'CSV or JSON format';

  @override
  String get formatHelpBody =>
      'CSV: include a header row. JSON: an array of objects. Fields in order:\n\n'
      '${columnOrder.join(', ')}\n\n'
      'Required: name, shortName, type. Type: university, polytechnic, collegeOfEducation, secondarySchool, trainingCenter. '
      'ownershipType: federal, state, private, other (defaults to other). '
      'state and officialWebsite are optional. country defaults to Nigeria. '
      'isActive is retained for compatibility; new catalogue records are imported as unpublished drafts and must be verified before students can see them.';

  String _slug(String value) => value
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  @override
  ImportRowResult<Map<String, dynamic>> parseRow(CsvRow row) {
    final f = row.fields;
    if (f.length < 3) {
      return ImportRowResult.invalid(row.rowNumber, 'Expected at least name, shortName and type.');
    }
    final name = f[0].trim();
    final shortName = f[1].trim();
    final rawType = f[2].trim().toLowerCase();
    if (name.isEmpty) return ImportRowResult.invalid(row.rowNumber, 'Institution name is empty.');
    if (shortName.isEmpty) return ImportRowResult.invalid(row.rowNumber, 'Short name/code is empty.');

    final type = switch (rawType) {
      'university' => 'university',
      'polytechnic' => 'polytechnic',
      'collegeofeducation' || 'college' => 'college',
      'secondaryschool' || 'trainingcenter' || 'other' => 'other',
      _ => '',
    };
    if (type.isEmpty) {
      return ImportRowResult.invalid(row.rowNumber, 'Unsupported institution type: "${f[2]}".');
    }

    final state = f.length > 3 ? f[3].trim() : '';
    final country = f.length > 4 && f[4].trim().isNotEmpty ? f[4].trim() : 'Nigeria';
    final active = f.length > 5 ? f[5].trim().toLowerCase() : '';
    if (active.isNotEmpty && active != 'true' && active != 'false') {
      return ImportRowResult.invalid(row.rowNumber, 'isActive must be true or false.');
    }
    final ownershipRaw = f.length > 6 ? f[6].trim().toLowerCase() : '';
    final ownership = ownershipRaw.isEmpty ? 'other' : ownershipRaw;
    if (!const ['federal', 'state', 'private', 'other'].contains(ownership)) {
      return ImportRowResult.invalid(row.rowNumber, 'ownershipType must be federal, state, private or other.');
    }
    final website = f.length > 7 ? f[7].trim() : '';
    if (website.isNotEmpty && Uri.tryParse(website)?.hasAbsolutePath != true) {
      return ImportRowResult.invalid(row.rowNumber, 'officialWebsite must be a valid URL.');
    }

    return ImportRowResult.valid(row.rowNumber, {
      'name': name,
      'shortName': shortName,
      'slug': _slug(name),
      'institution_type': type,
      'state_region': state.isEmpty ? null : state,
      'country_code': country.toLowerCase() == 'nigeria' ? 'NG' : country,
      'ownership_type': ownership,
      'official_website': website.isEmpty ? null : website,
    });
  }

  @override
  Future<Result<void>> save(Map<String, dynamic> item) async {
    try {
      await _client.from('academic_institutions').upsert({
        'slug': item['slug'],
        'name': item['name'],
        'institution_type': item['institution_type'],
        'country_code': item['country_code'],
        'state_region': item['state_region'],
        'official_website': item['official_website'],
        'ownership_type': item['ownership_type'],
        'verification_status': 'draft',
        'published': false,
      }, onConflict: 'slug');
      return const Result.success(null);
    } catch (error) {
      return Result.failure(error.toString().replaceFirst('Exception: ', '').trim());
    }
  }

  @override
  String describeValid(Map<String, dynamic> item) =>
      '${item['name']} (${item['shortName']}) · ${item['ownership_type']}';

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: 'academic_structure',
      targetCollection: 'academic_institutions',
      targetId: 'bulk-import',
      targetTitle: 'Bulk import ($uploadedCount institutions)',
      summary: 'Imported $uploadedCount institution catalogue records into Supabase as unpublished drafts.',
    );
  }
}
