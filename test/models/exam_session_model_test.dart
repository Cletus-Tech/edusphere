import 'package:flutter_test/flutter_test.dart';
import 'package:lenora/core/enums/content_type.dart';
import 'package:lenora/models/exam_session_model.dart';

void main() {
  group('ExamSessionModel', () {
    test('round-trips the absolute deadline for timed sessions', () {
      final deadline = DateTime.utc(2026, 12, 31, 12, 30);
      final session = ExamSessionModel(
        sessionId: 'session-1',
        examId: 'exam-1',
        userId: 'user-1',
        mode: ExamMode.mock,
        remainingSeconds: 900,
        deadlineAt: deadline,
        startedAt: DateTime.utc(2026, 12, 31, 12, 15),
        lastSavedAt: DateTime.utc(2026, 12, 31, 12, 16),
      );

      final restored = ExamSessionModel.fromMap(session.toMap(), session.sessionId);

      expect(restored.deadlineAt, deadline);
      expect(restored.remainingSeconds, 900);
      expect(restored.mode, ExamMode.mock);
    });

    test('copyWith can sanitize a saved question order', () {
      final session = ExamSessionModel(
        sessionId: 'session-1',
        examId: 'exam-1',
        userId: 'user-1',
        questionOrder: const ['q1', 'q2', 'q3'],
        startedAt: DateTime.utc(2026, 12, 31),
        lastSavedAt: DateTime.utc(2026, 12, 31),
      );

      final restored = session.copyWith(questionOrder: const ['q1', 'q3']);

      expect(restored.questionOrder, ['q1', 'q3']);
    });
  });
}
