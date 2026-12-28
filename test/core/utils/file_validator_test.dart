import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lenora/core/utils/file_validator.dart';
import 'package:lenora/core/utils/result.dart';
import 'package:lenora/models/app_settings_models.dart';

void main() {
  const settings = UploadSettingsModel(
    maxFileSizeMb: 1,
    allowedExtensions: ['pdf'],
  );

  group('FileValidator', () {
    test('rejects empty byte buffers', () {
      final result = FileValidator.validate(Uint8List(0), 'notes.pdf', settings);

      expect(result, isA<Failure<void>>());
    });

    test('rejects files above the configured size limit', () {
      final result = FileValidator.validate(
        Uint8List(settings.maxFileSizeBytes + 1),
        'notes.pdf',
        settings,
      );

      expect(result, isA<Failure<void>>());
    });

    test('rejects extensions that are not configured', () {
      final result = FileValidator.validate(
        Uint8List.fromList([1]),
        'notes.exe',
        settings,
      );

      expect(result, isA<Failure<void>>());
    });

    test('accepts allowed bytes and hashes their contents', () {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final result = FileValidator.validate(bytes, 'notes.PDF', settings);

      expect(result, isA<Success<void>>());
      expect(FileValidator.hashOf(bytes), FileValidator.hashOf(Uint8List.fromList([1, 2, 3])));
      expect(FileValidator.mimeTypeOf('notes.pdf'), 'application/pdf');
    });
  });
}
