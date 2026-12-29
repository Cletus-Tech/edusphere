import 'package:flutter/widgets.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../models/question_taxonomy_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../repositories/question_taxonomy_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';

/// Bulk-loads the controlled topic/aspect catalogue for every subject in
/// one exam board. CSV columns: subject,topic,aspect. Subject names are
/// resolved against the selected board, never guessed or auto-created.
class BulkQuestionTaxonomyUploadScreen extends StatelessWidget {
  final String categoryId;
  final String categoryLabel;

  const BulkQuestionTaxonomyUploadScreen({
    super.key,
    required this.categoryId,
    required this.categoryLabel,
  });

  @override
  Widget build(BuildContext context) => CsvImportScreen<QuestionTaxonomyModel>(
        spec: _TaxonomyImportSpec(categoryId: categoryId, categoryLabel: categoryLabel),
      );
}

class _TaxonomyImportSpec implements CsvImportSpec<QuestionTaxonomyModel>, PreparableImportSpec {
  final String categoryId;
  final String categoryLabel;
  final QuestionTaxonomyRepository repository = QuestionTaxonomyRepository();
  final Map<String, CourseModel> _subjectsByName = {};
  final Set<String> _existingKeys = {};
  final Set<String> _fileKeys = {};

  _TaxonomyImportSpec({required this.categoryId, required this.categoryLabel});

  String _key(String courseId, String topic, String? aspect) =>
      '${courseId.toLowerCase()}|${topic.trim().toLowerCase()}|${(aspect ?? '').trim().toLowerCase()}';

  @override
  Future<void> prepare() async {
    _subjectsByName.clear();
    _existingKeys.clear();
    _fileKeys.clear();
    final subjectsResult = await SubjectRepository().getWhere(
      query: (q) => q.where('categoryId', isEqualTo: categoryId).where('isActive', isEqualTo: true),
    );
    if (subjectsResult case Success(data: final subjects)) {
      for (final subject in subjects) {
        _subjectsByName[subject.title.trim().toLowerCase()] = subject;
        if (subject.code.trim().isNotEmpty) {
          _subjectsByName[subject.code.trim().toLowerCase()] = subject;
        }
      }
    } else {
      throw Exception('Could not load $categoryLabel subjects. Please try again.');
    }

    final existingResult = await repository.getWhere(
      query: (q) => q.where('categoryId', isEqualTo: categoryId),
    );
    if (existingResult case Success(data: final records)) {
      for (final record in records) {
        _existingKeys.add(_key(record.courseId, record.topic, record.aspect));
      }
    } else {
      throw Exception('Could not check existing topics. Please try again.');
    }
  }

  @override
  String get screenTitle => 'Bulk Upload Topics & Aspects';

  @override
  List<String> get allowedExtensions => const ['csv', 'json'];

  @override
  List<String> get columnOrder => const ['subject', 'topic', 'aspect'];

  @override
  String get formatHelpTitle => 'Topic and aspect CSV';

  @override
  String get formatHelpBody =>
      'Upload topic structures for all subjects in $categoryLabel.\n\n'
      'subject,topic,aspect\n'
      'Mathematics,Number and Numeration,Number bases\n'
      'Mathematics,Number and Numeration,Indices\n'
      'Physics,Mechanics,Motion\n'
      'Physics,Mechanics,Scalars and vectors\n\n'
      'Use the exact subject name or subject code already registered in this board. '
      'Leave aspect blank when a topic has no subtopics. Existing and repeated rows are flagged.';

  @override
  ImportRowResult<QuestionTaxonomyModel> parseRow(CsvRow row) {
    final fields = row.fields;
    if (fields.length < 2) {
      return ImportRowResult.invalid(row.rowNumber, 'Expected subject and topic columns.');
    }
    final subjectName = fields[0].trim();
    final topic = fields[1].trim();
    final aspect = fields.length > 2 ? fields[2].trim() : '';
    if (subjectName.isEmpty || topic.isEmpty) {
      return ImportRowResult.invalid(row.rowNumber, 'Subject and topic are required.');
    }
    final subject = _subjectsByName[subjectName.toLowerCase()];
    if (subject == null) {
      return ImportRowResult.invalid(
        row.rowNumber,
        'Subject "$subjectName" was not found in $categoryLabel. Add the subject first or check its spelling.',
      );
    }
    final key = _key(subject.courseId, topic, aspect.isEmpty ? null : aspect);
    if (_existingKeys.contains(key)) {
      return ImportRowResult.invalid(row.rowNumber, 'This topic/aspect already exists for ${subject.title}.');
    }
    if (!_fileKeys.add(key)) {
      return ImportRowResult.invalid(row.rowNumber, 'This row repeats an earlier topic/aspect in this file.');
    }
    return ImportRowResult.valid(
      row.rowNumber,
      QuestionTaxonomyModel(
        taxonomyId: repository.newId(),
        courseId: subject.courseId,
        categoryId: categoryId,
        topic: topic,
        aspect: aspect.isEmpty ? null : aspect,
      ),
    );
  }

  @override
  Future<Result<void>> save(QuestionTaxonomyModel item) => repository.save(item);

  @override
  String describeValid(QuestionTaxonomyModel item) =>
      '${_subjectsByName.values.firstWhere((s) => s.courseId == item.courseId).title} · ${item.topic}'
      '${item.aspect == null ? '' : ' · ${item.aspect}'}';

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: AuditModules.examPrep,
      targetCollection: 'question_taxonomy',
      targetId: categoryId,
      targetTitle: '$categoryLabel topic/aspect import ($uploadedCount rows)',
    );
  }
}
