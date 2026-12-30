import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'gigatic_admin_camera_view.dart';
import 'cbt_malpractice_incidents_screen.dart';
import '../../../core/enums/content_type.dart';
import '../../../models/app_settings_models.dart';
import '../../../models/exam_model.dart';
import '../../../models/exam_session_model.dart';
import '../../../repositories/learning_repository.dart';
import '../../../repositories/settings_repository.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

/// Gigatic CBT live tracker. Reads the same auto-saved exam sessions used
/// by the student runner; Supabase Realtime refreshes this view as sessions
/// change. "Last saved" is shown as a save heartbeat, not as a guaranteed
/// online/offline connection signal.
class CbtLiveTrackerScreen extends StatelessWidget {
  const CbtLiveTrackerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live CBT Tracker')),
      body: StreamBuilder<CbtSettingsModel>(
        stream: AppSettingsRepository().watchCbtSettings(),
        builder: (context, settingsSnapshot) {
          if (settingsSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          if (settingsSnapshot.hasError) {
            return const ErrorView(message: 'Could not load Gigatic CBT settings.');
          }
          if (!(settingsSnapshot.data?.gigaticCbtEnabled ?? false)) {
            return const EmptyView(
              message: 'Gigatic CBT is currently disabled by the administrator.',
              icon: Icons.lock_outline_rounded,
            );
          }
          return StreamBuilder<List<ExamSessionModel>>(
            stream: ExamSessionRepository().watchActiveSessionsForAdmin(),
            builder: (context, sessionSnapshot) {
          if (sessionSnapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          if (sessionSnapshot.hasError) {
            return const ErrorView(message: 'Could not load live CBT sessions.');
          }

          final sessions = sessionSnapshot.data ?? const <ExamSessionModel>[];
          return StreamBuilder<List<ExamModel>>(
            stream: ExamRepository().streamCollection(),
            builder: (context, examSnapshot) {
              if (examSnapshot.hasError) {
                return const ErrorView(message: 'Could not load examination details.');
              }
              final examsById = {
                for (final exam in examSnapshot.data ?? const <ExamModel>[])
                  exam.examId: exam.title,
              };
              final active = sessions
                  .where((session) => session.status == ExamSessionStatus.inProgress)
                  .length;
              final paused = sessions
                  .where((session) => session.status == ExamSessionStatus.paused)
                  .length;

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  const _MalpracticeAlertBanner(),
                  const SizedBox(height: 12),
                  Text(
                    'Candidate activity updates as exam sessions auto-save.',
                    style: AppTextStyles.bodySmall(
                      Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: _SummaryCard(label: 'In progress', value: '${active}', color: AppColors.success)),
                      const SizedBox(width: 10),
                      Expanded(child: _SummaryCard(label: 'Paused', value: '${paused}', color: AppColors.highlightOrange)),
                      const SizedBox(width: 10),
                      Expanded(child: _SummaryCard(label: 'Total', value: '${sessions.length}', color: AppColors.primaryBlue)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (sessions.isEmpty)
                    const EmptyView(
                      message: 'No candidates are taking or resuming an exam right now.',
                      icon: Icons.monitor_heart_outlined,
                    )
                  else
                    ...sessions.map(
                      (session) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _LiveSessionCard(
                          session: session,
                          examTitle: examsById[session.examId] ?? 'Exam ${session.examId}',
                        ),
                      ),
                    ),
                ],
              );
            },
          );
            },
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppTextStyles.titleLarge(color)),
          const SizedBox(height: 3),
          Text(label, style: AppTextStyles.bodySmall(AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _LiveSessionCard extends StatelessWidget {
  final ExamSessionModel session;
  final String examTitle;

  const _LiveSessionCard({required this.session, required this.examTitle});

  String _clock(int? seconds) {
    if (seconds == null) return 'Untimed';
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final remainder = safe % 60;
    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}'
        : '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  String _lastSaved(DateTime savedAt) {
    final elapsed = DateTime.now().difference(savedAt);
    if (elapsed.inSeconds < 60) return 'just now';
    if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
    if (elapsed.inHours < 24) return '${elapsed.inHours} hr ago';
    return '${elapsed.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    final total = session.questionOrder.length;
    final answered = session.answers.values.where((answer) {
      if (answer == null) return false;
      if (answer is String) return answer.trim().isNotEmpty;
      if (answer is List) return answer.isNotEmpty;
      if (answer is Map) return answer.isNotEmpty;
      return true;
    }).length;
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);
    final isPaused = session.status == ExamSessionStatus.paused;
    final candidateCode = session.userId.length > 8
        ? session.userId.substring(0, 8)
        : session.userId;

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  examTitle,
                  style: AppTextStyles.titleMedium(
                    Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: (isPaused ? AppColors.highlightOrange : AppColors.success).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isPaused ? 'Paused' : 'In progress',
                  style: AppTextStyles.bodySmall(isPaused ? AppColors.highlightOrange : AppColors.success),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Candidate ID: $candidateCode', style: AppTextStyles.bodySmall(AppColors.textSecondary)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Answered $answered of $total', style: AppTextStyles.bodySmall(AppColors.textSecondary)),
              Text('${(progress * 100).round()}%', style: AppTextStyles.bodySmall(AppColors.primaryBlue)),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.10),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const Text('Live camera', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          GigaticAdminCameraView(sessionId: session.sessionId),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Meta(label: 'Current question', value: total == 0 ? '—' : '${session.currentQuestionIndex + 1} / $total'),
              _Meta(label: 'Time remaining', value: _clock(session.remainingSeconds)),
              _Meta(label: 'Flagged', value: '${session.flaggedQuestionIds.length}'),
              _Meta(label: 'Last saved', value: _lastSaved(session.lastSavedAt)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final String label;
  final String value;

  const _Meta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.bodySmall(AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: AppTextStyles.bodyMedium(AppColors.textPrimary)),
      ],
    );
  }
}


/// Live alert banner shown while an administrator is monitoring candidates.
class _MalpracticeAlertBanner extends StatefulWidget {
  const _MalpracticeAlertBanner();

  @override
  State<_MalpracticeAlertBanner> createState() => _MalpracticeAlertBannerState();
}

class _MalpracticeAlertBannerState extends State<_MalpracticeAlertBanner> {
  late final Stream<List<Map<String, dynamic>>> _incidentsStream;

  @override
  void initState() {
    super.initState();
    _incidentsStream = Supabase.instance.client
        .from('lenora_cbt_malpractice_incidents')
        .stream(primaryKey: ['id'])
        .order('detected_at', ascending: false);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _incidentsStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final unresolved = snapshot.data!.where((incident) {
          final status = incident['status']?.toString() ?? 'pending_review';
          return status != 'cleared' && status != 'confirmed';
        }).length;
        if (unresolved == 0) return const SizedBox.shrink();
        return Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: ListTile(
            leading: Icon(Icons.notification_important, color: Theme.of(context).colorScheme.onErrorContainer),
            title: Text(
              '$unresolved malpractice alert${unresolved == 1 ? '' : 's'} need review',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              'A candidate camera/face-visibility incident has been reported.',
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
            trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onErrorContainer),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CbtMalpracticeIncidentsScreen()),
            ),
          ),
        );
      },
    );
  }
}
