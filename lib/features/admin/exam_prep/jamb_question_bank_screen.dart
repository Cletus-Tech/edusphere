import 'package:flutter/material.dart';
import '../../../core/enums/content_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/course_model.dart';
import '../../../models/exam_model.dart';
import '../../../models/question_taxonomy_model.dart';
import '../../../repositories/course_repository.dart';
import '../../../repositories/learning_repository.dart';
import '../../../repositories/question_taxonomy_repository.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../theme/app_colors.dart';
import 'bulk_question_upload_screen.dart';
import 'jamb_mock_exam_bank_screen.dart';
import 'bulk_jamb_syllabus_upload_screen.dart';
import 'bulk_question_taxonomy_upload_screen.dart';
import 'question_manager_screen.dart';

/// JAMB-only upload entry point. The admin chooses a catalogue subject,
/// year and optional topic before creating/reusing its question set.
class JambQuestionBankScreen extends StatefulWidget {
  const JambQuestionBankScreen({super.key});

  @override
  State<JambQuestionBankScreen> createState() => _JambQuestionBankScreenState();
}

class _JambQuestionBankScreenState extends State<JambQuestionBankScreen> {
  final _subjects = SubjectRepository();
  final _taxonomy = QuestionTaxonomyRepository();
  final _exams = ExamRepository();
  CourseModel? _subject;
  String? _topic;
  String? _aspect;
  final _year = TextEditingController(text: DateTime.now().year.toString());
  bool _busy = false;

  @override
  void dispose() { _year.dispose(); super.dispose(); }

  Future<ExamModel?> _getOrCreateSet() async {
    final year = int.tryParse(_year.text.trim());
    if (_subject == null || year == null || year < 2000 || year > 2100) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a JAMB subject and enter a valid question year.')));
      return null;
    }
    final result = await _exams.getWhere(
      query: (q) => q.where('type', isEqualTo: ExamType.jamb.id),
      limit: 500,
    );
    if (result case Failure(message: final message)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return null;
    }
    final records = (result as Success<List<ExamModel>>).data;
    final matching = records.where((e) => e.metadata['mockExamBank'] != true && e.subjectId == _subject!.courseId && e.year == year).toList();
    if (matching.isNotEmpty) return matching.first;
    final exam = ExamModel(
      examId: _exams.newId(),
      title: '${_subject!.title} · JAMB $year',
      type: ExamType.jamb,
      courseId: _subject!.courseId,
      subjectId: _subject!.courseId,
      year: year,
      audienceSegment: 'prevarsity',
      totalQuestions: 0,
      isActive: false,
      durationMinutes: 180,
      supportedModes: const [ExamMode.official, ExamMode.practice, ExamMode.mock],
      metadata: {'board': 'JAMB', 'questionBank': true},
    );
    final saved = await _exams.save(exam);
    if (saved case Failure(message: final message)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return null;
    }
    return exam;
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      final exam = await _getOrCreateSet();
      if (exam == null || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => BulkQuestionUploadScreen(exam: exam, initialTopic: _topic, initialAspect: _aspect),
      ));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _manageQuestions() async {
    setState(() => _busy = true);
    try {
      final exam = await _getOrCreateSet();
      if (exam == null || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => QuestionManagerScreen(exam: exam)));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JAMB Question Bank')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Organise JAMB questions', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text('Choose the subject and examination year first. Then choose a topic or leave it on General drilling to include mixed topics from this subject only.'),
          const SizedBox(height: 22),
          StreamBuilder<List<CourseModel>>(
            stream: _subjects.streamCollection(query: (q) => q.where('categoryId', isEqualTo: 'jamb').where('isActive', isEqualTo: true).orderBy('title')),
            builder: (context, snapshot) {
              final subjects = snapshot.data ?? const <CourseModel>[];
              return DropdownButtonFormField<String>(
                value: subjects.any((s) => s.courseId == _subject?.courseId) ? _subject!.courseId : null,
                decoration: const InputDecoration(labelText: '1. JAMB subject', border: OutlineInputBorder()),
                items: subjects.map((s) => DropdownMenuItem(value: s.courseId, child: Text(s.title))).toList(),
                onChanged: snapshot.hasData ? (id) { setState(() { _subject = subjects.firstWhere((s) => s.courseId == id); _topic = null; _aspect = null; }); } : null,
                hint: Text(snapshot.hasError ? 'Could not load JAMB subjects' : 'Select a subject already uploaded'),
              );
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '2. JAMB examination year', hintText: 'e.g. 2024', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          if (_subject != null)
            StreamBuilder<List<QuestionTaxonomyModel>>(
              stream: _taxonomy.watchBySubject(_subject!.courseId),
              builder: (context, snapshot) {
                final taxonomy = snapshot.data ?? const <QuestionTaxonomyModel>[];
                final topics = taxonomy.map((t) => t.topic.trim()).where((t) => t.isNotEmpty).toSet().toList()..sort();
                final aspects = taxonomy.where((t) => _topic == null || t.topic == _topic)
                    .map((t) => t.aspect?.trim() ?? '').where((a) => a.isNotEmpty).toSet().toList()..sort();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _topic != null && topics.contains(_topic) ? _topic : '',
                      decoration: const InputDecoration(labelText: '3. Topic (optional)', border: OutlineInputBorder()),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('General drilling — all topics in this subject')),
                        ...topics.map((t) => DropdownMenuItem(value: t, child: Text(t))),
                      ],
                      onChanged: (value) => setState(() { _topic = value == null || value.isEmpty ? null : value; _aspect = null; }),
                      hint: Text(snapshot.hasError ? 'Could not load topics' : topics.isEmpty ? 'No topics uploaded for this subject yet' : 'Select a topic'),
                    ),
                    if (_topic != null && aspects.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _aspect != null && aspects.contains(_aspect) ? _aspect : '',
                        decoration: const InputDecoration(labelText: '4. Subtopic / aspect (optional)', border: OutlineInputBorder()),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('All aspects in this topic')),
                          ...aspects.map((a) => DropdownMenuItem(value: a, child: Text(a))),
                        ],
                        onChanged: (value) => setState(() => _aspect = value == null || value.isEmpty ? null : value),
                      ),
                    ],
                  ],
                );
              },
            )
          else
            const InputDecorator(
              decoration: InputDecoration(labelText: '3. Topic (optional)', border: OutlineInputBorder()),
              child: Text('Select a subject to load its topics.'),
            ),
          const SizedBox(height: 24),
          PrimaryButton(label: _busy ? 'Please wait…' : 'Bulk upload questions', onPressed: _busy ? null : _upload),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _busy ? null : _manageQuestions,
            child: const Text('Manage questions for this subject and year'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const JambMockExamBankScreen())),
            icon: const Icon(Icons.assignment_turned_in_outlined),
            label: const Text('Create / bulk upload Mock Exam questions'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkJambSyllabusUploadScreen())),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Bulk upload JAMB syllabus'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () async {
              await Navigator.push(context, MaterialPageRoute(
                builder: (_) => const BulkQuestionTaxonomyUploadScreen(categoryId: 'jamb', categoryLabel: 'JAMB'),
              ));
            },
            icon: const Icon(Icons.account_tree_outlined),
            label: const Text('Manage JAMB topics and subtopics'),
          ),
          const SizedBox(height: 14),
          Text('Upload file format: CSV or JSON. Each question is saved under the selected JAMB subject and year. Topic can be supplied per row; otherwise the selected topic is applied.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
        ],
      )),
    );
  }
}
