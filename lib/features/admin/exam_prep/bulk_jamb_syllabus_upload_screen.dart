import 'package:flutter/material.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/enums/learning_material_type.dart';
import '../../../core/enums/material_publication_status.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../models/learning_material_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../repositories/learning_material_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../services/firebase/auth_service.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';

class BulkJambSyllabusUploadScreen extends StatelessWidget {
  final String categoryId;
  final String categoryLabel;
  const BulkJambSyllabusUploadScreen({
    super.key,
    this.categoryId = 'jamb',
    this.categoryLabel = 'JAMB',
  });
  @override
  Widget build(BuildContext context) => CsvImportScreen<LearningMaterialModel>(
    spec: _JambSyllabusImportSpec(categoryId: categoryId, categoryLabel: categoryLabel),
  );
}

class _JambSyllabusImportSpec implements CsvImportSpec<LearningMaterialModel>, PreparableImportSpec {
  final String categoryId;
  final String categoryLabel;
  _JambSyllabusImportSpec({required this.categoryId, required this.categoryLabel});

  final _subjects = SubjectRepository();
  final _materials = LearningMaterialRepository();
  final Map<String, CourseModel> _subjectLookup = {};
  @override
  Future<void> prepare() async {
    _subjectLookup.clear();
    final result = await _subjects.getWhere(query: (q) => q.where('categoryId', isEqualTo: categoryId), limit: 200);
    if (result case Failure(message: final message)) throw Exception(message);
    for (final subject in (result as Success<List<CourseModel>>).data) {
      _subjectLookup[subject.title.trim().toLowerCase()] = subject;
      if (subject.code.trim().isNotEmpty) _subjectLookup[subject.code.trim().toLowerCase()] = subject;
    }
  }
  @override String get screenTitle => 'Bulk Upload $categoryLabel Syllabus';
  @override String get formatHelpTitle => 'CSV or JSON syllabus format';
  @override String get formatHelpBody => 'One row per syllabus topic. Required columns: subject, title, topic, content. Optional: description, year. The subject value must match an existing $categoryLabel subject title or code. Imported entries are published into that subject\'s student-facing Syllabus section.';
  @override List<String> get allowedExtensions => const ['csv', 'json'];
  @override List<String> get columnOrder => const ['subject', 'title', 'topic', 'content', 'description', 'year'];
  @override
  ImportRowResult<LearningMaterialModel> parseRow(CsvRow row) {
    final f = row.fields;
    if (f.length < 4) return ImportRowResult.invalid(row.rowNumber, 'Expected subject, title, topic and content.');
    final subject = _subjectLookup[f[0].trim().toLowerCase()];
    if (subject == null) return ImportRowResult.invalid(row.rowNumber, '${categoryLabel} subject "${f[0]}" was not found. Add the subject first.');
    final title = f[1].trim(), topic = f[2].trim(), content = f[3].trim();
    if (title.isEmpty || topic.isEmpty || content.isEmpty) return ImportRowResult.invalid(row.rowNumber, 'Title, topic and content are required.');
    final description = f.length > 4 ? f[4].trim() : '';
    final year = f.length > 5 ? f[5].trim() : '';
    final now = DateTime.now();
    return ImportRowResult.valid(row.rowNumber, LearningMaterialModel(
      materialId: _materials.newId(), title: title, description: description.isEmpty ? topic : description,
      type: LearningMaterialType.richText, authorId: AuthService().currentUser?.uid ?? '',
      createdAt: now, updatedAt: now, courseId: subject.courseId, topic: topic,
      tags: ['syllabus', '${categoryId}-syllabus', if (year.isNotEmpty) 'year-$year'],
      richTextContent: content, status: MaterialPublicationStatus.published,
      audienceSegment: 'prevarsity', examTrack: categoryLabel, downloadsEnabled: false,
    ));
  }
  @override Future<Result<void>> save(LearningMaterialModel item) => _materials.createMaterial(item);
  @override String describeValid(LearningMaterialModel item) => '${item.title} · ${item.topic}';
  @override void logImport(int uploadedCount) {
    AuditLogService.instance.log(action: AuditActionType.create, module: AuditModules.learningMaterials,
      targetCollection: 'learning_materials', targetTitle: '$categoryLabel syllabus bulk import ($uploadedCount topics)');
  }
}
