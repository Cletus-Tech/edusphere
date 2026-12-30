import 'package:flutter_test/flutter_test.dart';
import 'package:lenora/services/exam/jamb_question_topic_classifier.dart';

void main() {
  const classifier = JambQuestionTopicClassifier();

  group('JAMB question topic classifier', () {
    test('classifies government questions using multiple signals', () {
      final result = classifier.suggest(
        subject: 'Government',
        questionText: 'The constitution establishes separation of powers and checks and balances between branches.',
      );
      expect(result?.topic, 'Constitution and Constitutionalism');
      expect(result!.matchedTerms, greaterThanOrEqualTo(2));
    });

    test('classifies economics using a distinctive syllabus phrase', () {
      final result = classifier.suggest(
        subject: 'Economics',
        questionText: 'Under the law of demand, what happens when price falls?',
      );
      expect(result?.topic, 'Demand and Supply');
    });

    test('classifies literature in English', () {
      final result = classifier.suggest(
        subject: 'Literature in English',
        questionText: 'Identify the metaphor and personification used in the poem.',
      );
      expect(result?.topic, 'Literary Terms and Devices');
    });

    test('classifies Hausa topics after normalizing punctuation', () {
      final result = classifier.suggest(
        subject: 'Hausa',
        questionText: "What does the expression al'ada hausa mean?",
      );
      expect(result?.topic, 'Hausa Culture and Traditions');
    });

    test('supports common subject aliases', () {
      final result = classifier.suggest(
        subject: 'CRS',
        questionText: 'Love your neighbour and forgiveness are central Christian teachings.',
      );
      expect(result?.topic, 'Christian Ethics');
    });

    test('resolves a full Literature in English mock-paper title correctly', () {
      final result = classifier.suggest(
        subject: 'JAMB Mock · Literature in English · 2026',
        questionText: 'Identify the metaphor and personification used in the poem.',
      );
      expect(result?.topic, 'Literary Terms and Devices');
    });

    test('resolves Principles of Accounts inside a full mock-paper title', () {
      final result = classifier.suggest(
        subject: 'JAMB Mock · Principles of Accounts · 2026',
        questionText: 'The suspense account is used when the trial balance fails to agree.',
      );
      expect(result?.topic, 'Trial Balance and Errors');
    });

    test('classifies computer studies questions', () {
      final result = classifier.suggest(
        subject: 'Computer Studies',
        questionText: 'Which operating system manages memory and process scheduling?',
      );
      expect(result?.topic, 'Hardware and Software');
    });

    test('classifies PHE questions', () {
      final result = classifier.suggest(
        subject: 'PHE',
        questionText: 'The circulatory system transports oxygen around the body.',
      );
      expect(result?.topic, 'Human Anatomy and Physiology');
    });

    test('leaves weak or unrelated questions for administrator review', () {
      final result = classifier.suggest(
        subject: 'Government',
        questionText: 'What is the role of a person in society?',
      );
      expect(result, isNull);
    });

    test('returns null for a subject with no configured rules', () {
      expect(
        classifier.suggest(subject: 'Yoruba', questionText: 'A completely unrelated sentence.'),
        isNull,
      );
    });
  });
}
