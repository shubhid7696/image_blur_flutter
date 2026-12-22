/// Stable error codes returned by [ImageEditorException].
///
/// Applications can match on [ImageEditorException.code] to show localized or
/// custom error messages.
abstract final class ImageErrorCodes {
  /// Blur sigma is non-finite, `<= 0`, or `> 100`.
  static const String invalidSigma = 'INVALID_SIGMA';

  /// Brush stroke has no points, non-finite coordinates, or out-of-range parameters.
  static const String invalidStroke = 'INVALID_STROKE';

  /// Crop rectangle is empty or lies outside the current image dimensions.
  static const String invalidCrop = 'INVALID_CROP';

  /// Max layers value is outside `1..=3`.
  static const String invalidMaxLayers = 'INVALID_MAX_LAYERS';

  /// Encoded input file exceeds the configured byte limit.
  static const String inputTooLarge = 'INPUT_TOO_LARGE';

  /// Image format is not PNG, JPEG, or WebP (or cannot be exported).
  static const String unsupportedFormat = 'UNSUPPORTED_FORMAT';

  /// Image pixel count exceeds the configured pixel limit.
  static const String tooManyPixels = 'TOO_MANY_PIXELS';

  /// Raw RGBA dimensions or buffer length are invalid.
  static const String invalidImage = 'INVALID_IMAGE';

  /// Image bytes could not be decoded because the file is corrupted.
  static const String damagedImage = 'DAMAGED_IMAGE';

  /// Operation attempted after [ImageEditor.dispose] was called.
  static const String disposed = 'DISPOSED';

  /// Native or WebAssembly runtime failed to initialize.
  static const String initFailed = 'INIT_FAILED';

  /// Unclassified internal or FFI failure.
  static const String unknown = 'UNKNOWN';
}

/// Exception thrown by `img_edito_rust` operations with a stable [code].
class ImageEditorException implements Exception {
  /// Machine-readable error code from [ImageErrorCodes].
  final String code;

  /// Human-readable English fallback message.
  final String message;

  /// Creates an [ImageEditorException] with the given [code] and [message].
  const ImageEditorException({required this.code, required this.message});

  @override
  String toString() => 'ImageEditorException($code): $message';
}
