import '../../core/constants/app_constants.dart';
import '../../core/enums/audit_action_type.dart';
import '../../core/enums/content_type.dart';
import '../../core/enums/learning_material_type.dart';
import '../../core/enums/material_publication_status.dart';
import '../../core/utils/result.dart';
import '../../models/learning_content_model.dart';
import '../../models/learning_material_model.dart';
import '../../repositories/learning_material_repository.dart';
import '../../repositories/learning_repository.dart';
import '../audit/audit_log_service.dart';

class MigrationReport {
  final int migrated;
  final int skippedAlreadyMigrated;
  final int failed;
  final List<String> failedIds;

  const MigrationReport({
    required this.migrated,
    required this.skippedAlreadyMigrated,
    required this.failed,
    required this.failedIds,
  });

  static const empty = MigrationReport(migrated: 0, skippedAlreadyMigrated: 0, failed: 0, failedIds: []);

  String get summary =>
      '$migrated migrated, $skippedAlreadyMigrated already migrated, $failed failed'
      '${failedIds.isNotEmpty ? ' (${failedIds.join(', ')})' : ''}';
}

/// Moves legacy learning_content documents between two Supabase-backed
/// Lenora collections. Existing file URLs are preserved; no file bytes are
/// copied or re-uploaded.
class LearningContentMigrationService {
  LearningContentMigrationService._();
  static final LearningContentMigrationService instance = LearningContentMigrationService._();

  final LearningContentRepository _legacyRepository = LearningContentRepository();
  final LearningMaterialRepository _materialRepository = LearningMaterialRepository();

  LearningMaterialModel _mapToMaterial(LearningContentModel legacy) {
    return LearningMaterialModel(
      materialId: legacy.contentId,
      title: legacy.title,
      type: _mapType(legacy.type),
      thumbnailUrl: legacy.thumbnailUrl,
      authorId: legacy.uploadedBy ?? '',
      createdAt: legacy.createdAt,
      updatedAt: legacy.createdAt,
      courseId: legacy.courseId,
      fileUrl: legacy.fileUrl,
      fileSizeBytes: legacy.fileSizeBytes,
      status: legacy.isDeleted
          ? MaterialPublicationStatus.archived
          : legacy.isArchived
              ? MaterialPublicationStatus.archived
              : legacy.isPublished
                  ? MaterialPublicationStatus.published
                  : MaterialPublicationStatus.draft,
      downloadCount: legacy.downloadCount,
      isDeleted: legacy.isDeleted,
    );
  }

  LearningMaterialType _mapType(LearningContentType legacyType) => switch (legacyType) {
        LearningContentType.pdf => LearningMaterialType.pdf,
        LearningContentType.video => LearningMaterialType.video,
        LearningContentType.audio => LearningMaterialType.audio,
        LearningContentType.download => LearningMaterialType.archive,
        LearningContentType.assignment => LearningMaterialType.document,
        LearningContentType.timetable => LearningMaterialType.document,
        LearningContentType.flashcard => LearningMaterialType.richText,
        LearningContentType.note => LearningMaterialType.richText,
      };

  Future<MigrationReport> migrateAll() async {
    int migrated = 0, skipped = 0, failed = 0;
    final failedIds = <String>[];
    final operationId = AuditLogService.instance.newOperationId();

    final legacyResult = await _legacyRepository.getWhere(query: (query) => query);
    if (legacyResult case Failure()) {
      return const MigrationReport(migrated: 0, skippedAlreadyMigrated: 0, failed: 1, failedIds: ['legacy_collection']);
    }

    final legacyItems = (legacyResult as Success<List<LearningContentModel>>).data;
    for (final legacy in legacyItems) {
      try {
        final existing = await _materialRepository.getById(legacy.contentId);
        if (existing case Success(data: final material) when material != null) {
          skipped++;
          continue;
        }

        final material = _mapToMaterial(legacy);
        final saveResult = await _materialRepository.save(material);
        if (saveResult case Failure()) {
          failed++;
          failedIds.add(legacy.contentId);
          continue;
        }

        await _legacyRepository.updateFields(legacy.contentId, {
          'migratedTo': material.materialId,
          'migratedAt': DateTime.now().toUtc().toIso8601String(),
        });

        AuditLogService.instance.log(
          action: AuditActionType.create,
          module: AuditModules.learningMaterials,
          targetCollection: AppConstants.learningMaterialsCollection,
          targetId: material.materialId,
          targetTitle: material.title,
          summary: 'Migrated "${material.title}" from Learning Content',
          operationId: operationId,
        );
        migrated++;
      } catch (_) {
        failed++;
        failedIds.add(legacy.contentId);
      }
    }

    return MigrationReport(
      migrated: migrated,
      skippedAlreadyMigrated: skipped,
      failed: failed,
      failedIds: failedIds,
    );
  }
}
