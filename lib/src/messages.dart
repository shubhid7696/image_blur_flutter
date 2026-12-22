/// Default English fallback messages for wrapper-generated errors.
abstract final class ImageErrorMessages {
  /// Message when a stroke fails Dart-side range validation.
  static const String invalidStroke =
      'A stroke needs at least one finite point, radius > 0, blur 0..=100, '
      'RGB 0..=255, and opacity 0..=1.';

  /// Message when crop coordinates or size are invalid.
  static const String invalidCrop =
      'Crop area must have positive dimensions within the image bounds.';

  /// Message when max layers is outside 1..=3.
  static const String invalidMaxLayers = 'maxLayers must be 1, 2, or 3.';

  /// Message when raw RGBA dimensions or buffer size are invalid.
  static const String invalidImage =
      'Width and height must be positive and pixels must contain 4 bytes per pixel.';

  /// Message when a disposed editor is used.
  static const String disposed = 'ImageEditor has already been disposed.';

  /// Message when the Rust/WASM library fails to initialize.
  static const String initFailed = 'Failed to initialize image_blur runtime.';

  /// Message when an unexpected internal error occurs.
  static const String unknown = 'An unexpected image editor error occurred.';
}
