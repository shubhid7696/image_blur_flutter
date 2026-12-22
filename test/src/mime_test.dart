import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust/img_edito_rust.dart';

void main() {
  group('detectImageMimeType', () {
    test('detects PNG magic bytes', () {
      final png = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
      ]);
      expect(detectImageMimeType(png), equals(ImageConstants.mimePng));
    });

    test('detects JPEG magic bytes', () {
      final jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      expect(detectImageMimeType(jpg), equals(ImageConstants.mimeJpeg));
    });

    test('detects WebP magic bytes', () {
      final webp = Uint8List.fromList([
        0x52,
        0x49,
        0x46,
        0x46,
        0x00,
        0x00,
        0x00,
        0x00,
        0x57,
        0x45,
        0x42,
        0x50,
      ]);
      expect(detectImageMimeType(webp), equals(ImageConstants.mimeWebp));
    });

    test('returns null for empty or unknown headers', () {
      expect(detectImageMimeType(Uint8List(0)), isNull);
      expect(detectImageMimeType(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });
}
