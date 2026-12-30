import 'package:flutter/widgets.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/enums/content_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/exam_model.dart';
import '../../../repositories/learning_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../services/exam/jamb_question_topic_classifier.dart';
import '../../../shared/import/csv_import_screen.dart';
import '../../../shared/import/csv_import_spec.dart';
import '../../../shared/import/csv_utils.dart';
import '../../../shared/import/import_types.dart';
import 'question_manager_screen.dart' show supportedQuestionTypes;

/// [Iterable.firstWhere] with no matching element instead of throwing —
/// `package:collection`'s `firstOrNull` isn't a dependency here, so this
/// stays a plain local helper rather than adding one just for this.
T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

/// Bulk CSV question import for one exam — the multi-question companion
/// to [QuestionManagerScreen]'s single-question form. Reuses the exact
/// same [QuestionModel] construction and `correctAnswers` conventions
/// that form already established (option text for choice types,
/// "true"/"false" for true-false, literal accepted strings for
/// fill-in-the-blank/short-answer) so a bulk-imported question and a
/// manually-added one score identically in `exam_scoring.dart`.
///
/// Column format, one row per question (header row required, skipped):
/// type, text, options, correct, explanation, difficulty, topic, aspect, points
///
/// - type: singleChoice | multipleChoice | trueFalse | fillInTheBlank | shortAnswer
/// - options: pipe-separated, e.g. "Paris|London|Berlin" — blank for
///   fillInTheBlank/shortAnswer
/// - correct: pipe-separated. For choice types, must exactly match
///   option text from the options column (case-sensitive). For
///   trueFalse: "true" or "false". For fillInTheBlank/shortAnswer:
///   pipe-separated accepted literal answers.
/// - explanation, difficulty (easy/medium/hard), topic, points: optional
///
/// Stage 6.2.1 — this screen's own file-picking/parsing/preview/
/// upload-progress code was extracted into `CsvImportScreen` +
/// `CsvImportSpec` (see `lib/shared/import/`) as the reusable
/// foundation for future bulk-import modules (Institutions, Faculties,
/// Departments, Levels, Semesters, Courses, Learning Materials — see
/// Stage 6.1's audit). This class is now a thin wrapper supplying the
/// question-specific parsing/save/audit rules below, unchanged from
/// before this refactor — behavior for bulk question import is
/// identical, just no longer duplicated when the next module is built.
class BulkQuestionUploadScreen extends StatelessWidget {
  final ExamModel exam;
  final String? initialTopic;
  final String? initialAspect;
  final String? titleOverride;
  const BulkQuestionUploadScreen({super.key, required this.exam, this.initialTopic, this.initialAspect, this.titleOverride});

  @override
  Widget build(BuildContext context) {
    return CsvImportScreen<QuestionModel>(spec: _QuestionImportSpec(exam, initialTopic: initialTopic, initialAspect: initialAspect, titleOverride: titleOverride));
  }
}

class _QuestionImportSpec implements CsvImportSpec<QuestionModel>, PreparableImportSpec, FinalizableImportSpec {
  final ExamModel exam;
  final String? initialTopic;
  final String? initialAspect;
  final String? titleOverride;
  final QuestionRepository repository = QuestionRepository();
  final Set<String> _existingQuestionTexts = {};
  final Set<String> _fileQuestionTexts = {};
  static const _jambClassifier = JambQuestionTopicClassifier();
  _QuestionImportSpec(this.exam, {this.initialTopic, this.initialAspect, this.titleOverride});

  String _normaliseQuestion(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  @override
  Future<void> prepare() async {
    _existingQuestionTexts.clear();
    _fileQuestionTexts.clear();
    final result = await repository.getWhere(
      query: (q) => q.where('examId', isEqualTo: exam.examId),
    );
    if (result case Success(data: final questions)) {
      _existingQuestionTexts.addAll(questions.map((q) => _normaliseQuestion(q.text)));
    } else if (result case Failure(message: final message)) {
      throw Exception(message);
    }
  }

  @override
  String get screenTitle => titleOverride ?? (exam.type == ExamType.jamb ? 'Bulk Upload JAMB Questions' : 'Bulk Upload Questions');

  @override
  List<String> get allowedExtensions => const ['csv', 'json'];

  @override
  List<String> get columnOrder =>
      const ['type', 'text', 'options', 'correct', 'explanation', 'difficulty', 'topic', 'aspect', 'points'];

  @override
  String get formatHelpTitle => 'CSV format';

  @override
  String get formatHelpBody =>
      'One header row (skipped), then one question per row:\n\n'
      'type, text, options, correct, explanation, difficulty, topic, aspect, points\n\n'
      '• type: singleChoice, multipleChoice, trueFalse, fillInTheBlank, or shortAnswer\n'
      '• options: pipe-separated, e.g. Paris|London|Berlin (blank for fillInTheBlank/shortAnswer)\n'
      '• correct: pipe-separated — must match option text exactly for choice questions, '
      '"true"/"false" for trueFalse, or accepted answers for fillInTheBlank/shortAnswer\n'
      '• explanation, difficulty, topic, aspect, points are optional\\n'
      '${exam.type == ExamType.jamb ? 'Selected JAMB subject: ${exam.title}; selected year: ${exam.year}. Leave topic blank to use the topic chosen in the previous step.' : ''}';

  @override
  ImportRowResult<QuestionModel> parseRow(CsvRow row) {
    final fields = row.fields;
    final rowNumber = row.rowNumber;

    if (fields.length < 4) {
      return ImportRowResult.invalid(
        rowNumber,
        'Expected at least type, text, options, correct — found ${fields.length} column(s).',
      );
    }

    final typeStr = fields[0].trim();
    final type = _firstWhereOrNull(QuestionType.values, (t) => t.name.toLowerCase() == typeStr.toLowerCase());
    if (type == null || !supportedQuestionTypes.contains(type)) {
      return ImportRowResult.invalid(
        rowNumber,
        '"$typeStr" isn\'t a supported type. Use one of: ${supportedQuestionTypes.map((t) => t.name).join(', ')}.',
      );
    }

    final text = fields[1].trim();
    if (text.isEmpty) {
      return ImportRowResult.invalid(rowNumber, 'Question text is empty.');
    }
    final textKey = _normaliseQuestion(text);
    if (_existingQuestionTexts.contains(textKey)) {
      return ImportRowResult.invalid(rowNumber, 'This question already exists in ${exam.title}.');
    }
    if (_fileQuestionTexts.contains(textKey)) {
      return ImportRowResult.invalid(rowNumber, 'This question is repeated in the selected file.');
    }

    final options = fields[2].split('|').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final correctRaw = fields[3].split('|').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final isChoiceType = type == QuestionType.singleChoice || type == QuestionType.multipleChoice;

    if (isChoiceType) {
      if (options.length < 2) {
        return ImportRowResult.invalid(rowNumber, 'Choice questions need at least 2 options.');
      }
      final unmatched = correctRaw.where((c) => !options.contains(c)).toList();
      if (correctRaw.isEmpty || unmatched.isNotEmpty) {
        return ImportRowResult.invalid(
          rowNumber,
          unmatched.isNotEmpty
              ? 'Correct answer "${unmatched.first}" doesn\'t match any option text exactly.'
              : 'At least one correct answer is required.',
        );
      }
    } else if (type == QuestionType.trueFalse) {
      final v = correctRaw.isNotEmpty ? correctRaw.first.toLowerCase() : '';
      if (v != 'true' && v != 'false') {
        return ImportRowResult.invalid(
          rowNumber,
          'trueFalse correct answer must be "true" or "false", got "${correctRaw.isEmpty ? '' : correctRaw.first}".',
        );
      }
    } else if (correctRaw.isEmpty) {
      return ImportRowResult.invalid(rowNumber, 'At least one accepted answer is required.');
    }

    final explanation = fields.length > 4 ? fields[4].trim() : '';
    final rawDifficulty = fields.length > 5 ? fields[5].trim() : '';
    final parsedDifficulty = rawDifficulty.isEmpty
        ? QuestionDifficulty.medium
        : _firstWhereOrNull(QuestionDifficulty.values, (d) => d.name.toLowerCase() == rawDifficulty.toLowerCase());
    if (parsedDifficulty == null) {
      return ImportRowResult.invalid(rowNumber, 'Difficulty must be easy, medium, or hard.');
    }
    final difficulty = parsedDifficulty;
    var topic = fields.length > 6 ? fields[6].trim() : '';
    if (topic.isEmpty && initialTopic != null) topic = initialTopic!.trim();
    var aspect = fields.length > 7 ? fields[7].trim() : '';
    if (aspect.isEmpty && initialAspect != null) aspect = initialAspect!.trim();
    var classificationStatus = topic.isEmpty ? 'needsReview' : 'manual';
    if (topic.isEmpty && exam.type == ExamType.jamb) {
      final suggestion = _jambClassifier.suggest(subject: exam.title, questionText: text);
      if (suggestion != null) {
        topic = suggestion.topic;
        aspect = suggestion.aspect ?? aspect;
        classificationStatus = 'auto';
      }
    }
    final rawPoints = fields.length > 8 ? fields[8].trim() : '';
    final points = rawPoints.isEmpty ? 1 : int.tryParse(rawPoints);
    if (points == null || points < 1) {
      return ImportRowResult.invalid(rowNumber, 'Points must be a whole number greater than zero.');
    }

    // Stage CBT-REFACTOR Phase 1 — this used to store `correctRaw`
    // (raw option TEXT, e.g. "Abuja") directly into `correctAnswers`.
    // The runner and scoring engine compare against a stringified
    // option INDEX ("1"), not text — see `exam_scoring.dart`'s
    // `_isAnswerCorrect` and `exam_runner_screen.dart`'s
    // `_buildAnswerInput`, both unchanged by this fix since they were
    // always right. Every bulk-imported choice/trueFalse question
    // before this fix scored as permanently wrong regardless of what a
    // student picked. `correctRaw` is still used for validation above
    // (matching against option *text* is what a person authoring a
    // CSV/JSON file actually writes) — only the stored value changed.
    final correctOptionIndex = isChoiceType ? options.indexOf(correctRaw.first) : 0;
    final List<String> correctAnswers;
    if (isChoiceType) {
      // Safe: validation above already rejected any row where a
      // correctRaw entry doesn't exactly match an option, so
      // `indexOf` can't return -1 here.
      correctAnswers = correctRaw.map((c) => options.indexOf(c).toString()).toList();
    } else if (type == QuestionType.trueFalse) {
      // "0" = True, "1" = False — matches the runner's
      // `['True', 'False']` display order (see `_buildAnswerInput`),
      // not an arbitrary choice made here.
      correctAnswers = [correctRaw.first.toLowerCase() == 'true' ? '0' : '1'];
    } else {
      correctAnswers = correctRaw;
    }

    _fileQuestionTexts.add(textKey);
    return ImportRowResult.valid(
      rowNumber,
      QuestionModel(
        questionId: repository.newId(),
        examId: exam.examId,
        courseId: exam.courseId,
        text: text,
        options: isChoiceType ? options : const [],
        correctOptionIndex: correctOptionIndex < 0 ? 0 : correctOptionIndex,
        explanation: explanation.isEmpty ? null : explanation,
        difficulty: difficulty,
        topic: topic.isEmpty ? null : topic,
        aspect: aspect.isEmpty ? null : aspect,
        year: exam.type == ExamType.jamb ? exam.year : null,
        classificationStatus: classificationStatus,
        type: type,
        correctAnswers: correctAnswers,
        points: points,
      ),
    );
  }

  @override
  Future<Result<void>> save(QuestionModel item) => repository.save(item);

  @override
  String describeValid(QuestionModel item) =>
      '${item.text} · ${item.topic ?? 'Needs topic review'} · ${item.year ?? 'No year'}';

  @override
  void logImport(int uploadedCount) {
    AuditLogService.instance.log(
      action: AuditActionType.create,
      module: AuditModules.academicStructure,
      targetCollection: 'questions',
      targetId: exam.examId,
      targetTitle: '${exam.title} — bulk import ($uploadedCount question${uploadedCount == 1 ? '' : 's'})',
    );
  }

  @override
  Future<void> finalizeImport(int uploadedCount) async {
    if (uploadedCount <= 0) return;
    final result = await repository.getWhere(
      query: (q) => q.where('examId', isEqualTo: exam.examId),
    );
    if (result case Failure(message: final message)) {
      throw Exception(message);
    }
    final questions = (result as Success<List<QuestionModel>>).data;
    final updated = ExamModel.fromMap({
      ...exam.toMap(),
      'totalQuestions': questions.length,
      'updatedAt': DateTime.now(),
    }, exam.examId);
    final saved = await ExamRepository().save(updated);
    if (saved case Failure(message: final message)) throw Exception(message);
  }
}
