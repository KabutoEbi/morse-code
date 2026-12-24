import 'package:camera/camera.dart';

/// Measures the contrast of small regions near the center of a camera frame.
class CameraLightMeter {
  static List<double>? measure(CameraImage image) {
    if (image.planes.isEmpty || image.width <= 0 || image.height <= 0) {
      return null;
    }

    final format = image.format.group;
    final isBgra = format == ImageFormatGroup.bgra8888;
    if (!isBgra &&
        format != ImageFormatGroup.yuv420 &&
        format != ImageFormatGroup.nv21) {
      return null;
    }

    final plane = image.planes.first;
    final pixelStride = plane.bytesPerPixel ?? (isBgra ? 4 : 1);
    final rowStride = plane.bytesPerRow;
    final bytes = plane.bytes;
    final channels = isBgra ? 3 : 1;
    final rowWidth = (image.width - 1) * pixelStride + channels;
    if (pixelStride < channels ||
        rowStride < rowWidth ||
        (image.height - 1) * rowStride + rowWidth > bytes.length) {
      return null;
    }

    const tilesPerSide = 8;
    const samplesPerTile = 6;
    const gridSize = tilesPerSide * samplesPerTile;
    final center = <double>[];
    var surround = 0.0;
    for (var tileY = 0; tileY < tilesPerSide; tileY++) {
      for (var tileX = 0; tileX < tilesPerSide; tileX++) {
        var sum = 0.0;
        for (var y = 0; y < samplesPerTile; y++) {
          final sampleY = tileY * samplesPerTile + y;
          final row = (2 * sampleY + 1) * image.height ~/ (2 * gridSize);
          for (var x = 0; x < samplesPerTile; x++) {
            final sampleX = tileX * samplesPerTile + x;
            final column = (2 * sampleX + 1) * image.width ~/ (2 * gridSize);
            final offset = row * rowStride + column * pixelStride;
            sum += isBgra
                ? .0722 * bytes[offset] +
                      .7152 * bytes[offset + 1] +
                      .2126 * bytes[offset + 2]
                : bytes[offset];
          }
        }

        final luminance = sum / (samplesPerTile * samplesPerTile * 255);
        if (tileX >= 2 && tileX < 6 && tileY >= 2 && tileY < 6) {
          center.add(luminance);
        } else {
          surround += luminance;
        }
      }
    }

    final background = surround / (tilesPerSide * tilesPerSide - center.length);
    for (var i = 0; i < center.length; i++) {
      center[i] -= background;
    }
    return center;
  }
}
