import 'package:equatable/equatable.dart';

class PersonalNote extends Equatable {
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PersonalNote({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PersonalNote.fromMap(Map<String, dynamic> row) => PersonalNote(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        body: row['body'] as String? ?? '',
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );

  PersonalNote copyWith({String? title, String? body, DateTime? updatedAt}) =>
      PersonalNote(
        id: id,
        title: title ?? this.title,
        body: body ?? this.body,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  List<Object?> get props => [id, title, body, createdAt, updatedAt];
}

class SavedDownload extends Equatable {
  final String id;
  final String title;
  final String fileType;
  final String? storagePath;
  final String? downloadUrl;
  final DateTime createdAt;

  const SavedDownload({
    required this.id,
    required this.title,
    required this.fileType,
    this.storagePath,
    this.downloadUrl,
    required this.createdAt,
  });

  factory SavedDownload.fromMap(Map<String, dynamic> row) => SavedDownload(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        fileType: row['file_type'] as String? ?? '',
        storagePath: row['storage_path'] as String?,
        downloadUrl: row['download_url'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
      );

  @override
  List<Object?> get props =>
      [id, title, fileType, storagePath, downloadUrl, createdAt];
}

class UserCertificate extends Equatable {
  final String id;
  final String title;
  final String? issuer;
  final String? verificationCode;
  final String? downloadUrl;
  final DateTime issuedAt;

  const UserCertificate({
    required this.id,
    required this.title,
    this.issuer,
    this.verificationCode,
    this.downloadUrl,
    required this.issuedAt,
  });

  factory UserCertificate.fromMap(Map<String, dynamic> row) => UserCertificate(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        issuer: row['issuer'] as String?,
        verificationCode: row['verification_code'] as String?,
        downloadUrl: row['download_url'] as String?,
        issuedAt: DateTime.parse(row['issued_at'] as String),
      );

  @override
  List<Object?> get props =>
      [id, title, issuer, verificationCode, downloadUrl, issuedAt];
}
