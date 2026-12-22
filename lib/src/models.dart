import 'dart:typed_data';

import 'constants.dart';

/// Size limits applied when opening an encoded image file.
///
/// Defaults match `image_blur` (`20 MiB` and `40,000,000` pixels). Values
/// exceeding [ImageConstants.hardMaxInputBytes] or
/// [ImageConstants.hardMaxPixels] are clamped by the Rust engine.
class ImageLimits {
  /// Maximum encoded file size in bytes.
  final int maxInputBytes;

  /// Maximum decoded pixel count (`width * height`).
  final int maxPixels;

  /// Creates an [ImageLimits] configuration.
  const ImageLimits({
    this.maxInputBytes = ImageConstants.defaultMaxInputBytes,
    this.maxPixels = ImageConstants.defaultMaxPixels,
  });

  /// Highest limits accepted by the engine (`150 MiB` and `100,000,000` pixels).
  static const ImageLimits largest = ImageLimits(
    maxInputBytes: ImageConstants.hardMaxInputBytes,
    maxPixels: ImageConstants.hardMaxPixels,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImageLimits &&
          runtimeType == other.runtimeType &&
          maxInputBytes == other.maxInputBytes &&
          maxPixels == other.maxPixels;

  @override
  int get hashCode => Object.hash(maxInputBytes, maxPixels);
}

/// A 2D coordinate in current image pixel space.
class StrokePoint {
  /// Horizontal coordinate in pixels.
  final double x;

  /// Vertical coordinate in pixels.
  final double y;

  /// Creates a [StrokePoint] at ([x], [y]).
  const StrokePoint(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StrokePoint &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'StrokePoint($x, $y)';
}

/// RGB colour for a brush stroke, with each channel in `0..255`.
class BrushColor {
  /// Red channel (`0..255`).
  final int r;

  /// Green channel (`0..255`).
  final int g;

  /// Blue channel (`0..255`).
  final int b;

  /// Creates a [BrushColor] from RGB channels.
  const BrushColor(this.r, this.g, this.b);

  /// Creates a [BrushColor] from a 24/32-bit `0xAARRGGBB` integer.
  factory BrushColor.fromRgbInt(int value) =>
      BrushColor((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF);

  /// Opaque black (`0, 0, 0`).
  static const BrushColor black = BrushColor(0, 0, 0);

  /// Pure white (`255, 255, 255`).
  static const BrushColor white = BrushColor(255, 255, 255);

  /// Pure red (`255, 0, 0`).
  static const BrushColor red = BrushColor(255, 0, 0);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrushColor &&
          runtimeType == other.runtimeType &&
          r == other.r &&
          g == other.g &&
          b == other.b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'BrushColor($r, $g, $b)';
}

/// A brush stroke painted onto the image.
class BrushStroke {
  /// Path vertices in image pixel coordinates; one point paints a dot.
  final List<StrokePoint> points;

  /// Brush radius in image pixels (`> 0`).
  final double radius;

  /// Blur strength (`0..100`, where `0` paints colour only).
  final double blur;

  /// Tint colour applied when [opacity] is greater than `0`.
  final BrushColor color;

  /// Colour opacity (`0..1`, where `0` applies blur only).
  final double opacity;

  /// Creates a [BrushStroke].
  const BrushStroke({
    required this.points,
    required this.radius,
    this.blur = 0.0,
    this.color = BrushColor.black,
    this.opacity = 0.0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrushStroke &&
          runtimeType == other.runtimeType &&
          radius == other.radius &&
          blur == other.blur &&
          color == other.color &&
          opacity == other.opacity &&
          _listEquals(points, other.points);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(points), radius, blur, color, opacity);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A changed rectangle of RGBA pixels produced by an editing operation.
class ImagePatch {
  /// Left offset in pixels.
  final int x;

  /// Top offset in pixels.
  final int y;

  /// Patch width in pixels.
  final int width;

  /// Patch height in pixels.
  final int height;

  /// Raw RGBA pixel bytes (`width * height * 4` bytes, row by row).
  final Uint8List pixels;

  /// Creates an [ImagePatch].
  const ImagePatch({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.pixels,
  });

  /// Whether this patch contains no pixels.
  bool get isEmpty => width == 0 || height == 0 || pixels.isEmpty;
}

/// Full visible image frame as RGBA pixels.
class ImageFrame {
  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Raw RGBA pixel bytes (`width * height * 4` bytes, row by row).
  final Uint8List pixels;

  /// Creates an [ImageFrame].
  const ImageFrame({
    required this.width,
    required this.height,
    required this.pixels,
  });
}

/// Encoded image bytes and their detected MIME type.
class ExportedImage {
  /// Encoded file bytes (PNG, JPEG, or WebP).
  final Uint8List bytes;

  /// MIME type such as `image/png`, `image/jpeg`, or `image/webp`.
  final String mimeType;

  /// Creates an [ExportedImage].
  const ExportedImage({required this.bytes, required this.mimeType});
}
