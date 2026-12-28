import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

/// Uses ML Kit on a PNG snapshot of the same LiveKit preview shown to the
/// candidate. Snapshots are written only to the app temp directory and
/// deleted immediately after analysis; no frame is uploaded or retained.
class GigaticFaceDetector {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableTracking: true,
      minFaceSize: 0.10,
    ),
  );

  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  Future<int> detectPng(Uint8List pngBytes) async {
    if (!isSupported) {
      throw UnsupportedError('Face verification is supported on Android and iOS only.');
    }
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/lenora_gigatic_face_check.png');
    try {
      await file.writeAsBytes(pngBytes, flush: true);
      final faces = await _detector.processImage(InputImage.fromFilePath(file.path));
      return faces.length;
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> close() => _detector.close();
}
