import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/engagement_models.dart';
import 'base_repository.dart';

/// Supabase-backed notification history for Lenora. The table has RLS so
/// users can only read their own notifications and can only update read_at.
class NotificationRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Stream<List<NotificationModel>> watchByUser(String uid, {int limit = 50}) =>
      _client
          .from('lenora_notifications')
          .stream(primaryKey: ['id'])
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(limit)
          .map((rows) => rows
              .map((row) => NotificationModel.fromMap(row, row['id'] as String))
              .toList());

  Future<void> markRead(String notificationId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client
        .from('lenora_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId)
        .eq('user_id', uid);
  }

  Future<void> markAllRead() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client
        .from('lenora_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', uid)
        .isFilter('read_at', null);
  }
}

class BadgeRepository extends BaseRepository<BadgeModel> {
  BadgeRepository() : super(AppConstants.badgesCollection);

  @override
  BadgeModel fromMap(Map<String, dynamic> map, String id) => BadgeModel.fromMap(map, id);
}

class AchievementRepository extends BaseRepository<AchievementModel> {
  AchievementRepository() : super(AppConstants.achievementsCollection);

  @override
  AchievementModel fromMap(Map<String, dynamic> map, String id) => AchievementModel.fromMap(map, id);

  Stream<List<AchievementModel>> watchByUser(String uid) {
    return streamCollection(query: (q) => q.where('uid', isEqualTo: uid));
  }

  Future<void> award(String uid, String badgeId) async {
    await save(AchievementModel(
      achievementId: '${uid}_$badgeId',
      uid: uid,
      badgeId: badgeId,
      earnedAt: DateTime.now(),
    ));
  }
}

class LeaderboardRepository extends BaseRepository<LeaderboardEntryModel> {
  LeaderboardRepository() : super(AppConstants.leaderboardCollection);

  @override
  LeaderboardEntryModel fromMap(Map<String, dynamic> map, String id) =>
      LeaderboardEntryModel.fromMap(map, id);

  Stream<List<LeaderboardEntryModel>> watchTop({String? institutionId, int limit = 50}) {
    return streamCollection(
      query: (q) {
        var ref = q.orderBy('points', descending: true);
        if (institutionId != null) {
          ref = ref.where('institutionId', isEqualTo: institutionId);
        }
        return ref;
      },
      limit: limit,
    );
  }
}
