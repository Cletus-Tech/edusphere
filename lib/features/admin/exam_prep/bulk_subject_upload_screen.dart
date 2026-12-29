import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';

/// Bulk subject import for one exam-board category (JAMB, WAEC or NECO).
///
/// Uses the shared CSV/JSON import flow: file preview, row-level validation,
/// invalid-row reporting, confirmation, progress and an audit entry. The
/// category is supplied by SubjectManagerScreen, so rows cannot accidentally
/// be imported into a different board.
class BulkSubjectUploadScreen extends StatelessWidget {
  final String categoryId;
  final String categoryLabel;

  const BulkSubjectUploadScreen({
    super.key,
    required this.categoryId,
    required this.categoryLabel,
  });

  @override
  Widget build(BuildContext context) {
    return CsvImportScreen<CourseModel>(
      spec: _SubjectImportSpec(categoryId: categoryId, categoryLabel: categoryLabel),
    );
  }
}

class _SubjectImportSpec implements CsvImportSpec<CourseModel>, PreparableImportSpec {
  final String categoryId;
  final String categoryLabel;
  final SubjectRepository _repository = SubjectRepository();
  final Set<String> _existingNames = <String>{};
  final Set<String> _fileNames = <String>{};

  _SubjectImportSpec({required this.categoryId, required this.categoryLabel});

  String _normalise(String value) => value.trim().toLowerCase();

  @override
  Future<void> prepare() async {
    _existingNames.clear();
    _fileNames.clear();
    final result = await _repository.getWhere(query: (q) => q.where('categoryId', isEqualTo: categoryId));
    switch (result) {
      case Success(data: final subjects):
        _existingNames.addAll(subjects.map((s) => _normalise(s.title)));
      case Failure(message: final message):
        throw Exception(message);
    }
  }

  @override
  String get screenTitle => 'Bulk Upload $categoryLabel Subjects';

  @override
  List<String> get allowedExtensions => const ['csv', 'json'];

  @override
  List<String> get columnOrder => const ['title', 'code', 'description', 'isActive'];

  @override
  String get formatHelpTitle => 'Subject file format';

  @override
  String get formatHelpBody =>
      'Upload a CSV or JSON file containing one subject per row. The selected board '
      '($categoryLabel) is applied automatically to every row.\n\n'
      'Fields: title, code, description, isActive\n\n'
      '• title: required (e.g. Mathematics)\n'
      '• code: optional subject code\n'
      '• description: optional\n'
      '• isActive: true/false, defaults to true\n\n'
      'Existing subjects and repeated subject names in the same file are flagged '
      'so you can correct the file before importing.';

  @override
  ImportRowResult<CourseModel> parseRow(CsvRow row) {
    final fields = row.fields;
    if (fields.isEmpty || fields.every((field) => field.trim().isEmpty)) {
      return ImportRowResult.invalid(row.rowNumber, 'The row is empty.');
    }

    final title = fields[0].trim();
    if (title.isEmpty) return ImportRowResult.invalid(row.rowNumber, 'Subject title is required.');

    final key = _normalise(title);
    if (_existingNames.contains(key)) {
      return ImportRowResult.invalid(row.rowNumber, 'Subject "$title" already exists under $categoryLabel.');
    }
    if (!_fileNames.add(key)) {
      return ImportRowResult.invalid(row.rowNumber, 'Subject "$title" is repeated in this file.');
    }

    final code = fields.length > 1 ? fields[1].trim() : '';
    final rawDescription = fields.length > 2 ? fields[2].trim() : '';
    final rawActive = fields.length > 3 ? fields[3].trim().toLowerCase() : '';

    bool isActive;
    if (rawActive.isEmpty || rawActive == 'true') {
      isActive = true;
    } else if (rawActive == 'false') {
      isActive = false;
    } else {
      return ImportRowResult.invalid(row.rowNumber, 'isActive must be true or false.');
    }

    return ImportRowResult.valid(
      row.rowNumber,
      CourseModel(
        courseId: _repository.newId(),
        title: title,
        code: code,
        categoryId: categoryId,
        description: rawDescription.isEmpty ? null : rawDescription,
        isActive: isActive,
      ),
    );
  }

  @override
  Future<Result<void>> save(CourseModel item) => _repository.save(item);

  @override
  String describeValid(CourseModel item) => item.code.isEmpty ? item.title : '${item.title} (${item.code})';

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: AuditModules.examPrep,
      targetCollection: AppConstants.subjectsCollection,
      targetId: 'bulk-import-$categoryId',
      targetTitle: 'Bulk imported $uploadedCount $categoryLabel subject${uploadedCount == 1 ? '' : 's'}',
    );
  }
}
