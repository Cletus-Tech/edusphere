/// Shared model contract for Lenora's Supabase-backed repositories.
abstract class FirestoreModel {
  String get id;
  Map<String, dynamic> toMap();
}

/// Date and JSON helpers retained under the legacy class name so existing
/// models can be migrated without changing every constructor at once.
class FirestoreConvert {
  FirestoreConvert._();

  static DateTime dateTime(dynamic value, {DateTime? fallback}) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? fallback ?? DateTime.now();
    if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);
    return fallback ?? DateTime.now();
  }

  static DateTime? dateTimeOrNull(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);
    return null;
  }

  static List<String> stringList(dynamic value) {
    if (value is List) return value.map((e) => e.toString()).toList();
    return const [];
  }

  static String toTimestamp(DateTime value) => value.toUtc().toIso8601String();

  static Map<String, dynamic> map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return const {};
  }
}
