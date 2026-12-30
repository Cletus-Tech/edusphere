import 'dart:math';

import 'package:flutter/material.dart';
import '../../core/enums/content_type.dart';
import '../../core/utils/result.dart';
import '../../models/app_settings_models.dart';
import '../../models/course_model.dart';
import '../../models/exam_model.dart';
import '../../models/question_taxonomy_model.dart';
import '../../repositories/learning_repository.dart';
import '../../repositories/question_taxonomy_repository.dart';
import '../../repositories/settings_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/firebase/auth_service.dart';
import '../../shared/widgets/custom_card.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'exam_runner_screen.dart';

/// Guided practice: choose an admin-configured practice exam, then narrow
/// its question bank to a topic/aspect or mix everything. It never changes
/// official/mock entry points and never edits the underlying question bank.
class PracticeQuestionSelectorScreen extends StatefulWidget {
  final CourseModel subject;
  const PracticeQuestionSelectorScreen({super.key, required this.subject});

  @override
  State<PracticeQuestionSelectorScreen> createState() => _PracticeQuestionSelectorScreenState();
}

class _PracticeQuestionSelectorScreenState extends State<PracticeQuestionSelectorScreen> {
  late final Stream<List<ExamModel>> _exams;
  late final Stream<CbtSettingsModel> _settings;
  late final Stream<List<QuestionTaxonomyModel>> _taxonomy;
  ExamModel? _selectedExam;
  Future<List<QuestionModel>>? _questionsFuture;
  final Set<String> _selectedTopics = <String>{};
  String? _aspect;
  int? _year;
  int _questionCount = 0;
  final TextEditingController _durationController = TextEditingController();
  final TextEditingController _questionCountController = TextEditingController();
  bool _shuffle = true;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _exams = ExamRepository().streamCollection();
    _settings = AppSettingsRepository().watchCbtSettings();
    _taxonomy = QuestionTaxonomyRepository().watchBySubject(widget.subject.courseId);
  }

  @override
  void dispose() {
    _durationController.dispose();
    _questionCountController.dispose();
    super.dispose();
  }

  void _chooseExam(ExamModel exam) {
    setState(() {
      _selectedExam = exam;
      _selectedTopics.clear();
      _aspect = null;
      _durationController.clear();
      _year = null;
      _questionCount = 0;
      _questionCountController.clear();
      _questionsFuture = QuestionRepository().fetchPageForExam(
        exam.examId,
        limit: exam.totalQuestions > 0 ? exam.totalQuestions : 500,
      );
    });
  }

  List<String> _topics(List<QuestionModel> questions, List<QuestionTaxonomyModel> taxonomy) {
    final values = <String>{
      ...questions.map((q) => q.topic?.trim() ?? '').where((v) => v.isNotEmpty),
      ...taxonomy.map((t) => t.topic.trim()).where((v) => v.isNotEmpty),
    };
    final sorted = values.toList()..sort();
    return sorted;
  }

  List<String> _aspects(List<QuestionModel> questions, List<QuestionTaxonomyModel> taxonomy) {
    final values = <String>{
      ...questions
          .where((q) => _selectedTopics.isEmpty || _selectedTopics.contains(q.topic?.trim()))
          .map((q) => q.aspect?.trim() ?? '')
          .where((v) => v.isNotEmpty),
      ...taxonomy
          .where((t) => _selectedTopics.isEmpty || _selectedTopics.contains(t.topic))
          .map((t) => t.aspect?.trim() ?? '')
          .where((v) => v.isNotEmpty),
    };
    final sorted = values.toList()..sort();
    return sorted;
  }

  List<QuestionModel> _filtered(List<QuestionModel> questions) => questions.where((q) {
        if (_selectedTopics.isNotEmpty && !_selectedTopics.contains(q.topic?.trim())) return false;
        if (_aspect != null && q.aspect?.trim() != _aspect) return false;
        if (_year != null && q.year != _year) return false;
        return true;
      }).toList();

  Future<void> _startPractice(List<QuestionModel> questions) async {
    final exam = _selectedExam;
    if (exam == null || _starting) return;
    setState(() => _starting = true);
    final uid = AuthService().currentUser?.uid;
    if (uid == null) {
      if (mounted) {
        setState(() => _starting = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to start practice.')));
      }
      return;
    }

    final profileResult = await UserRepository().getById(uid);
    if (!mounted) return;
    if (profileResult case Failure(message: final message)) {
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not verify your account: $message')));
      return;
    }
    final user = profileResult.dataOrNull;
    if (user == null) {
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your student profile could not be loaded.')));
      return;
    }

    final settings = await AppSettingsRepository().watchCbtSettings().first;
    if (!mounted) return;
    if (!settings.practiceEnabled) {
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Practice has been disabled by the administrator.')));
      return;
    }
    if ((settings.requirePremiumForPractice || exam.isPremium) && !user.isPremium) {
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This practice set requires a premium account.')));
      return;
    }

    final allAttempts = await ExamAttemptRepository().fetchAttemptsForExam(uid, exam.examId);
    if (!mounted) return;
    final practiceAttempts = settings.freeAttemptLimit == null || user.isPremium
        ? const <dynamic>[]
        : await ExamAttemptRepository().fetchAttemptsForExam(uid, exam.examId, mode: ExamMode.practice);
    if (!mounted) return;
    final examLimit = exam.attemptLimit;
    final globalFreeLimit = user.isPremium ? null : settings.freeAttemptLimit;
    if ((examLimit != null && allAttempts.length >= examLimit) ||
        (globalFreeLimit != null && practiceAttempts.length >= globalFreeLimit)) {
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You have reached the allowed practice attempts for this set.')));
      return;
    }

    var pool = _filtered(questions);
    if (pool.isEmpty) {
      setState(() => _starting = false);
      return;
    }
    if (_questionCount > 0 && pool.length > _questionCount) {
      pool = [...pool]..shuffle(Random());
      pool = pool.take(_questionCount).toList();
    }
    final freeQuestionLimit = user.isPremium ? null : settings.freeUserQuestionLimit;
    if (freeQuestionLimit != null && freeQuestionLimit > 0 && pool.length > freeQuestionLimit) {
      pool = pool.take(freeQuestionLimit).toList();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Your current plan allows up to $freeQuestionLimit questions per practice session.')),
      );
    }
    final ids = pool.map((q) => q.questionId).toList();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExamRunnerScreen(
          exam: exam,
          mode: ExamMode.practice,
          questionIdsOverride: ids,
          shuffleQuestionsOverride: _shuffle,
          practiceDurationMinutesOverride: int.tryParse(_durationController.text.trim()),
        ),
      ),
    );
    if (mounted) setState(() => _starting = false);
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: Text('${subject.title} Practice')),
      body: SafeArea(
        child: StreamBuilder<CbtSettingsModel>(
          stream: _settings,
          builder: (context, settingsSnapshot) {
            if (settingsSnapshot.connectionState == ConnectionState.waiting) return const LoadingView();
            if (settingsSnapshot.hasError) return const ErrorView(message: 'Could not verify practice settings.');
            final settings = settingsSnapshot.data ?? const CbtSettingsModel();
            if (!settings.practiceEnabled) {
              return const EmptyView(
                icon: Icons.lock_outline_rounded,
                message: 'Practice is temporarily unavailable. The administrator has disabled practice sessions.',
              );
            }
            return StreamBuilder<List<ExamModel>>(
              stream: _exams,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
            if (snapshot.hasError) return const ErrorView(message: 'Could not load practice sets right now.');
            final exams = (snapshot.data ?? const <ExamModel>[]).where((exam) =>
                exam.isCurrentlyAvailable &&
                exam.supportedModes.contains(ExamMode.practice) &&
                (exam.courseId == subject.courseId || exam.subjectId == subject.courseId)).toList()
              ..sort((a, b) => a.title.compareTo(b.title));
            if (exams.isEmpty) {
              return const EmptyView(
                icon: Icons.quiz_outlined,
                message: 'No practice question sets are available for this subject yet.',
              );
            }
            if (_selectedExam == null) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text('Choose what to practise', style: AppTextStyles.titleMedium(textColor)),
                  const SizedBox(height: 6),
                  Text('Select a practice set, then choose your topics, question count and time limit.',
                      style: AppTextStyles.bodySmall(bodyColor)),
                  const SizedBox(height: 16),
                  for (final exam in exams)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CustomCard(
                        onTap: () => _chooseExam(exam),
                        child: Row(
                          children: [
                            const Icon(Icons.menu_book_rounded, color: AppColors.accentGreen),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(exam.title, style: AppTextStyles.titleMedium(textColor)),
                                  Text(
                                    '${exam.totalQuestions > 0 ? exam.totalQuestions : 'Question bank'} questions · Practice',
                                    style: AppTextStyles.bodySmall(bodyColor),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }

            final exam = _selectedExam!;
            return FutureBuilder<List<QuestionModel>>(
              future: _questionsFuture,
              builder: (context, questionSnapshot) {
                if (questionSnapshot.connectionState == ConnectionState.waiting) return const LoadingView();
                if (questionSnapshot.hasError) return const ErrorView(message: 'Could not load this question bank.');
                final questions = questionSnapshot.data ?? const <QuestionModel>[];
                if (questions.isEmpty) {
                  return const EmptyView(icon: Icons.quiz_outlined, message: 'No questions have been added to this practice set yet.');
                }
                return StreamBuilder<List<QuestionTaxonomyModel>>(
                  stream: _taxonomy,
                  builder: (context, taxonomySnapshot) {
                    final taxonomy = taxonomySnapshot.data ?? const <QuestionTaxonomyModel>[];
                    final topics = _topics(questions, taxonomy);
                    final aspects = _aspects(questions, taxonomy);
                    final years = questions.map((q) => q.year).whereType<int>().toSet().toList()..sort((a, b) => b.compareTo(a));
                    final matching = _filtered(questions);

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => setState(() {
                                _selectedExam = null;
                                _questionsFuture = null;
                              }),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            Expanded(child: Text(exam.title, style: AppTextStyles.titleMedium(textColor))),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Choose the question year, one or more topics (or General drilling), question count and your own time limit.',
                            style: AppTextStyles.bodySmall(bodyColor)),
                        const SizedBox(height: 18),
                        if (years.isNotEmpty) ...[
                          Text('Past-question year', style: AppTextStyles.titleMedium(textColor)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int?>(
                            value: _year,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Question year'),
                            items: [
                              const DropdownMenuItem<int?>(value: null, child: Text('All available years')),
                              ...years.map((year) => DropdownMenuItem<int?>(value: year, child: Text('$year'))),
                            ],
                            onChanged: (value) => setState(() { _year = value; _questionCount = 0; }),
                          ),
                          const SizedBox(height: 18),
                        ],
                        Text('Topics to practise', style: AppTextStyles.titleMedium(textColor)),
                        const SizedBox(height: 6),
                        Text('Choose as many topics as you want, or select General drilling to include every topic in this subject.',
                            style: AppTextStyles.bodySmall(bodyColor)),
                        const SizedBox(height: 6),
                        Text(_selectedTopics.isEmpty ? 'Selected: General drilling (all ${topics.length} topics)' : 'Selected: ${_selectedTopics.length} topic${_selectedTopics.length == 1 ? '' : 's'}', style: AppTextStyles.bodySmall(bodyColor)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('General drilling · all topics'),
                              selected: _selectedTopics.isEmpty,
                              onSelected: (_) => setState(() {
                                _selectedTopics.clear();
                                _aspect = null;
                                _questionCount = 0;
                              }),
                            ),
                            ...topics.map((topic) => FilterChip(
                              label: Text(topic),
                              selected: _selectedTopics.contains(topic),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _selectedTopics.add(topic);
                                } else {
                                  _selectedTopics.remove(topic);
                                }
                                _aspect = null;
                                _questionCount = 0;
                              }),
                            )),
                          ],
                        ),
                        if (aspects.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text('Aspect / subtopic', style: AppTextStyles.titleMedium(textColor)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String?>(
                            value: _aspect,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Narrow the practice further'),
                            hint: const Text('All aspects'),
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('All aspects')),
                              ...aspects.map((a) => DropdownMenuItem<String?>(value: a, child: Text(a))),
                            ],
                            onChanged: (value) => setState(() => _aspect = value),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Text('Number of questions', style: AppTextStyles.titleMedium(textColor)),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _questionCountController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'How many questions?',
                            hintText: 'Enter any number up to ${matching.length}',
                            helperText: 'Leave blank to use all ${matching.length} matching questions.',
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (value) {
                            final parsed = int.tryParse(value.trim());
                            setState(() => _questionCount = parsed != null && parsed > 0 ? parsed : 0);
                          },
                        ),
                        const SizedBox(height: 18),
                        Text('Time limit', style: AppTextStyles.titleMedium(textColor)),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _durationController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'How many minutes?',
                            hintText: 'Enter your own time in minutes',
                            helperText: 'No preset maximum. Leave blank for untimed practice.',
                            border: OutlineInputBorder(),
                            suffixText: 'minutes',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_questionCount > matching.length) Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('There are only ${matching.length} questions matching your selection.', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Shuffle questions'),
                          subtitle: const Text('Randomize the order for this practice session.'),
                          value: _shuffle,
                          onChanged: (value) => setState(() => _shuffle = value),
                        ),
                        const SizedBox(height: 8),
                        CustomCard(
                          child: Row(
                            children: [
                              const Icon(Icons.library_books_outlined, color: AppColors.accentGreen),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${matching.length} question${matching.length == 1 ? '' : 's'} match this selection.',
                                  style: AppTextStyles.bodyMedium(textColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: matching.isEmpty || _starting || (_questionCount > matching.length) || (int.tryParse(_durationController.text.trim()) != null && int.parse(_durationController.text.trim()) <= 0) ? null : () => _startPractice(questions),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(_starting ? 'Starting…' : 'Start practice'),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
              },
            );
          },
        ),
      ),
    );
  }
}
