import 'dart:typed_data';

/// Platform fallback: face detection is intentionally unavailable where
/// the native ML Kit camera-image bridge is not supported.
class GigaticFaceDetector {
  bool get isSupported => false;

  Future<int> detectPng(Uint8List pngBytes) async {
    throw UnsupportedError('Face verification is not supported on this platform.');
  }

  Future<void> close() async {}
}
