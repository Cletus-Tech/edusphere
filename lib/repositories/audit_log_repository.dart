import '../core/constants/app_constants.dart';
import '../core/enums/audit_action_type.dart';
import '../core/utils/result.dart';
import '../models/audit_log_model.dart';
import 'base_repository.dart';

/// One cursor-paginated page of audit entries. The cursor is the last
/// returned log id, so equal timestamps cannot cause records to be skipped.
class AuditLogPage {
  final List<AuditLogModel> logs;
  final String? lastDocument;
  final bool hasMore;

  const AuditLogPage({required this.logs, required this.lastDocument, required this.hasMore});

  static const empty = AuditLogPage(logs: [], lastDocument: null, hasMore: false);
}

class AuditActor {
  final String uid;
  final String name;
  const AuditActor({required this.uid, required this.name});
}

/// Supabase-backed, append-only audit-log repository.
class AuditLogRepository extends BaseRepository<AuditLogModel> {
  AuditLogRepository() : super(AppConstants.auditLogsCollection);

  @override
  AuditLogModel fromMap(Map<String, dynamic> map, String id) => AuditLogModel.fromMap(map, id);

  Future<Result<void>> record(AuditLogModel log) => save(log);

  Future<Result<AuditLogPage>> fetchPage({
    int pageSize = 30,
    String? startAfter,
    String? userId,
    AuditActionType? actionType,
    String? module,
    String? targetId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final result = await getWhere(
      query: (q) {
        var query = q;
        if (userId != null && userId.isNotEmpty) query = query.where('userId', isEqualTo: userId);
        if (actionType != null) query = query.where('actionType', isEqualTo: actionType.id);
        if (module != null && module.isNotEmpty) query = query.where('module', isEqualTo: module);
        if (targetId != null && targetId.isNotEmpty) query = query.where('targetId', isEqualTo: targetId);
        if (dateFrom != null) query = query.where('createdAt', isGreaterThanOrEqualTo: dateFrom);
        if (dateTo != null) query = query.where('createdAt', isLessThanOrEqualTo: dateTo);
        return query.orderBy('createdAt', descending: true);
      },
    );
    if (result case Failure(message: final message)) return Result.failure(message);

    final all = (result as Success<List<AuditLogModel>>).data;
    var offset = 0;
    if (startAfter != null) {
      final cursorIndex = all.indexWhere((entry) => entry.logId == startAfter);
      offset = cursorIndex < 0 ? 0 : cursorIndex + 1;
    }
    final page = all.skip(offset).take(pageSize + 1).toList();
    final hasMore = page.length > pageSize;
    final logs = hasMore ? page.take(pageSize).toList() : page;
    return Result.success(AuditLogPage(
      logs: logs,
      lastDocument: logs.isEmpty ? startAfter : logs.last.logId,
      hasMore: hasMore,
    ));
  }

  Future<Result<List<AuditActor>>> fetchRecentActors({int scanLimit = 200}) async {
    final result = await getWhere(
      query: (q) => q.orderBy('createdAt', descending: true),
      limit: scanLimit,
    );
    if (result case Failure(message: final message)) return Result.failure(message);
    final seen = <String>{};
    final actors = <AuditActor>[];
    for (final log in (result as Success<List<AuditLogModel>>).data) {
      if (log.userId.isEmpty || !seen.add(log.userId)) continue;
      actors.add(AuditActor(uid: log.userId, name: log.userName.isEmpty ? log.userId : log.userName));
    }
    return Result.success(actors);
  }
}
