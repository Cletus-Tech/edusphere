import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Removes a near-uniform background connected to the image edges.
/// This is intended for logos on plain white/light or solid-colour canvases.
/// Interior regions are preserved, so white details inside a logo are retained.
class LogoBackgroundRemover {
  LogoBackgroundRemover._();

  static Uint8List removeFlatBackground(Uint8List source) {
    final decoded = img.decodeImage(source);
    if (decoded == null || decoded.width < 2 || decoded.height < 2) {
      return source;
    }

    final image = img.bakeOrientation(decoded);
    final width = image.width;
    final height = image.height;
    final corners = [
      image.getPixel(0, 0),
      image.getPixel(width - 1, 0),
      image.getPixel(0, height - 1),
      image.getPixel(width - 1, height - 1),
    ];
    final bgR = corners.map((p) => p.r.toInt()).reduce((a, b) => a + b) ~/ 4;
    final bgG = corners.map((p) => p.g.toInt()).reduce((a, b) => a + b) ~/ 4;
    final bgB = corners.map((p) => p.b.toInt()).reduce((a, b) => a + b) ~/ 4;

    const toleranceSquared = 58 * 58;
    final visited = List<bool>.filled(width * height, false);
    final queue = <int>[];

    bool matchesBackground(int x, int y) {
      final pixel = image.getPixel(x, y);
      final dr = pixel.r.toInt() - bgR;
      final dg = pixel.g.toInt() - bgG;
      final db = pixel.b.toInt() - bgB;
      return dr * dr + dg * dg + db * db <= toleranceSquared;
    }

    void enqueue(int x, int y) {
      if (x < 0 || y < 0 || x >= width || y >= height) return;
      final index = y * width + x;
      if (visited[index] || !matchesBackground(x, y)) return;
      visited[index] = true;
      queue.add(index);
    }

    for (var x = 0; x < width; x++) {
      enqueue(x, 0);
      enqueue(x, height - 1);
    }
    for (var y = 0; y < height; y++) {
      enqueue(0, y);
      enqueue(width - 1, y);
    }

    var cursor = 0;
    while (cursor < queue.length) {
      final index = queue[cursor++];
      final x = index % width;
      final y = index ~/ width;
      final pixel = image.getPixel(x, y);
      image.setPixelRgba(x, y, pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt(), 0);
      enqueue(x - 1, y);
      enqueue(x + 1, y);
      enqueue(x, y - 1);
      enqueue(x, y + 1);
    }

    return Uint8List.fromList(img.encodePng(image));
  }
}
