import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/enums/audit_action_type.dart';
import '../../../core/enums/content_type.dart';
import '../../../core/utils/result.dart';
import '../../../models/exam_model.dart';
import '../../../repositories/learning_repository.dart';
import '../../../services/audit/audit_log_service.dart';
import '../../../shared/dialogs/app_dialog.dart';
import '../../../shared/widgets/app_chip.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import 'exam_editor_screen.dart';
import 'question_manager_screen.dart';

/// Admin CRUD entry point for `exams/{examId}` — Stage 4.8B Part 2.
/// Was the biggest gap the Part 1 audit found: [ExamModel] already had
/// every admin-configurable field the CBT spec calls for (Stage 4.8A),
/// but nothing in the app could actually create or edit one — every
/// exam in Firestore had to be hand-written. This screen (plus
/// [ExamEditorScreen] and [QuestionManagerScreen]) closes that gap.
class ExamManagerScreen extends StatefulWidget {
  /// Stage CBT-3 — lets the CBT Control Center's Official/Practice/Mock
  /// tiles reuse this exact screen pre-filtered instead of either
  /// duplicating it three times or building three new list screens.
  /// `null` (the default, and what every pre-CBT-3 call site passes)
  /// keeps today's "All" behavior exactly as before.
  final ExamType? initialTypeFilter;

  const ExamManagerScreen({super.key, this.initialTypeFilter});

  @override
  State<ExamManagerScreen> createState() => _ExamManagerScreenState();
}

class _ExamManagerScreenState extends State<ExamManagerScreen> {
  final ExamRepository _repository = ExamRepository();
  ExamType? _typeFilter;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  late final Stream<List<ExamModel>> _examsStream;

  @override
  void initState() {
    super.initState();
    _typeFilter = widget.initialTypeFilter;
    _examsStream = _repository.streamCollection(query: (q) => q.orderBy('title'));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _delete(ExamModel exam) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Delete ${exam.title}?',
      message: 'This removes the exam record. Its questions and any student attempts/sessions '
          'already recorded are not deleted, but will no longer show a valid exam.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;

    final result = await _repository.delete(exam.examId);
    if (!mounted) return;
    if (result case Failure(message: final m)) {
      AppSnackbar.error(context, m);
      return;
    }
    AuditLogService.instance.log(
      action: AuditActionType.delete,
      module: AuditModules.academicStructure,
      targetCollection: AppConstants.examsCollection,
      targetId: exam.examId,
      targetTitle: exam.title,
    );
    AppSnackbar.success(context, 'Exam deleted.');
  }

  String _titleFor(ExamType? type) => switch (type) {
        ExamType.cbt => 'Official Exams',
        ExamType.practiceTest => 'Practice Exams',
        ExamType.mockExam => 'Mock Exams',
        ExamType.jamb => 'JAMB Question Bank',
        _ => 'Exams',
      };

  bool get _jambOnly => widget.initialTypeFilter == ExamType.jamb;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;
    final bodyColor = Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;

    return Scaffold(
      appBar: AppBar(title: Text(_titleFor(widget.initialTypeFilter))),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ExamEditorScreen(initialType: widget.initialTypeFilter)),
        ),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search exam title or type',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty ? null : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () { _searchController.clear(); setState(() => _query = ''); },
                  icon: const Icon(Icons.close),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                if (!_jambOnly)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppChip(label: 'All', selected: _typeFilter == null, onTap: () => setState(() => _typeFilter = null)),
                  ),
                if (!_jambOnly)
                  for (final type in ExamType.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: AppChip(
                        label: type.name,
                        selected: _typeFilter == type,
                        onTap: () => setState(() => _typeFilter = type),
                      ),
                    ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<ExamModel>>(
              stream: _examsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView();
                }
                if (snapshot.hasError) {
                  return const ErrorView(message: 'Could not load exams.');
                }
                final allExams = snapshot.data ?? const <ExamModel>[];
                final exams = allExams.where((e) =>
                  (_jambOnly ? e.type == ExamType.jamb : (_typeFilter == null || e.type == _typeFilter)) &&
                  (_query.isEmpty || e.title.toLowerCase().contains(_query) || e.type.name.toLowerCase().contains(_query))
                ).toList();
                if (exams.isEmpty) {
                  return EmptyView(
                    icon: Icons.quiz_outlined,
                    message: allExams.isEmpty ? 'No exams yet — tap + to create the first one.' : 'No exams match the current search or filter.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
                  itemCount: exams.length,
                  itemBuilder: (context, i) {
                    final exam = exams[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CustomCard(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ExamEditorScreen(existing: exam)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(exam.title,
                                            style: AppTextStyles.titleMedium(textColor),
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                      if (!exam.isActive) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.textSecondary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text('Inactive', style: AppTextStyles.bodySmall(AppColors.textSecondary)),
                                        ),
                                      ],
                                      if (exam.isPremium) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.highlightOrange.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text('Premium', style: AppTextStyles.bodySmall(AppColors.highlightOrange)),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    '${exam.type.name} · ${exam.durationMinutes} min · pass ${exam.passMarkPercent}%',
                                    style: AppTextStyles.bodySmall(bodyColor),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                switch (value) {
                                  case 'edit':
                                    Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => ExamEditorScreen(existing: exam)));
                                  case 'questions':
                                    Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => QuestionManagerScreen(exam: exam)));
                                  case 'delete':
                                    _delete(exam);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'edit', child: Text('Edit configuration')),
                                PopupMenuItem(value: 'questions', child: Text('Manage questions')),
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
