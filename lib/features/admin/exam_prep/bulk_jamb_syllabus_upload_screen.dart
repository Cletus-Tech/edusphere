import 'package:flutter/material.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/enums/learning_material_type.dart';
import '../../../core/enums/material_publication_status.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../models/learning_material_model.dart';
import '../../../models/question_taxonomy_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../repositories/learning_material_repository.dart';
import '../../../repositories/question_taxonomy_repository.dart';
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
        spec: _JambSyllabusImportSpec(
          categoryId: categoryId,
          categoryLabel: categoryLabel,
        ),
      );
}

class _SyllabusTaxonomyEntry {
  final String courseId;
  final String topic;
  final String? aspect;
  const _SyllabusTaxonomyEntry(this.courseId, this.topic, this.aspect);
}

class _JambSyllabusImportSpec
    implements CsvImportSpec<LearningMaterialModel>, PreparableImportSpec, FinalizableImportSpec {
  final String categoryId;
  final String categoryLabel;
  _JambSyllabusImportSpec({required this.categoryId, required this.categoryLabel});

  final _subjects = SubjectRepository();
  final _materials = LearningMaterialRepository();
  final _taxonomy = QuestionTaxonomyRepository();
  final Map<String, CourseModel> _subjectLookup = {};
  final Map<String, _SyllabusTaxonomyEntry> _taxonomyEntries = {};
  final Map<String, String> _materialTaxonomyKeys = {};
  final Set<String> _existingTaxonomyKeys = {};
  final Set<String> _uploadedTaxonomyKeys = {};

  String _taxonomyKey(String courseId, String topic, String? aspect) =>
      '${courseId.trim()}|${topic.trim().toLowerCase()}|${aspect?.trim().toLowerCase() ?? ''}';

  @override
  Future<void> prepare() async {
    _subjectLookup.clear();
    _taxonomyEntries.clear();
    _materialTaxonomyKeys.clear();
    _existingTaxonomyKeys.clear();
    _uploadedTaxonomyKeys.clear();

    final subjects = await _subjects.getWhere(
      query: (q) => q.where('categoryId', isEqualTo: categoryId),
      limit: 200,
    );
    if (subjects case Failure(message: final message)) throw Exception(message);
    for (final subject in (subjects as Success<List<CourseModel>>).data) {
      _subjectLookup[subject.title.trim().toLowerCase()] = subject;
      if (subject.code.trim().isNotEmpty) {
        _subjectLookup[subject.code.trim().toLowerCase()] = subject;
      }
    }

    final existing = await _taxonomy.getWhere(
      query: (q) => q.where('categoryId', isEqualTo: categoryId),
      limit: 2000,
    );
    if (existing case Failure(message: final message)) throw Exception(message);
    for (final item in (existing as Success<List<QuestionTaxonomyModel>>).data) {
      _existingTaxonomyKeys.add(_taxonomyKey(item.courseId, item.topic, item.aspect));
    }
  }

  @override
  String get screenTitle => 'Bulk Upload $categoryLabel Syllabus';

  @override
  String get formatHelpTitle => 'CSV or JSON syllabus format';

  @override
  String get formatHelpBody =>
      'One row per syllabus topic. Required columns: subject, title, topic, content. '
      'Optional: description, year, aspect (subtopic). The subject value must match an existing '
      '$categoryLabel subject title or code. Imported entries are published into that subject\'s '
      'student-facing Syllabus section, and topics/aspects are added to the shared CBT taxonomy.';

  @override
  List<String> get allowedExtensions => const ['csv', 'json'];

  @override
  List<String> get columnOrder =>
      const ['subject', 'title', 'topic', 'content', 'description', 'year', 'aspect'];

  @override
  ImportRowResult<LearningMaterialModel> parseRow(CsvRow row) {
    final f = row.fields;
    if (f.length < 4) {
      return ImportRowResult.invalid(
        row.rowNumber,
        'Expected subject, title, topic and content.',
      );
    }

    final subject = _subjectLookup[f[0].trim().toLowerCase()];
    if (subject == null) {
      return ImportRowResult.invalid(
        row.rowNumber,
        '$categoryLabel subject "${f[0]}" was not found. Add the subject first.',
      );
    }

    final title = f[1].trim();
    final topic = f[2].trim();
    final content = f[3].trim();
    if (title.isEmpty || topic.isEmpty || content.isEmpty) {
      return ImportRowResult.invalid(
        row.rowNumber,
        'Title, topic and content are required.',
      );
    }

    final description = f.length > 4 ? f[4].trim() : '';
    final year = f.length > 5 ? f[5].trim() : '';
    final aspect = f.length > 6 && f[6].trim().isNotEmpty ? f[6].trim() : null;
    final now = DateTime.now();
    final material = LearningMaterialModel(
      materialId: _materials.newId(),
      title: title,
      description: description.isEmpty ? topic : description,
      type: LearningMaterialType.richText,
      authorId: AuthService().currentUser?.uid ?? '',
      createdAt: now,
      updatedAt: now,
      courseId: subject.courseId,
      topic: topic,
      tags: [
        'syllabus',
        '$categoryId-syllabus',
        if (year.isNotEmpty) 'year-$year',
        if (aspect != null) 'aspect:$aspect',
      ],
      richTextContent: content,
      status: MaterialPublicationStatus.published,
      audienceSegment: 'prevarsity',
      examTrack: categoryLabel,
      downloadsEnabled: false,
    );

    final key = _taxonomyKey(subject.courseId, topic, aspect);
    _taxonomyEntries[key] = _SyllabusTaxonomyEntry(subject.courseId, topic, aspect);
    _materialTaxonomyKeys[material.materialId] = key;
    return ImportRowResult.valid(row.rowNumber, material);
  }

  @override
  Future<Result<void>> save(LearningMaterialModel item) async {
    final result = await _materials.createMaterial(item);
    if (result is Success<void>) {
      final key = _materialTaxonomyKeys[item.materialId];
      if (key != null) _uploadedTaxonomyKeys.add(key);
    }
    return result;
  }

  @override
  Future<void> finalizeImport(int uploadedCount) async {
    if (uploadedCount <= 0) return;
    for (final key in _uploadedTaxonomyKeys) {
      if (_existingTaxonomyKeys.contains(key)) continue;
      final entry = _taxonomyEntries[key];
      if (entry == null) continue;
      final result = await _taxonomy.save(QuestionTaxonomyModel(
        taxonomyId: _taxonomy.newId(),
        courseId: entry.courseId,
        categoryId: categoryId,
        topic: entry.topic,
        aspect: entry.aspect,
      ));
      if (result case Failure(message: final message)) {
        throw Exception('Could not add "${entry.topic}" to the CBT taxonomy: $message');
      }
      _existingTaxonomyKeys.add(key);
    }
  }

  @override
  String describeValid(LearningMaterialModel item) => '${item.title} · ${item.topic}';

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: AuditModules.learningMaterials,
      targetCollection: 'learning_materials',
      targetTitle: '$categoryLabel syllabus bulk import ($uploadedCount topics)',
    );
  }
}
