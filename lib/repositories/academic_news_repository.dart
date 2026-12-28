import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/academic_news_model.dart';

/// Reads verified, published education updates. PostgreSQL RLS also enforces
/// publication windows, so expired and unverified stories are not exposed.
class AcademicNewsRepository {
  final SupabaseClient _client = Supabase.instance.client;
  Stream<List<AcademicNewsModel>> watchPublishedNews({String? audience, int limit = 20}) {
    return _client.from('academic_news').stream(primaryKey: ['id'])
      .eq('published', true).order('published_at', ascending: false).map((rows) {
        final items = rows.map(AcademicNewsModel.fromMap)
          .where((item) => item.audience == 'all' || audience == null || item.audience == audience)
          .toList()
          ..sort((a, b) {
            if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
            return (b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
          });
        return items.take(limit).toList();
      });
  }
}
