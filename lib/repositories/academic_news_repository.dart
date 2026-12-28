import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/academic_news_model.dart';

/// Reads published updates for the signed-in student's education stage and
/// institution. Institution-only announcements stay inside that institution.
bool _isMySchoolPromotion(AcademicNewsModel item) {
  final source = (item.sourceName ?? '').toLowerCase();
  if (!source.contains('myschool')) return false;
  final text = (item.title + ' ' + item.summary).toLowerCase();
  final namesMySchool = RegExp(r'\bmyschool(?:\.ng)?\b|\bmy school(?:\.ng)?\b').hasMatch(text);
  final promotionalLanguage = RegExp(
    r'\b(download|install|join|sign\s?up|subscribe|register\s+(on|with|for)|visit\s+(our|the)|try\s+(our|the)|launch(es|ed)?|introducing|new\s+(app|platform|website)|our\s+(app|platform|website|services)|platform\s+offers|app\s+offers|use\s+myschool)\b',
  ).hasMatch(text);
  final titleIsBrandPromotion = RegExp(
    r'^\s*myschool(?:\.ng)?\s+(app|website|platform|service|services|now|introduces|launches|announces)\b',
  ).hasMatch(item.title.toLowerCase());
  return (namesMySchool && promotionalLanguage) || titleIsBrandPromotion;
}

class AcademicNewsRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Stream<List<AcademicNewsModel>> watchPublishedNews({
    String? audience,
    int limit = 20,
  }) {
    final userId = _client.auth.currentUser?.id;
    final Future<Map<String, dynamic>?> profileFuture = userId == null
        ? Future<Map<String, dynamic>?>.value(null)
        : _client
            .from('profiles')
            .select('institution_id')
            .eq('id', userId)
            .maybeSingle();

    return Stream.fromFuture(profileFuture).asyncExpand((profile) {
      final institutionId = profile?['institution_id']?.toString();
      return _client
          .from('academic_news')
          .stream(primaryKey: ['id'])
          .eq('published', true)
          .order('published_at', ascending: false)
          .map((rows) {
        final items = rows
            .map(AcademicNewsModel.fromMap)
            .where((item) {
              final audienceMatches = item.audience == 'all' ||
                  audience == null ||
                  item.audience == audience;
              final institutionMatches = audience == null ||
                  item.institutionId == null ||
                  (institutionId != null &&
                      item.institutionId == institutionId);
              return audienceMatches && institutionMatches && !_isMySchoolPromotion(item);
            })
            .toList()
          ..sort((a, b) {
            if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
            return (b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
              a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
            );
          });
        return items.take(limit).toList();
      });
    });
  }
}
