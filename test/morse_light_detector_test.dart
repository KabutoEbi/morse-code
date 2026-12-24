import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morse_code/camera_light_meter.dart';
import 'package:morse_code/morse_codec.dart';
import 'package:morse_code/morse_light_detector.dart';

const _unit = Duration(milliseconds: 240);

void main() {
  for (final format in [ImageFormatGroup.yuv420, ImageFormatGroup.bgra8888]) {
    test('decodes letter and word gaps from $format camera frames', () {
      const message = 'SOS 2026?';
      final waveform = <(bool, int)>[(false, 3)];
      final words = MorseCodec.encode(message);
      for (var w = 0; w < words.length; w++) {
        for (var c = 0; c < words[w].length; c++) {
          final pattern = words[w][c];
          for (var s = 0; s < pattern.length; s++) {
            if (s > 0) waveform.add((false, 1));
            waveform.add((true, pattern[s] == '.' ? 1 : 3));
          }
          waveform.add((false, c < words[w].length - 1 ? 3 : 7));
        }
      }

      const frameIntervals = [29, 51, 40];
      final detector = MorseLightDetector(unit: _unit);
      var milliseconds = 0;
      // Alternate overall frame brightness while a small spot carries the signal.
      // A different central tile stays brighter than the signal tile.
      for (final (on, units) in waveform) {
        for (var frame = 0; frame < units * 6; frame++) {
          final ambient = (milliseconds ~/ 320).isEven ? 35 : 135;
          final contrast = CameraLightMeter.measure(
            _TestImage(format, ambient: ambient, on: on),
          );
          expect(contrast, isNotNull);
          detector.addSample(contrast!, Duration(milliseconds: milliseconds));
          milliseconds += frameIntervals[frame % frameIntervals.length];
        }
      }
      expect(detector.decoded, message);
      expect(detector.symbols, isEmpty);
    });
  }

  test('ignores short flashes and brief dark frames within a dash', () {
    final detector = MorseLightDetector(unit: _unit);
    for (var ms = 0; ms <= 2400; ms += 30) {
      final dash = ms >= 900 && ms < 1620 && ms != 1200;
      final flash = ms == 600 || ms == 630;
      detector.addSample([dash || flash ? .15 : 0], Duration(milliseconds: ms));
    }
    expect(detector.decoded, 'T');
  });

  test('discards an interrupted pulse and calibrates after a frame gap', () {
    final detector = MorseLightDetector(unit: _unit);
    for (var ms = 0; ms <= 870; ms += 30) {
      detector.addSample([ms >= 720 ? .15 : 0], Duration(milliseconds: ms));
    }
    expect(detector.signalOn, isTrue);

    detector.addSample([.3], const Duration(milliseconds: 1200));
    expect(detector.ready, isFalse);
    expect(detector.signalOn, isFalse);
    for (var ms = 1230; ms <= 2370; ms += 30) {
      final dot = ms >= 1800 && ms < 2040;
      detector.addSample([dot ? .45 : .3], Duration(milliseconds: ms));
    }
    detector.finish();
    expect(detector.decoded, 'E');
    expect(detector.symbols, isEmpty);
  });
}

class _TestImage extends Fake implements CameraImage {
  _TestImage(ImageFormatGroup group, {required int ambient, required bool on})
    : format = _TestFormat(group),
      planes = [_TestPlane(group, ambient: ambient, on: on)];

  static const size = 96;

  @override
  int get width => size;

  @override
  int get height => size;

  @override
  final ImageFormat format;

  @override
  final List<Plane> planes;
}

class _TestFormat extends Fake implements ImageFormat {
  _TestFormat(this.group);

  @override
  final ImageFormatGroup group;
}

class _TestPlane extends Fake implements Plane {
  _TestPlane(ImageFormatGroup format, {required int ambient, required bool on})
    : bytesPerPixel = format == ImageFormatGroup.bgra8888 ? null : 2 {
    final stride = bytesPerPixel ?? 4;
    bytesPerRow = _TestImage.size * stride + 16;
    bytes = Uint8List(bytesPerRow * _TestImage.size);
    for (var y = 0; y < _TestImage.size; y++) {
      for (var x = 0; x < _TestImage.size; x++) {
        final offset = y * bytesPerRow + x * stride;
        final brightObject = x >= 24 && x < 36 && y >= 24 && y < 36;
        final light = on && x >= 48 && x < 54 && y >= 48 && y < 54;
        final value = ambient + (brightObject ? 100 : (light ? 90 : 0));
        bytes[offset] = value;
        if (stride == 4) {
          bytes[offset + 1] = value;
          bytes[offset + 2] = value;
          bytes[offset + 3] = 255;
        }
      }
    }
  }

  @override
  final int? bytesPerPixel;

  @override
  late final int bytesPerRow;

  @override
  late final Uint8List bytes;
}
