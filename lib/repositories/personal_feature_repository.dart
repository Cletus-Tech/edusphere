import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/result.dart';
import '../core/errors/app_exception.dart';
import '../models/personal_feature_models.dart';

class PersonalFeatureRepository {
  final SupabaseClient _client = Supabase.instance.client;
  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in before accessing personal features.');
    return uid;
  }

  Stream<List<PersonalNote>> watchNotes() => _client
      .from('lenora_notes')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid)
      .order('updated_at', ascending: false)
      .map((rows) => rows.map(PersonalNote.fromMap).toList());

  Future<Result<PersonalNote>> createNote({
    required String title,
    required String body,
  }) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final row = await _client.from('lenora_notes').insert({
        'id': const Uuid().v4(),
        'user_id': _uid,
        'title': title.trim(),
        'body': body,
        'created_at': now,
        'updated_at': now,
      }).select().single();
      return Result.success(PersonalNote.fromMap(row));
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> updateNote(PersonalNote note) async {
    try {
      await _client.from('lenora_notes').update({
        'title': note.title.trim(),
        'body': note.body,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', note.id).eq('user_id', _uid);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> deleteNote(String noteId) async {
    try {
      await _client
          .from('lenora_notes')
          .delete()
          .eq('id', noteId)
          .eq('user_id', _uid);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Stream<List<SavedDownload>> watchDownloads() => _client
      .from('lenora_downloads')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid)
      .order('created_at', ascending: false)
      .map((rows) => rows.map(SavedDownload.fromMap).toList());

  Future<Result<void>> recordDownload({
    required String title,
    required String fileType,
    String? storagePath,
    String? downloadUrl,
  }) async {
    try {
      await _client.from('lenora_downloads').upsert({
        'id': '${_uid}_${const Uuid().v4()}',
        'user_id': _uid,
        'title': title,
        'file_type': fileType,
        'storage_path': storagePath,
        'download_url': downloadUrl,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Stream<List<UserCertificate>> watchCertificates() => _client
      .from('lenora_certificates')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid)
      .order('issued_at', ascending: false)
      .map((rows) => rows.map(UserCertificate.fromMap).toList());

  Future<Result<void>> submitSupportRequest({
    required String subject,
    required String message,
  }) async {
    try {
      await _client.from('lenora_support_requests').insert({
        'id': const Uuid().v4(),
        'user_id': _uid,
        'subject': subject.trim(),
        'message': message.trim(),
        'status': 'open',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }
}
