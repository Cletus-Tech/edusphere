import 'package:flutter_test/flutter_test.dart';
import 'package:lenora/repositories/base_repository.dart';

void main() {
  group('SupabaseCollectionQuery', () {
    final rows = <Map<String, dynamic>>[
      {'document_id': 'a', 'data': {'subject': 'Maths', 'year': 2024, 'tags': ['algebra'], 'score': 40}},
      {'document_id': 'b', 'data': {'subject': 'English', 'year': 2025, 'tags': ['grammar'], 'score': 80}},
      {'document_id': 'c', 'data': {'subject': 'Maths', 'year': 2026, 'tags': ['geometry'], 'score': 60}},
    ];

    test('combines equality and range filters', () {
      final query = SupabaseCollectionQuery()
        ..where('subject', isEqualTo: 'Maths')
        ..where('year', isGreaterThanOrEqualTo: 2025);
      final result = query.sortAndLimit(rows, null);
      expect(result.map((row) => row['document_id']), ['c']);
    });

    test('supports whereIn and arrayContains', () {
      final query = SupabaseCollectionQuery()
        ..where('subject', whereIn: ['Maths', 'English'])
        ..where('tags', arrayContains: 'grammar');
      final result = query.sortAndLimit(rows, null);
      expect(result.map((row) => row['document_id']), ['b']);
    });

    test('sorts by multiple fields and applies the limit afterwards', () {
      final query = SupabaseCollectionQuery()
        ..orderBy('subject')
        ..orderBy('year', descending: true);
      final result = query.sortAndLimit(rows, 2);
      expect(result.map((row) => row['document_id']), ['b', 'c']);
    });

    test('applies startAt and endAt to the first ordered field', () {
      final query = SupabaseCollectionQuery()
        ..orderBy('year')
        ..startAt([2025])
        ..endAt([2025]);
      final result = query.sortAndLimit(rows, null);
      expect(result.map((row) => row['document_id']), ['b']);
    });

    test('compares DateTime values by normalized UTC instant', () {
      final instant = DateTime.utc(2026, 12, 30, 12);
      final query = SupabaseCollectionQuery()
        ..where('createdAt', isEqualTo: instant);
      final result = query.sortAndLimit([
        {'document_id': 'utc', 'data': {'createdAt': instant}},
        {'document_id': 'local', 'data': {'createdAt': instant.toLocal()}},
      ], null);
      expect(result, hasLength(2));
    });
  });
}
