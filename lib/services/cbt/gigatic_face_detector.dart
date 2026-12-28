import 'dart:typed_data';

import 'gigatic_face_detector_stub.dart'
    if (dart.library.io) 'gigatic_face_detector_mobile.dart' as platform;

/// Conditional facade keeps Flutter web builds independent from native ML Kit.
class GigaticFaceDetector {
  final platform.GigaticFaceDetector _delegate = platform.GigaticFaceDetector();

  bool get isSupported => _delegate.isSupported;

  Future<int> detectPng(Uint8List pngBytes) => _delegate.detectPng(pngBytes);

  Future<void> close() => _delegate.close();
}
