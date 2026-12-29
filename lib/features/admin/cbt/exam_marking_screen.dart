import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/enums/content_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/exam_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../repositories/learning_repository.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

class ExamMarkingScreen extends StatefulWidget {
  final ExamModel exam;
  final ExamAttemptModel attempt;

  const ExamMarkingScreen({super.key, required this.exam, required this.attempt});

  @override
  State<ExamMarkingScreen> createState() => _ExamMarkingScreenState();
}

class _ExamMarkingScreenState extends State<ExamMarkingScreen> {
  final ExamSessionRepository _sessions = ExamSessionRepository();
  final QuestionRepository _questionsRepository = QuestionRepository();
  final ExamAttemptRepository _attempts = ExamAttemptRepository();
  final TextEditingController _score = TextEditingController();
  final TextEditingController _remark = TextEditingController();

  ExamSessionModel? _session;
  List<QuestionModel> _questions = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _score.text = widget.attempt.publishedScorePercent.toStringAsFixed(1);
    _remark.text = widget.attempt.adminRemark ?? '';
    _load();
  }

  @override
  void dispose() {
    _score.dispose();
    _remark.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await _sessions.getById(widget.attempt.sessionId);
    final session = switch (result) {
      Success(data: final value) => value,
      Failure() => null,
    };
    if (session == null) {
      if (mounted) setState(() { _loading = false; _error = 'The submitted answer record could not be found.'; });
      return;
    }
    final questions = <QuestionModel>[];
    for (final id in session.questionOrder) {
      final qResult = await _questionsRepository.getById(id);
      if (qResult case Success(data: final question) when question != null) {
        questions.add(question);
      }
    }
    if (!mounted) return;
    setState(() { _session = session; _questions = questions; _loading = false; });
  }

  String _answer(QuestionModel question, dynamic value) {
    if (value == null) return 'No answer submitted';
    if (value is List) {
      return value.map((v) => _answer(question, v)).join(', ');
    }
    final index = int.tryParse(value.toString());
    if ((question.type == QuestionType.singleChoice || question.type == QuestionType.trueFalse) &&
        index != null && index >= 0 && index < question.options.length) {
      return question.options[index];
    }
    return value.toString();
  }

  String _correctAnswer(QuestionModel question) {
    if (question.correctAnswers.isNotEmpty) {
      return question.correctAnswers.map((v) => _answer(question, v)).join(', ');
    }
    if (question.correctOptionIndex >= 0 && question.correctOptionIndex < question.options.length) {
      return question.options[question.correctOptionIndex];
    }
    return 'Manual marking required';
  }

  Future<void> _save({required bool release}) async {
    final score = double.tryParse(_score.text.trim());
    if (score == null || score < 0 || score > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid score from 0 to 100.')),
      );
      return;
    }
    setState(() => _saving = true);
    final uid = Supabase.instance.client.auth.currentUser?.id;
    final updated = widget.attempt.copyWith(
      adminScorePercent: score,
      adminRemark: _remark.text.trim(),
      reviewedBy: uid,
      reviewedAt: DateTime.now().toUtc(),
      resultReleased: release || widget.attempt.resultReleased,
      passed: score >= widget.exam.passMarkPercent,
    );
    final result = await _attempts.save(updated);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result case Failure(message: final message)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save marking: $message')));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(release ? 'Result released to the student.' : 'Marking saved as a draft.')),
    );
    if (release) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final titleColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return Scaffold(
      appBar: AppBar(title: const Text('Exam Marking Centre')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.exam.title, style: AppTextStyles.titleMedium(titleColor)),
                          const SizedBox(height: 6),
                          Text('Candidate: ${widget.attempt.userId}', style: AppTextStyles.bodySmall(bodyColor)),
                          Text('Submitted: ${widget.attempt.submittedAt.toLocal()}', style: AppTextStyles.bodySmall(bodyColor)),
                          const SizedBox(height: 8),
                          Text(
                            widget.attempt.resultReleased ? 'Result already released' : 'Awaiting admin marking and release',
                            style: AppTextStyles.bodyMedium(
                              widget.attempt.resultReleased ? AppColors.success : AppColors.highlightOrange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Submitted answers', style: AppTextStyles.titleMedium(titleColor)),
                    const SizedBox(height: 8),
                    if (_questions.isEmpty)
                      const EmptyView(message: 'No answer details could be loaded.', icon: Icons.quiz_outlined)
                    else
                      for (var i = 0; i < _questions.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CustomCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Question ${i + 1}', style: AppTextStyles.bodySmall(AppColors.primaryBlue)),
                                const SizedBox(height: 5),
                                Text(_questions[i].text, style: AppTextStyles.bodyMedium(titleColor)),
                                const SizedBox(height: 10),
                                Text('Candidate answer: ${_answer(_questions[i], _session!.answers[_questions[i].questionId])}',
                                    style: AppTextStyles.bodyMedium(bodyColor)),
                                const SizedBox(height: 4),
                                Text('Answer key: ${_correctAnswer(_questions[i])}',
                                    style: AppTextStyles.bodyMedium(AppColors.success)),
                                if ((_questions[i].explanation ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(_questions[i].explanation!, style: AppTextStyles.bodySmall(bodyColor)),
                                ],
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: 12),
                    Text('Final score', style: AppTextStyles.titleMedium(titleColor)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _score,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Score (%)', hintText: '0–100'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _remark,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Admin remark (optional)',
                        hintText: 'Feedback for the candidate',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton(
                      onPressed: _saving ? null : () => _save(release: false),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('Save marking'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _saving ? null : () => _save(release: true),
                      icon: const Icon(Icons.publish_rounded),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(_saving ? 'Saving…' : 'Release result to student'),
                      ),
                    ),
                  ],
                ),
    );
  }
}
