/// Shared constants matching the underlying `image_blur` Rust library.
abstract final class ImageConstants {
  /// Default input file byte limit (20 MiB).
  static const int defaultMaxInputBytes = 20 * 1024 * 1024;

  /// Default decoded pixel count limit (40 million pixels).
  static const int defaultMaxPixels = 40000000;

  /// Hard cap on input file size (150 MiB).
  static const int hardMaxInputBytes = 150 * 1024 * 1024;

  /// Hard cap on decoded pixel count (100 million pixels).
  static const int hardMaxPixels = 100000000;

  /// Maximum allowed blur strength (sigma).
  static const double maxSigma = 100.0;

  /// Maximum number of undoable editing steps retained by the engine.
  static const int undoLimit = 14;

  /// Minimum number of brush layers that can stack on a single pixel.
  static const int minMaxLayers = 1;

  /// Maximum number of brush layers that can stack on a single pixel.
  static const int maxMaxLayers = 3;

  /// Default number of brush layers that can stack on a single pixel.
  static const int defaultMaxLayers = 3;

  /// MIME type for PNG images.
  static const String mimePng = 'image/png';

  /// MIME type for JPEG images.
  static const String mimeJpeg = 'image/jpeg';

  /// MIME type for WebP images.
  static const String mimeWebp = 'image/webp';
}
