import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust/img_edito_rust.dart';

// 8x8 RGBA PNG generated cleanly with zlib.
final Uint8List _samplePng = Uint8List.fromList([
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 8,
  0, 0, 0, 8, 8, 6, 0, 0, 0, 196, 15, 190, 139, 0, 0, 0, 94, 73, 68, 65, 84,
  120, 156, 21, 202, 49, 1, 4, 49, 8, 0, 176, 42, 169, 18, 148, 160, 132, 241,
  85, 160, 4, 37, 24, 186, 79, 135, 108, 57, 231, 252, 190, 75, 144, 20, 205,
  176, 156, 115, 5, 130, 164, 104, 134, 189, 47, 132, 64, 144, 20, 205, 176,
  241, 66, 10, 4, 73, 209, 12, 155, 47, 148, 64, 144, 124, 52, 195, 214, 11,
  45, 16, 36, 69, 51, 108, 191, 48, 2, 65, 82, 52, 195, 206, 11, 43, 16, 36,
  69, 51, 44, 127, 198, 199, 148, 200, 9, 42, 24, 25, 0, 0, 0, 0, 73, 69, 78,
  68, 174, 66, 96, 130,
]);

// 8x8 JPEG converted from _samplePng.
final Uint8List _sampleJpeg = Uint8List.fromList([
  255, 216, 255, 224, 0, 16, 74, 70, 73, 70, 0, 1, 1, 0, 0, 72, 0, 72, 0, 0,
  255, 225, 0, 76, 69, 120, 105, 102, 0, 0, 77, 77, 0, 42, 0, 0, 0, 8, 0, 1,
  135, 105, 0, 4, 0, 0, 0, 1, 0, 0, 0, 26, 0, 0, 0, 0, 0, 3, 160, 1, 0, 3, 0,
  0, 0, 1, 0, 1, 0, 0, 160, 2, 0, 4, 0, 0, 0, 1, 0, 0, 0, 8, 160, 3, 0, 4, 0,
  0, 0, 1, 0, 0, 0, 8, 0, 0, 0, 0, 255, 237, 0, 56, 80, 104, 111, 116, 111,
  115, 104, 111, 112, 32, 51, 46, 48, 0, 56, 66, 73, 77, 4, 4, 0, 0, 0, 0, 0,
  0, 56, 66, 73, 77, 4, 37, 0, 0, 0, 0, 0, 16, 212, 29, 140, 217, 143, 0, 178,
  4, 233, 128, 9, 152, 236, 248, 66, 126, 255, 192, 0, 17, 8, 0, 8, 0, 8, 3,
  1, 34, 0, 2, 17, 1, 3, 17, 1, 255, 196, 0, 31, 0, 0, 1, 5, 1, 1, 1, 1, 1, 1,
  0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 255, 196, 0, 181,
  16, 0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 125, 1, 2, 3, 0, 4, 17, 5,
  18, 33, 49, 65, 6, 19, 81, 97, 7, 34, 113, 20, 50, 129, 145, 161, 8, 35, 66,
  177, 193, 21, 82, 209, 240, 36, 51, 98, 114, 130, 9, 10, 22, 23, 24, 25, 26,
  37, 38, 39, 40, 41, 42, 52, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72,
  73, 74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102, 103, 104, 105,
  106, 115, 116, 117, 118, 119, 120, 121, 122, 131, 132, 133, 134, 135, 136,
  137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164, 165,
  166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194,
  195, 196, 197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216,
  217, 218, 225, 226, 227, 228, 229, 230, 231, 232, 233, 234, 241, 242, 243,
  244, 245, 246, 247, 248, 249, 250, 255, 196, 0, 31, 1, 0, 3, 1, 1, 1, 1, 1,
  1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 255, 196, 0,
  181, 17, 0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 119, 0, 1, 2, 3, 17,
  4, 5, 33, 49, 6, 18, 65, 81, 7, 97, 113, 19, 34, 50, 129, 8, 20, 66, 145,
  161, 177, 193, 9, 35, 51, 82, 240, 21, 98, 114, 209, 10, 22, 36, 52, 225,
  37, 241, 23, 24, 25, 26, 38, 39, 40, 41, 42, 53, 54, 55, 56, 57, 58, 67, 68,
  69, 70, 71, 72, 73, 74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102,
  103, 104, 105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 130, 131, 132,
  133, 134, 135, 136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154,
  162, 163, 164, 165, 166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183,
  184, 185, 186, 194, 195, 196, 197, 198, 199, 200, 201, 202, 210, 211, 212,
  213, 214, 215, 216, 217, 218, 226, 227, 228, 229, 230, 231, 232, 233, 234,
  242, 243, 244, 245, 246, 247, 248, 249, 250, 255, 219, 0, 67, 0, 2, 2, 2, 2,
  2, 2, 3, 2, 2, 3, 5, 3, 3, 3, 5, 6, 5, 5, 5, 5, 6, 8, 6, 6, 6, 6, 6, 8, 10,
  8, 8, 8, 8, 8, 8, 10, 10, 10, 10, 10, 10, 10, 10, 12, 12, 12, 12, 12, 12,
  14, 14, 14, 14, 14, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 255, 219, 0, 67,
  1, 2, 2, 2, 4, 4, 4, 7, 4, 4, 7, 16, 11, 9, 11, 16, 16, 16, 16, 16, 16, 16,
  16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16,
  16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16,
  16, 16, 16, 16, 255, 221, 0, 4, 0, 1, 255, 218, 0, 12, 3, 1, 0, 2, 17, 3,
  17, 0, 63, 0, 243, 15, 133, 191, 178, 242, 108, 140, 155, 83, 191, 43, 129,
  179, 130, 57, 207, 63, 151, 111, 229, 207, 189, 255, 0, 195, 47, 127, 211,
  159, 254, 59, 94, 245, 240, 183, 254, 88, 254, 21, 239, 213, 242, 188, 73,
  226, 78, 109, 245, 185, 126, 244, 234, 240, 75, 197, 204, 243, 253, 93, 161,
  251, 223, 207, 203, 204, 255, 217,
]);

ExternalLibrary _loadLocalDylib() {
  final String path;
  if (Platform.isMacOS) {
    path = 'rust/target/debug/libimg_edito_rust.dylib';
  } else if (Platform.isLinux) {
    path = 'rust/target/debug/libimg_edito_rust.so';
  } else if (Platform.isWindows) {
    path = 'rust/target/debug/img_edito_rust.dll';
  } else {
    throw UnsupportedError('Unsupported host test platform');
  }
  if (!File(path).existsSync()) {
    throw StateError(
      'Missing compiled Rust test library at $path. '
      'Run `cargo build --manifest-path rust/Cargo.toml` first.',
    );
  }
  return ExternalLibrary.open(path);
}

Matcher _throwsCode(String code) => throwsA(
  isA<ImageEditorException>().having((e) => e.code, 'code', equals(code)),
);

void main() {
  setUpAll(() async {
    await init(externalLibrary: _loadLocalDylib());
  });

  group('Error codes', () {
    test('open errors carry stable codes', () async {
      await expectLater(
        ImageEditor.open(Uint8List.fromList('not an image'.codeUnits)),
        _throwsCode(ImageErrorCodes.unsupportedFormat),
      );
      await expectLater(
        ImageEditor.open(
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        ),
        _throwsCode(ImageErrorCodes.damagedImage),
      );
      await expectLater(
        ImageEditor.open(
          _samplePng,
          limits: const ImageLimits(maxInputBytes: 10),
        ),
        _throwsCode(ImageErrorCodes.inputTooLarge),
      );
      await expectLater(
        ImageEditor.open(
          _samplePng,
          limits: const ImageLimits(maxPixels: 10),
        ),
        _throwsCode(ImageErrorCodes.tooManyPixels),
      );
    });

    test('fromRgba and blur errors carry stable codes', () async {
      await expectLater(
        ImageEditor.fromRgba(width: 0, height: 4, pixels: Uint8List(0)),
        _throwsCode(ImageErrorCodes.invalidImage),
      );
      await expectLater(
        ImageEditor.fromRgba(width: 2, height: 2, pixels: Uint8List(4)),
        _throwsCode(ImageErrorCodes.invalidImage),
      );

      for (final bad in [0.0, -1.0, 100.1, double.nan, double.infinity]) {
        await expectLater(
          blurImage(_samplePng, bad),
          _throwsCode(ImageErrorCodes.invalidSigma),
        );
      }
    });

    test('editor operations validate crop, maxLayers, and disposed', () async {
      final editor = await ImageEditor.open(_samplePng);
      await expectLater(
        editor.crop(x: 0, y: 0, width: 0, height: 4),
        _throwsCode(ImageErrorCodes.invalidCrop),
      );
      await expectLater(
        editor.crop(x: 20, y: 0, width: 4, height: 4),
        _throwsCode(ImageErrorCodes.invalidCrop),
      );
      await expectLater(
        editor.setMaxLayers(0),
        _throwsCode(ImageErrorCodes.invalidMaxLayers),
      );
      await expectLater(
        editor.setMaxLayers(4),
        _throwsCode(ImageErrorCodes.invalidMaxLayers),
      );

      await editor.dispose();
      await editor.dispose(); // idempotent
      expect(editor.isDisposed, isTrue);
      await expectLater(
        editor.preview(),
        _throwsCode(ImageErrorCodes.disposed),
      );
    });
  });

  group('Stroke validation', () {
    test('rejects invalid strokes with INVALID_STROKE', () async {
      final editor = await ImageEditor.open(_samplePng);
      addTearDown(editor.dispose);

      const good = BrushStroke(
        points: [StrokePoint(2, 2), StrokePoint(5, 5)],
        radius: 2,
        blur: 2,
        color: BrushColor.red,
        opacity: 0.5,
      );
      final okPatch = await editor.applyStroke(good);
      expect(okPatch.isEmpty, isFalse);

      final badStrokes = [
        const BrushStroke(points: [], radius: 2),
        const BrushStroke(points: [StrokePoint(double.nan, 1)], radius: 2),
        const BrushStroke(points: [StrokePoint(1, 1)], radius: 0),
        const BrushStroke(points: [StrokePoint(1, 1)], radius: -1),
        const BrushStroke(points: [StrokePoint(1, 1)], radius: 2, blur: 101),
        const BrushStroke(points: [StrokePoint(1, 1)], radius: 2, opacity: 1.5),
        const BrushStroke(
          points: [StrokePoint(1, 1)],
          radius: 2,
          color: BrushColor(300, 0, 0),
        ),
      ];

      for (final bad in badStrokes) {
        await expectLater(
          editor.applyStroke(bad),
          _throwsCode(ImageErrorCodes.invalidStroke),
        );
      }

      // applyStrokes rolls back if a later stroke is invalid.
      await editor.reset();
      await expectLater(
        editor.applyStrokes([good, badStrokes.first]),
        _throwsCode(ImageErrorCodes.invalidStroke),
      );
      expect(editor.canReset, isFalse);
    });
  });

  group('Editing, blur, undo/reset, and export', () {
    test('blur changes pixels in both blurImage and ImageEditor', () async {
      final blurredFile = await blurImage(_samplePng, 2.0);
      expect(detectImageMimeType(blurredFile), equals(ImageConstants.mimePng));

      final origEditor = await ImageEditor.open(_samplePng);
      final blurredEditor = await ImageEditor.open(blurredFile);
      addTearDown(origEditor.dispose);
      addTearDown(blurredEditor.dispose);

      final origFrame = await origEditor.preview();
      final blurredFrame = await blurredEditor.preview();
      expect(blurredFrame.width, equals(origFrame.width));
      expect(blurredFrame.height, equals(origFrame.height));
      expect(blurredFrame.pixels, isNot(equals(origFrame.pixels)));

      await origEditor.blur(2.0);
      final editorBlurredFrame = await origEditor.preview();
      expect(editorBlurredFrame.pixels, equals(blurredFrame.pixels));
    });

    test('blurRgba blurs raw pixels', () async {
      final raw = Uint8List(9 * 9 * 4);
      for (var i = 3; i < raw.length; i += 4) {
        raw[i] = 255;
      }
      raw[(4 * 9 + 4) * 4] = 255;
      final out = await blurRgba(width: 9, height: 9, pixels: raw, sigma: 2.0);
      expect(out.length, equals(raw.length));
      expect(out, isNot(equals(raw)));
    });

    test('undo and reset round trip restores pixels and dimensions', () async {
      final editor = await ImageEditor.open(_samplePng);
      addTearDown(editor.dispose);

      final original = await editor.preview();
      expect(editor.canUndo, isFalse);
      expect(editor.canReset, isFalse);

      await editor.applyStroke(
        const BrushStroke(
          points: [StrokePoint(4, 4)],
          radius: 2,
          color: BrushColor.red,
          opacity: 1,
        ),
      );
      await editor.rotateRight();
      await editor.crop(x: 1, y: 1, width: 4, height: 3);
      expect(editor.width, equals(4));
      expect(editor.height, equals(3));
      expect(editor.canUndo, isTrue);
      expect(editor.canReset, isTrue);

      await editor.undo();
      expect(editor.width, equals(8));
      expect(editor.height, equals(8));

      await editor.rotateLeft();
      await editor.reset();
      expect(editor.canUndo, isFalse);
      expect(editor.canReset, isFalse);

      final restored = await editor.preview();
      expect(restored.pixels, equals(original.pixels));
    });

    test('export preserves PNG and JPEG formats and rejects raw RGBA', () async {
      final pngEd = await ImageEditor.open(_samplePng);
      addTearDown(pngEd.dispose);
      await pngEd.blur(1.5);
      final pngOut = await pngEd.export();
      expect(pngOut.mimeType, equals(ImageConstants.mimePng));
      expect(detectImageMimeType(pngOut.bytes), equals(ImageConstants.mimePng));

      final jpgEd = await ImageEditor.open(_sampleJpeg);
      addTearDown(jpgEd.dispose);
      await jpgEd.rotateRight();
      final jpgOut = await jpgEd.export();
      expect(jpgOut.mimeType, equals(ImageConstants.mimeJpeg));
      expect(
        detectImageMimeType(jpgOut.bytes),
        equals(ImageConstants.mimeJpeg),
      );

      final rawEd = await ImageEditor.fromRgba(
        width: 2,
        height: 2,
        pixels: Uint8List(16),
      );
      addTearDown(rawEd.dispose);
      await expectLater(
        rawEd.export(),
        _throwsCode(ImageErrorCodes.unsupportedFormat),
      );
    });
  });
}


