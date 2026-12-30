import 'package:flutter/material.dart';
import '../../../core/enums/content_type.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../models/exam_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../repositories/learning_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import 'bulk_question_upload_screen.dart';

class JambMockExamBankScreen extends StatefulWidget {
  const JambMockExamBankScreen({super.key});
  @override
  State<JambMockExamBankScreen> createState() => _JambMockExamBankScreenState();
}
class _JambMockExamBankScreenState extends State<JambMockExamBankScreen> {
  final _subjects = SubjectRepository();
  final _exams = ExamRepository();
  final _title = TextEditingController();
  final _year = TextEditingController(text: DateTime.now().year.toString());
  final _duration = TextEditingController(text: '180');
  CourseModel? _subject;
  bool _busy = false;
  @override
  void dispose() { _title.dispose(); _year.dispose(); _duration.dispose(); super.dispose(); }

  Future<void> _createAndUpload() async {
    final year = int.tryParse(_year.text.trim());
    final duration = int.tryParse(_duration.text.trim());
    if (_subject == null || year == null || year < 2000 || year > 2100 || duration == null || duration < 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a subject and enter a valid year and duration.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final title = _title.text.trim().isEmpty ? 'JAMB Mock · ${_subject!.title} · $year' : _title.text.trim();
      final existing = await _exams.getWhere(query: (q) => q.where('type', isEqualTo: ExamType.jamb.id), limit: 500);
      if (existing case Failure(message: final message)) throw Exception(message);
      final matches = (existing as Success<List<ExamModel>>).data.where((e) =>
        e.metadata['mockExamBank'] == true && e.subjectId == _subject!.courseId && e.year == year && e.title == title).toList();
      final exam = matches.isNotEmpty ? matches.first : ExamModel(
        examId: _exams.newId(), title: title, type: ExamType.jamb,
        courseId: _subject!.courseId, subjectId: _subject!.courseId, year: year,
        durationMinutes: duration, audienceSegment: 'prevarsity', isActive: false,
        supportedModes: const [ExamMode.mock],
        metadata: const {'board': 'JAMB', 'mockExamBank': true, 'questionBank': false},
      );
      if (matches.isEmpty) {
        final saved = await _exams.save(exam);
        if (saved case Failure(message: final message)) throw Exception(message);
        AuditLogService.instance.log(
          action: AuditActionType.create,
          module: AuditModules.examPrep,
          targetCollection: 'exams',
          targetId: exam.examId,
          targetTitle: exam.title,
          summary: 'Created a dedicated JAMB mock exam paper',
        );
      }
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => BulkQuestionUploadScreen(
        exam: exam, titleOverride: 'Bulk Upload Mock Questions',
      )));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not prepare mock paper: $error')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('JAMB Mock Exam Bank')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Create a separate mock paper', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Mock questions are saved to a dedicated paper and appear only in Mock CBT / Mock Exams. They do not enter the past-question practice bank.'),
      const SizedBox(height: 20),
      StreamBuilder<List<CourseModel>>(
        stream: _subjects.watchByCategory('jamb'),
        builder: (context, snapshot) {
          final subjects = snapshot.data ?? const <CourseModel>[];
          return DropdownButtonFormField<String>(
            value: subjects.any((s) => s.courseId == _subject?.courseId) ? _subject!.courseId : null,
            decoration: const InputDecoration(labelText: 'JAMB subject', border: OutlineInputBorder()),
            items: subjects.map((s) => DropdownMenuItem(value: s.courseId, child: Text(s.title))).toList(),
            onChanged: snapshot.hasData ? (id) => setState(() => _subject = subjects.firstWhere((s) => s.courseId == id)) : null,
            hint: Text(snapshot.hasError ? 'Could not load subjects' : 'Select subject'),
          );
        },
      ),
      const SizedBox(height: 14),
      TextField(controller: _title, decoration: const InputDecoration(labelText: 'Mock paper title (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      TextField(controller: _year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Year / session label', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      TextField(controller: _duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (minutes)', border: OutlineInputBorder())),
      const SizedBox(height: 22),
      FilledButton.icon(onPressed: _busy ? null : _createAndUpload, icon: const Icon(Icons.upload_file_rounded),
        label: Text(_busy ? 'Preparing…' : 'Create paper and bulk upload questions')),
    ])),
  );
}
