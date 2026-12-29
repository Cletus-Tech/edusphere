import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/enums/user_role.dart';
import '../core/utils/result.dart';
import '../core/errors/app_exception.dart';
import '../models/user_model.dart';
import '../services/audit/audit_log_service.dart';

/// Maps Lenora's user model onto the existing Supabase public.profiles table.
class UserRepository {
  UserRepository();

  static final Map<String, UserModel> _preloadedUsers = {};

  static UserModel? cachedUser(String uid) => _preloadedUsers[uid];

  /// Warm the signed-in profile while the splash is visible. This cache is
  /// only an in-memory model, never credentials or authentication secrets.
  Future<void> preloadUser(String uid) async {
    await getById(uid);
  }

  final SupabaseClient _client = Supabase.instance.client;

  UserRole _fromDatabaseRole(String value) => switch (value) {
        'super_admin' => UserRole.superAdmin,
        'instructor' => UserRole.lecturer,
        'creator' => UserRole.contentCreator,
        _ => UserRole.fromId(value),
      };

  String _toDatabaseRole(UserRole value) => switch (value) {
        UserRole.superAdmin => 'super_admin',
        UserRole.institutionAdmin => 'moderator',
        UserRole.lecturer || UserRole.teacher => 'instructor',
        UserRole.contentCreator => 'creator',
        UserRole.parent || UserRole.guest => 'student',
        _ => value.id,
      };

  UserModel fromMap(Map<String, dynamic> row, String id) => UserModel.fromMap({
        'fullName': row['full_name'],
        'email': row['email'],
        'photoUrl': row['avatar_url'],
        'school': row['school'],
        'course': row['course'],
        'createdAt': row['created_at'],
        'roles': row['roles'] is List && (row['roles'] as List).isNotEmpty
            ? (row['roles'] as List).map((role) => _fromDatabaseRole(role.toString()).id).toList()
            : [_fromDatabaseRole((row['role'] ?? 'student').toString()).id],
        'institutionId': row['institution_id'],
        'facultyId': row['faculty_id'],
        'departmentId': row['department_id'],
        'levelId': row['level_id'],
        'institutionType': row['institution_type'],
        'semesterId': row['semester_id'],
        'programme': row['programme'],
        'educationStage': row['education_stage'],
        'examTrack': row['exam_track'],
        'isPremium': row['is_premium'],
        'preferences': row['preferences'],
        'notificationSettings': row['notification_settings'],
        'isVerified': row['is_verified'],
        'isSuspended': row['is_suspended'],
        'updatedAt': row['updated_at'],
      }, id);

  Map<String, dynamic> _toRow(UserModel user) => {
        'id': user.uid,
        'full_name': user.fullName,
        'email': user.email,
        'avatar_url': user.photoUrl,
        'school': user.school,
        'course': user.course,
        'role': _toDatabaseRole(user.roles.isEmpty ? UserRole.student : user.roles.first),
        'roles': user.roles.map((role) => role.id).toList(),
        'institution_id': user.institutionId,
        'faculty_id': user.facultyId,
        'department_id': user.departmentId,
        'level_id': user.levelId,
        'institution_type': user.institutionType,
        'semester_id': user.semesterId,
        'programme': user.programme,
        'education_stage': user.educationStage,
        'exam_track': user.examTrack,
        'is_premium': user.isPremium,
        'preferences': user.preferences,
        'notification_settings': user.notificationSettings,
        'is_verified': user.isVerified,
        'is_suspended': user.isSuspended,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  /// Streams all profiles visible to the signed-in administrator.
  /// Supabase Row Level Security remains the authority for which rows can
  /// be read; this method does not bypass profile access policies.
  Stream<List<UserModel>> watchAllUsers() => _client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .map((rows) {
        final users = rows
            .map((row) => fromMap(row, row['id'].toString()))
            .toList()
          ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
        for (final user in users) {
          _preloadedUsers[user.uid] = user;
        }
        return users;
      });

  Stream<UserModel?> watchUser(String uid) => _client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .eq('id', uid)
      .map((rows) {
        if (rows.isEmpty) {
          _preloadedUsers.remove(uid);
          return null;
        }
        final user = fromMap(rows.first, uid);
        _preloadedUsers[uid] = user;
        return user;
      });

  Future<Result<UserModel?>> getById(String uid) async {
    try {
      final row = await _client.from('profiles').select().eq('id', uid).maybeSingle();
      final user = row == null ? null : fromMap(row, uid);
      if (user == null) {
        _preloadedUsers.remove(uid);
      } else {
        _preloadedUsers[uid] = user;
      }
      return Result.success(user);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  /// Updates only academic-profile fields. Never resubmits role, premium,
  /// verification, suspension, or identity columns from the client. The
  /// database protects those privileged fields with a profile trigger.
  Future<Result<void>> saveAcademicProfile(UserModel user) async {
    try {
      final updated = await _client
          .from('profiles')
          .update({
            'education_stage': user.educationStage,
            'exam_track': user.examTrack,
            'institution_id': user.institutionId,
            'faculty_id': user.facultyId,
            'department_id': user.departmentId,
            'level_id': user.levelId,
            'institution_type': user.institutionType,
            'semester_id': user.semesterId,
            'programme': user.programme,
            'preferences': user.preferences,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', user.uid)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        return const Result.failure(
          'Your academic profile was not saved. Your account may not have permission to update this profile.',
        );
      }
      return const Result.success(null);
    } on PostgrestException catch (e) {
      return Result.failure('Academic profile save failed: ${e.message}');
    } catch (e) {
      return Result.failure('Academic profile save failed: ${e.toString()}');
    }
  }

  Future<Result<void>> save(UserModel user) async {
    try {
      final updated = await _client
          .from('profiles')
          .update(_toRow(user))
          .eq('id', user.uid)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        return const Result.failure(
          'Your profile could not be saved. Please sign in again or contact the administrator if this continues.',
        );
      }
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> updatePersonalInfo({
    required String uid,
    required String fullName,
    String? avatarUrl,
  }) async {
    try {
      final updates = <String, dynamic>{
        'full_name': fullName.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
      final updated = await _client
          .from('profiles')
          .update(updates)
          .eq('id', uid)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        return const Result.failure(
          'Your profile was not updated. Check your connection and try again.',
        );
      }
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  /// Restores only user-customizable preferences to Lenora defaults.
  /// Identity, academic records, roles, premium status and account state are preserved.
  Future<Result<void>> resetUserPreferences(String uid) async {
    try {
      await _client.from('profiles').update({
        'preferences': <String, dynamic>{},
        'notification_settings': <String, dynamic>{'push': false, 'email': true},
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> updateNotificationSettings({
    required String uid,
    required Map<String, dynamic> notificationSettings,
  }) async {
    try {
      await _client.from('profiles').update({
        'notification_settings': notificationSettings,
      }).eq('id', uid);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> setPremium(UserModel user, bool enabled) async {
    try {
      await _client.from('profiles').update({
        'is_premium': enabled,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', user.uid);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> replaceRoles(UserModel user, Set<UserRole> newRoles) async {
    final result = await save(user.copyWith(roles: newRoles));
    if (result.isSuccess) {
      AuditLogService.instance.logRoleChanged(
        targetUid: user.uid,
        targetName: user.fullName,
        previousRoles: user.roles.map((r) => r.id).toList(),
        newRoles: newRoles.map((r) => r.id).toList(),
      );
    }
    return result;
  }

  Future<Result<void>> setSuspended(UserModel user, bool suspended, {String? reason}) async {
    final result = await save(user.copyWith(isSuspended: suspended));
    if (result.isSuccess) {
      if (suspended) {
        AuditLogService.instance.logUserSuspended(targetUid: user.uid, targetName: user.fullName, reason: reason);
      } else {
        AuditLogService.instance.logUserRestored(targetUid: user.uid, targetName: user.fullName);
      }
    }
    return result;
  }
}
