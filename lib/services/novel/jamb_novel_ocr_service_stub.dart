import 'dart:typed_data';

class JambNovelOcrService {
  static bool get isSupported => false;

  static Future<String> extractPdf(
    Uint8List bytes, {
    required void Function(int page, int total) onPage,
  }) async {
    throw UnsupportedError('Offline OCR is not available on this platform.');
  }
}
