import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

class JambNovelOcrService {
  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static Future<String> extractPdf(
    Uint8List bytes, {
    required void Function(int page, int total) onPage,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('Offline OCR is available in the Lenora Android and iOS apps.');
    }

    final document = await pdfx.PdfDocument.openData(bytes);
    final tempRoot = await getTemporaryDirectory();
    final workDir = await tempRoot.createTemp('lenora_novel_ocr_');
    final output = StringBuffer();
    try {
      final total = document.pagesCount;
      for (var number = 1; number <= total; number++) {
        onPage(number, total);
        final page = await document.getPage(number);
        try {
          final rendered = await page.render(
            width: (page.width * 2.2).round(),
            height: (page.height * 2.2).round(),
            format: pdfx.PdfPageImageFormat.png,
          );
          if (rendered == null || rendered.bytes.isEmpty) {
            output.writeln();
            continue;
          }
          final imageFile = File('${workDir.path}/page_${number.toString().padLeft(5, '0')}.png');
          await imageFile.writeAsBytes(rendered.bytes, flush: true);
          final text = await TesseractOcr.extractText(
            imageFile.path,
            config: OCRConfig(
              language: 'eng',
              engine: OCREngine.tesseract,
              options: const {'preserve_interword_spaces': '1'},
            ),
          );
          output.writeln(text);
          await imageFile.delete();
        } finally {
          await page.close();
        }
      }
      return output.toString();
    } finally {
      await document.close();
      if (await workDir.exists()) await workDir.delete(recursive: true);
    }
  }
}
