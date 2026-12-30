import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/result.dart';
import '../core/errors/app_exception.dart';
import '../models/firestore_model.dart';

/// Small Firestore-query-shaped adapter used by the existing repositories
/// while their collection/document data is moved onto PostgreSQL JSONB.
class SupabaseCollectionQuery {
  final List<({String field, String op, dynamic value})> filters = [];
  final List<({String field, bool descending})> ordering = [];
  final List<dynamic> _startAt = [];
  final List<dynamic> _endAt = [];

  SupabaseCollectionQuery where(
    String field, {
    dynamic isEqualTo,
    dynamic isGreaterThan,
    dynamic isGreaterThanOrEqualTo,
    dynamic isLessThan,
    dynamic isLessThanOrEqualTo,
    List<dynamic>? whereIn,
    dynamic arrayContains,
  }) {
    if (isEqualTo != null) filters.add((field: field, op: 'eq', value: isEqualTo));
    if (isGreaterThan != null) filters.add((field: field, op: 'gt', value: isGreaterThan));
    if (isGreaterThanOrEqualTo != null) filters.add((field: field, op: 'gte', value: isGreaterThanOrEqualTo));
    if (isLessThan != null) filters.add((field: field, op: 'lt', value: isLessThan));
    if (isLessThanOrEqualTo != null) filters.add((field: field, op: 'lte', value: isLessThanOrEqualTo));
    if (whereIn != null) filters.add((field: field, op: 'in', value: whereIn));
    if (arrayContains != null) filters.add((field: field, op: 'contains', value: arrayContains));
    return this;
  }

  SupabaseCollectionQuery orderBy(String field, {bool descending = false}) {
    ordering.add((field: field, descending: descending));
    return this;
  }

  SupabaseCollectionQuery startAt(List<dynamic> values) {
    _startAt
      ..clear()
      ..addAll(values);
    return this;
  }

  SupabaseCollectionQuery endAt(List<dynamic> values) {
    _endAt
      ..clear()
      ..addAll(values);
    return this;
  }

  bool matches(Map<String, dynamic> row) {
    final data = Map<String, dynamic>.from(row['data'] as Map? ?? const {});
    for (final filter in filters) {
      final actual = data[filter.field];
      final expected = filter.value;
      final comparison = _compare(actual, expected);
      switch (filter.op) {
        case 'eq':
          if (!_same(actual, expected)) return false;
          break;
        case 'gt':
          if (comparison <= 0) return false;
          break;
        case 'gte':
          if (comparison < 0) return false;
          break;
        case 'lt':
          if (comparison >= 0) return false;
          break;
        case 'lte':
          if (comparison > 0) return false;
          break;
        case 'in':
          if (!(expected as List).any((value) => _same(actual, value))) return false;
          break;
        case 'contains':
          if (actual is! List || !actual.any((value) => _same(value, expected))) return false;
          break;
      }
    }
    if (_startAt.isNotEmpty) {
      final field = ordering.isEmpty ? null : ordering.first.field;
      if (field != null && _compare(data[field], _startAt.first) < 0) return false;
    }
    if (_endAt.isNotEmpty) {
      final field = ordering.isEmpty ? null : ordering.first.field;
      if (field != null && _compare(data[field], _endAt.first) > 0) return false;
    }
    return true;
  }

  List<Map<String, dynamic>> sortAndLimit(List<Map<String, dynamic>> rows, int? limit) {
    final result = rows.where(matches).toList();
    if (ordering.isNotEmpty) {
      result.sort((a, b) {
        final left = Map<String, dynamic>.from(a['data'] as Map? ?? const {});
        final right = Map<String, dynamic>.from(b['data'] as Map? ?? const {});
        for (final order in ordering) {
          final value = _compare(left[order.field], right[order.field]);
          if (value != 0) return order.descending ? -value : value;
        }
        return 0;
      });
    }
    return limit == null ? result : result.take(limit).toList();
  }

  static bool _same(dynamic a, dynamic b) => _normalize(a) == _normalize(b);
  static dynamic _normalize(dynamic value) =>
      value is DateTime ? value.toUtc().toIso8601String() : value;

  static int _compare(dynamic a, dynamic b) {
    final left = _normalize(a);
    final right = _normalize(b);
    if (left == null && right == null) return 0;
    if (left == null) return -1;
    if (right == null) return 1;
    if (left is num && right is num) return left.compareTo(right);
    return left.toString().compareTo(right.toString());
  }
}

/// Supabase-backed collection repository. Each legacy collection maps to
/// a scoped row set in public.lenora_documents; model payloads remain JSONB
/// while ownership and access are enforced by PostgreSQL RLS.
abstract class BaseRepository<T extends FirestoreModel> {
  BaseRepository(this.collection);

  final String collection;
  final SupabaseClient _client = Supabase.instance.client;

  T fromMap(Map<String, dynamic> map, String id);

  /// Convert model payloads to values accepted by PostgREST's JSON encoder.
  /// Dart's jsonEncode does not serialize DateTime values by default, and
  /// several legacy Firestore-shaped models expose DateTime fields directly.
  /// Normalize recursively so bulk imports and ordinary saves behave alike.
  dynamic _jsonSafe(dynamic value) {
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return value.map((key, nested) => MapEntry(key.toString(), _jsonSafe(nested)));
    }
    if (value is Iterable) return value.map(_jsonSafe).toList();
    return value;
  }

  Future<Result<void>> save(T model) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) return const Result.failure('Sign in to save this item.');
      await _client.from('lenora_documents').upsert({
        'collection_name': collection,
        'document_id': model.id,
        'owner_id': user.id,
        'data': _jsonSafe(model.toMap()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'collection_name,document_id');
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<T?>> getById(String id) async {
    try {
      final row = await _client
          .from('lenora_documents')
          .select('data,document_id')
          .eq('collection_name', collection)
          .eq('document_id', id)
          .maybeSingle();
      if (row == null) return const Result.success(null);
      return Result.success(fromMap(Map<String, dynamic>.from(row['data'] as Map), id));
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Stream<T?> streamById(String id) => _client
      .from('lenora_documents')
      .stream(primaryKey: ['collection_name', 'document_id'])
      .eq('collection_name', collection)
      .map((rows) {
        final matches = rows.where((row) => row['document_id'] == id).toList();
        return matches.isEmpty
            ? null
            : fromMap(Map<String, dynamic>.from(matches.first['data'] as Map), id);
      });

  Stream<List<T>> streamCollection({
    SupabaseCollectionQuery Function(SupabaseCollectionQuery)? query,
    int? limit,
  }) {
    final spec = query?.call(SupabaseCollectionQuery()) ?? SupabaseCollectionQuery();
    return _client
        .from('lenora_documents')
        .stream(primaryKey: ['collection_name', 'document_id'])
        .eq('collection_name', collection)
        .map((rows) => spec
            .sortAndLimit(rows, limit)
            .map((row) => fromMap(
                  Map<String, dynamic>.from(row['data'] as Map? ?? const {}),
                  row['document_id'] as String,
                ))
            .toList());
  }

  Future<Result<List<T>>> getWhere({
    required SupabaseCollectionQuery Function(SupabaseCollectionQuery) query,
    int? limit,
  }) async {
    try {
      final spec = query(SupabaseCollectionQuery());
      final rows = await _client
          .from('lenora_documents')
          .select('data,document_id')
          .eq('collection_name', collection);
      return Result.success(spec
          .sortAndLimit(List<Map<String, dynamic>>.from(rows), limit)
          .map((row) => fromMap(
                Map<String, dynamic>.from(row['data'] as Map? ?? const {}),
                row['document_id'] as String,
              ))
          .toList());
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> delete(String id) async {
    try {
      await _client
          .from('lenora_documents')
          .delete()
          .eq('collection_name', collection)
          .eq('document_id', id);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }


  Future<Result<void>> updateFields(String id, Map<String, dynamic> fields) async {
    try {
      final current = await _client
          .from('lenora_documents')
          .select('data')
          .eq('collection_name', collection)
          .eq('document_id', id)
          .maybeSingle();
      if (current == null) return const Result.failure('The requested record was not found.');
      final data = Map<String, dynamic>.from(current['data'] as Map)..addAll(fields);
      final updated = await _client.from('lenora_documents').update({
        'data': _jsonSafe(data),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('collection_name', collection).eq('document_id', id).select('document_id').maybeSingle();
      if (updated == null) {
        return const Result.failure('The requested record could not be updated.');
      }
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> reorderSortOrder(List<String> orderedIds) async {
    try {
      for (var i = 0; i < orderedIds.length; i++) {
        final existing = await getById(orderedIds[i]);
        switch (existing) {
          case Failure(message: final message):
            return Result.failure(message);
          case Success(data: final model):
            if (model == null) {
              return Result.failure('Record ${orderedIds[i]} was not found while reordering.');
            }
            final data = model.toMap()..['sortOrder'] = i;
            final updated = await _client.from('lenora_documents').update({
              'data': _jsonSafe(data),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }).eq('collection_name', collection).eq('document_id', orderedIds[i]).select('document_id').maybeSingle();
            if (updated == null) {
              return Result.failure('Record ${orderedIds[i]} could not be reordered.');
            }
        }
      }
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  String newId() => const Uuid().v4();
}
