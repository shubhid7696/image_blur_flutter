import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust/img_edito_rust.dart';

void main() {
  group('Data models', () {
    test('ImageLimits defaults and largest constants', () {
      const defaults = ImageLimits();
      expect(defaults.maxInputBytes, equals(20 * 1024 * 1024));
      expect(defaults.maxPixels, equals(40000000));
      expect(ImageLimits.largest.maxInputBytes, equals(150 * 1024 * 1024));
      expect(ImageLimits.largest.maxPixels, equals(100000000));
      expect(defaults, equals(const ImageLimits()));
    });

    test('BrushStroke value equality and defaults', () {
      const a = BrushStroke(points: [StrokePoint(1, 2)], radius: 5);
      const b = BrushStroke(
        points: [StrokePoint(1, 2)],
        radius: 5,
        blur: 0.0,
        color: BrushColor.black,
        opacity: 0.0,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(
        BrushColor.fromRgbInt(0xFF123456),
        equals(const BrushColor(0x12, 0x34, 0x56)),
      );
    });

    test('ImagePatch.isEmpty checks dimensions and pixels', () {
      final empty = ImagePatch(
        x: 0,
        y: 0,
        width: 0,
        height: 0,
        pixels: Uint8List(0),
      );
      final nonEmpty = ImagePatch(
        x: 1,
        y: 2,
        width: 1,
        height: 1,
        pixels: Uint8List.fromList([0, 0, 0, 255]),
      );
      expect(empty.isEmpty, isTrue);
      expect(nonEmpty.isEmpty, isFalse);
    });

    test('ImageEditorException formats code and message', () {
      const err = ImageEditorException(
        code: ImageErrorCodes.invalidSigma,
        message: 'bad sigma',
      );
      expect(err.toString(), contains('INVALID_SIGMA'));
      expect(err.toString(), contains('bad sigma'));
    });
  });
}
