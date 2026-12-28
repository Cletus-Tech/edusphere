import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/result.dart';
import '../../core/utils/file_validator.dart';
import '../../models/app_settings_models.dart';
import '../../repositories/settings_repository.dart';

/// Supabase Storage adapter used by repositories and the upload engine.
///
/// Existing Lenora storage paths are retained at call sites and mapped to
/// the buckets already provisioned in the connected Supabase project.
class StorageService {
  final SupabaseClient _client = Supabase.instance.client;

  ({String bucket, String path}) _destination(String legacyPath) {
    final parts = legacyPath.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) throw ArgumentError.value(legacyPath, 'path', 'Storage path is empty');
    if (parts.any((part) => part == '.' || part == '..' || part.contains('\\'))) {
      throw ArgumentError.value(legacyPath, 'path', 'Storage path contains an invalid segment');
    }

    if (parts.first == 'users' && parts.length >= 2) {
      final uid = parts[1];
      final tail = parts.length > 2 ? parts.sublist(2).join('/') : 'file';
      final bucket = tail.startsWith('documents/') ? 'submissions' : 'profile-avatars';
      return (bucket: bucket, path: '$uid/$tail');
    }
    if (parts.first == 'avatars' && parts.length >= 2) {
      final filename = parts[1];
      final uid = filename.replaceFirst(RegExp(r'\\.(jpg|jpeg|png|webp)$', caseSensitive: false), '');
      return (bucket: 'profile-avatars', path: '$uid/$filename');
    }
    if (parts.first == 'community' && parts.length >= 3) {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) throw StateError('Sign in before uploading community media.');
      return (bucket: 'community-media', path: '$uid/${parts.sublist(1).join('/')}');
    }
    if (parts.first == 'marketplace' && parts.length >= 3) {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) throw StateError('Sign in before uploading marketplace images.');
      return (bucket: 'marketplace-listing-images', path: '$uid/${parts.sublist(1).join('/')}');
    }
    if (parts.first == 'downloads' && parts.length >= 3) {
      return (bucket: 'submissions', path: '${parts[1]}/downloads/${parts.sublist(2).join('/')}');
    }
    if (parts.first == 'banners') {
      return (bucket: 'billboard-media', path: parts.join('/'));
    }
    if (parts.first == 'creator_profile') {
      return (bucket: 'creatorverse-media', path: parts.join('/'));
    }
    return (bucket: 'academic-resources', path: parts.join('/'));
  }

  Future<Result<String>> uploadFile({
    required String path,
    required Uint8List bytes,
    required String fileName,
    UploadSettingsModel? settings,
    void Function(double progress)? onProgress,
  }) async {
    try {
      if (fileName.trim().isEmpty ||
          fileName.contains('/') ||
          fileName.contains('\\') ||
          fileName.contains('\u0000')) {
        return const Result.failure('The selected file has an invalid name.');
      }
      final uploadSettings = settings ?? await AppSettingsRepository().watchUploadSettings().first;
      final validation = FileValidator.validate(bytes, fileName, uploadSettings);
      if (validation case Failure(message: final message)) return Result.failure(message);
      final destination = _destination(path);
      final contentType = _contentType(fileName);
      onProgress?.call(0);
      await _client.storage.from(destination.bucket).uploadBinary(
            destination.path,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: true),
          );
      onProgress?.call(1);
      final bucket = _client.storage.from(destination.bucket);
      final url = destination.bucket == 'academic-resources' ||
              destination.bucket == 'submissions'
          ? bucket.createSignedUrl(destination.path, 60 * 60 * 24 * 365)
          : Future<String>.value(bucket.getPublicUrl(destination.path));
      return Result.success(await url);
    } catch (e) {
      return Result.failure(e.toString());
    }
  }

  Future<Result<void>> deleteFile(String path) async {
    try {
      final destination = _destination(path);
      await _client.storage.from(destination.bucket).remove([destination.path]);
      return const Result.success(null);
    } catch (e) {
      return Result.failure(e.toString());
    }
  }

  Future<void> deleteByUrl(String url) async {
    final uri = Uri.parse(url);
    final segments = uri.pathSegments;
    final markerIndex = segments.indexWhere((part) => part == 'public' || part == 'sign');
    if (markerIndex < 0 || markerIndex + 2 >= segments.length) {
      throw FormatException('The URL is not a Supabase Storage object URL.');
    }
    final bucket = segments[markerIndex + 1];
    final path = segments.skip(markerIndex + 2).join('/');
    await _client.storage.from(bucket).remove([Uri.decodeComponent(path)]);
  }

  String _contentType(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'mp4' => 'video/mp4',
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      'mp3' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'wav' => 'audio/wav',
      'ogg' => 'audio/ogg',
      'flac' => 'audio/flac',
      'pdf' => 'application/pdf',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'ppt' => 'application/vnd.ms-powerpoint',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'txt' => 'text/plain',
      _ => 'application/octet-stream',
    };
  }
}
