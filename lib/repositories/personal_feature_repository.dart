import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/result.dart';
import '../core/errors/app_exception.dart';
import '../models/personal_feature_models.dart';

/// Personal features share the existing RLS-protected lenora_documents
/// store. The previous implementation called four lenora_* REST tables
/// that are not provisioned in this project, causing 404 responses.
class PersonalFeatureRepository {
  final SupabaseClient _client = Supabase.instance.client;
  static const _notes = 'personal_notes';
  static const _downloads = 'personal_downloads';
  static const _certificates = 'certificates';
  static const _supportRequests = 'support_requests';

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in before accessing personal features.');
    return uid;
  }

  Stream<List<PersonalNote>> watchNotes() => _client
      .from('lenora_documents')
      .stream(primaryKey: ['collection_name', 'document_id'])
      .eq('collection_name', _notes)
      .eq('owner_id', _uid)
      .order('updated_at', ascending: false)
      .map((rows) => rows.map((row) {
            final data = Map<String, dynamic>.from(row['data'] as Map? ?? const {});
            data['id'] = row['document_id'];
            return PersonalNote.fromMap(data);
          }).toList());

  Future<Result<PersonalNote>> createNote({
    required String title,
    required String body,
  }) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final id = const Uuid().v4();
      await _upsertDocument(_notes, id, {
        'title': title.trim(),
        'body': body,
        'created_at': now,
        'updated_at': now,
      });
      return Result.success(PersonalNote(
        id: id,
        title: title.trim(),
        body: body,
        createdAt: DateTime.parse(now),
        updatedAt: DateTime.parse(now),
      ));
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> updateNote(PersonalNote note) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _updateDocument(_notes, note.id, {
        'title': note.title.trim(),
        'body': note.body,
        'created_at': note.createdAt.toUtc().toIso8601String(),
        'updated_at': now,
      });
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<Result<void>> deleteNote(String noteId) async {
    try {
      await _deleteDocument(_notes, noteId);
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Stream<List<SavedDownload>> watchDownloads() => _client
      .from('lenora_documents')
      .stream(primaryKey: ['collection_name', 'document_id'])
      .eq('collection_name', _downloads)
      .eq('owner_id', _uid)
      .order('created_at', ascending: false)
      .map((rows) => rows.map((row) {
            final data = Map<String, dynamic>.from(row['data'] as Map? ?? const {});
            data['id'] = row['document_id'];
            return SavedDownload.fromMap(data);
          }).toList());

  Future<Result<void>> recordDownload({
    required String title,
    required String fileType,
    String? storagePath,
    String? downloadUrl,
  }) async {
    try {
      final id = const Uuid().v4();
      await _upsertDocument(_downloads, id, {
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
      .from('lenora_documents')
      .stream(primaryKey: ['collection_name', 'document_id'])
      .eq('collection_name', _certificates)
      .eq('owner_id', _uid)
      .order('created_at', ascending: false)
      .map((rows) => rows.map((row) {
            final data = Map<String, dynamic>.from(row['data'] as Map? ?? const {});
            data['id'] = row['document_id'];
            data['issued_at'] ??= data['created_at'];
            return UserCertificate.fromMap(data);
          }).toList());

  Future<Result<void>> submitSupportRequest({
    required String subject,
    required String message,
  }) async {
    try {
      final id = const Uuid().v4();
      final now = DateTime.now().toUtc().toIso8601String();
      await _upsertDocument(_supportRequests, id, {
        'subject': subject.trim(),
        'message': message.trim(),
        'status': 'open',
        'created_at': now,
      });
      return const Result.success(null);
    } catch (e) {
      return resultFailureFrom(e);
    }
  }

  Future<void> _upsertDocument(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    final uid = _uid;
    await _client.from('lenora_documents').upsert({
      'collection_name': collection,
      'document_id': id,
      'owner_id': uid,
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'collection_name,document_id');
  }

  Future<void> _updateDocument(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    await _client.from('lenora_documents').update({
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('collection_name', collection).eq('document_id', id).eq('owner_id', _uid);
  }

  Future<void> _deleteDocument(String collection, String id) async {
    await _client.from('lenora_documents').delete()
        .eq('collection_name', collection)
        .eq('document_id', id)
        .eq('owner_id', _uid);
  }
}
