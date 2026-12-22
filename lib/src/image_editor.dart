import 'dart:typed_data';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'bridge.dart';
import 'constants.dart';
import 'errors.dart';
import 'messages.dart';
import 'mime.dart';
import 'models.dart';
import 'rust/api/editor.dart' as rust;

/// Initializes the `img_edito_rust` runtime ahead of time.
///
/// Calling this is optional; all editing functions initialize the runtime lazily
/// on first use. Calling it early can preload the WebAssembly module on web.
/// Pass [externalLibrary] only when overriding native library loading (such as
/// in tests).
Future<void> init({ExternalLibrary? externalLibrary}) =>
    ensureRuntimeInitialized(externalLibrary: externalLibrary);

/// Disposes the underlying `flutter_rust_bridge` runtime.
void disposeRuntime() => resetRuntimeInitialization();

/// Blurs an entire encoded image file (PNG, JPEG, or WebP) in one call.
///
/// Preserves the input format. Throws an [ImageEditorException] with a stable
/// [ImageErrorCodes] value if [bytes] or [sigma] is invalid.
Future<Uint8List> blurImage(Uint8List bytes, double sigma) async {
  await ensureRuntimeInitialized();
  return guardRustCall(() => rust.blurImage(bytes: bytes, sigma: sigma));
}

/// Blurs raw RGBA pixels (`width * height * 4` bytes, row by row).
///
/// Throws an [ImageEditorException] with [ImageErrorCodes.invalidImage] or
/// [ImageErrorCodes.invalidSigma] when inputs are invalid.
Future<Uint8List> blurRgba({
  required int width,
  required int height,
  required Uint8List pixels,
  required double sigma,
}) async {
  if (width <= 0 || height <= 0) {
    throw const ImageEditorException(
      code: ImageErrorCodes.invalidImage,
      message: ImageErrorMessages.invalidImage,
    );
  }
  await ensureRuntimeInitialized();
  return guardRustCall(
    () => rust.blurRgba(
      width: width,
      height: height,
      pixels: pixels,
      sigma: sigma,
    ),
  );
}

/// Applies [strokes] to an encoded image file in one call, preserving format.
///
/// At most [maxLayers] (`1..=3`) strokes stack on any single pixel.
Future<Uint8List> blurBrush(
  Uint8List bytes,
  List<BrushStroke> strokes, {
  int maxLayers = ImageConstants.defaultMaxLayers,
}) async {
  final validatedLayers = checkMaxLayersArg(maxLayers);
  final rustStrokes = [for (final s in strokes) toRustStroke(s)];
  await ensureRuntimeInitialized();
  return guardRustCall(
    () => rust.blurBrush(
      bytes: bytes,
      strokes: rustStrokes,
      maxLayers: validatedLayers,
    ),
  );
}

/// Stateful, asynchronous image editor backed by the `image_blur` Rust engine.
///
/// Every editing operation runs asynchronously off the Flutter UI thread on
/// native platforms and via WebAssembly on web. Call [dispose] when finished to
/// release native memory promptly.
class ImageEditor {
  final rust.RustEditor _handle;
  int _width;
  int _height;
  bool _canUndo;
  bool _canReset;
  final String? _sourceMimeType;
  bool _disposed = false;

  ImageEditor._({
    required this._handle,
    required this._width,
    required this._height,
    required this._canUndo,
    required this._canReset,
    required this._sourceMimeType,
  });

  /// Maximum number of recent steps that can be undone one by one.
  static const int undoLimit = ImageConstants.undoLimit;

  /// Initializes the runtime ahead of time; alias for top-level [init].
  static Future<void> init({ExternalLibrary? externalLibrary}) =>
      ensureRuntimeInitialized(externalLibrary: externalLibrary);

  /// Opens an encoded PNG, JPEG, or WebP image for step-by-step editing.
  ///
  /// Uses [ImageLimits.defaultMaxInputBytes] (`20 MiB`) and
  /// [ImageLimits.defaultMaxPixels] (`40,000,000` pixels) unless [limits] is
  /// provided. Throws an [ImageEditorException] on unsupported, damaged, or
  /// oversized images.
  static Future<ImageEditor> open(
    Uint8List bytes, {
    ImageLimits? limits,
  }) async {
    await ensureRuntimeInitialized();
    return guardRustCall(() async {
      final handle = await rust.RustEditor.open(
        bytes: bytes,
        limits: limits == null ? null : toRustLimits(limits),
      );
      final meta = await handle.meta();
      return ImageEditor._(
        handle: handle,
        width: meta.width,
        height: meta.height,
        canUndo: meta.canUndo,
        canReset: meta.canReset,
        sourceMimeType: detectImageMimeType(bytes),
      );
    });
  }

  /// Opens raw RGBA pixels (`width * height * 4` bytes, row by row) for editing.
  ///
  /// Editors created from raw pixels cannot call [export] because no source
  /// file format is known; use [preview] to read the edited RGBA pixels.
  static Future<ImageEditor> fromRgba({
    required int width,
    required int height,
    required Uint8List pixels,
  }) async {
    if (width <= 0 || height <= 0) {
      throw const ImageEditorException(
        code: ImageErrorCodes.invalidImage,
        message: ImageErrorMessages.invalidImage,
      );
    }
    await ensureRuntimeInitialized();
    return guardRustCall(() async {
      final handle = await rust.RustEditor.fromRgba(
        width: width,
        height: height,
        pixels: pixels,
      );
      final meta = await handle.meta();
      return ImageEditor._(
        handle: handle,
        width: meta.width,
        height: meta.height,
        canUndo: meta.canUndo,
        canReset: meta.canReset,
        sourceMimeType: null,
      );
    });
  }

  /// Current visible image width in pixels.
  int get width => _width;

  /// Current visible image height in pixels.
  int get height => _height;

  /// Whether at least one step can be undone via [undo].
  bool get canUndo => _canUndo;

  /// Whether any edits have been applied and can be cleared via [reset].
  bool get canReset => _canReset;

  /// Detected MIME type of the opened file, or `null` when opened via [fromRgba].
  String? get mimeType => _sourceMimeType;

  /// Whether [dispose] has been called on this editor.
  bool get isDisposed => _disposed;

  void _ensureActive() {
    if (_disposed) {
      throw const ImageEditorException(
        code: ImageErrorCodes.disposed,
        message: ImageErrorMessages.disposed,
      );
    }
  }

  ImagePatch _applyUpdate(rust.RustEditorUpdate update) {
    _width = update.width;
    _height = update.height;
    _canUndo = update.canUndo;
    _canReset = update.canReset;
    return toImagePatch(update.patch);
  }

  Future<ImagePatch> _runUpdate(
    Future<rust.RustEditorUpdate> Function() call,
  ) async {
    _ensureActive();
    final update = await guardRustCall(call);
    return _applyUpdate(update);
  }

  /// Precomputes a blurred base for [sigma] (`> 0` and `<= 100`) so the first
  /// stroke at that strength is fast.
  Future<void> prepare(double sigma) async {
    _ensureActive();
    await guardRustCall(() => _handle.prepare(sigma: sigma));
  }

  /// Returns the full current visible frame as RGBA pixels.
  Future<ImageFrame> preview() async {
    _ensureActive();
    final update = await guardRustCall(_handle.frame);
    final patch = _applyUpdate(update);
    return ImageFrame(
      width: update.width,
      height: update.height,
      pixels: patch.pixels,
    );
  }

  /// Applies an undoable whole-image blur layer of strength [sigma] (`0 < sigma <= 100`).
  Future<ImagePatch> blur(double sigma) =>
      _runUpdate(() => _handle.blur(sigma: sigma));

  /// Applies a single brush [stroke] in current view coordinates.
  Future<ImagePatch> applyStroke(BrushStroke stroke) async {
    _ensureActive();
    final converted = toRustStroke(stroke);
    return _runUpdate(() => _handle.addStroke(stroke: converted));
  }

  /// Applies multiple brush [strokes] sequentially in current view coordinates.
  ///
  /// Rolls back applied strokes within [undoLimit] if a later stroke is invalid.
  Future<ImagePatch> applyStrokes(List<BrushStroke> strokes) async {
    _ensureActive();
    final converted = [for (final s in strokes) toRustStroke(s)];
    return _runUpdate(() => _handle.addStrokes(strokes: converted));
  }

  /// Rotates the image 90 degrees counter-clockwise.
  Future<ImagePatch> rotateLeft() =>
      _runUpdate(() => _handle.rotate(clockwise: false));

  /// Rotates the image 90 degrees clockwise.
  Future<ImagePatch> rotateRight() =>
      _runUpdate(() => _handle.rotate(clockwise: true));

  /// Crops the image to the rectangle at ([x], [y]) with [width] and [height].
  Future<ImagePatch> crop({
    required int x,
    required int y,
    required int width,
    required int height,
  }) async {
    _ensureActive();
    if (x < 0 || y < 0 || width <= 0 || height <= 0) {
      throw const ImageEditorException(
        code: ImageErrorCodes.invalidCrop,
        message: ImageErrorMessages.invalidCrop,
      );
    }
    return _runUpdate(
      () => _handle.crop(x: x, y: y, width: width, height: height),
    );
  }

  /// Undoes the most recent step (up to [undoLimit] recent steps).
  Future<ImagePatch> undo() => _runUpdate(_handle.undo);

  /// Clears all strokes, rotations, and crops, restoring the original image.
  Future<ImagePatch> reset() => _runUpdate(_handle.reset);

  /// Sets how many brush strokes can stack on a single pixel (`1`, `2`, or `3`).
  Future<ImagePatch> setMaxLayers(int maxLayers) async {
    _ensureActive();
    final validated = checkMaxLayersArg(maxLayers);
    return _runUpdate(() => _handle.setMaxLayers(maxLayers: validated));
  }

  /// Encodes the edited image in its original file format (PNG, JPEG, or WebP).
  ///
  /// Uses the `image_blur` Rust `codecs` encoder defaults for the detected input
  /// format. Throws [ImageEditorException] with
  /// [ImageErrorCodes.unsupportedFormat] if opened via [fromRgba].
  Future<ExportedImage> export() async {
    _ensureActive();
    final bytes = await guardRustCall(_handle.export_);
    final detectedMime = detectImageMimeType(bytes) ?? _sourceMimeType;
    if (detectedMime == null) {
      throw const ImageEditorException(
        code: ImageErrorCodes.unsupportedFormat,
        message: 'Exported image format is unsupported.',
      );
    }
    return ExportedImage(bytes: bytes, mimeType: detectedMime);
  }

  /// Releases the underlying Rust editor handle. Safe to call multiple times.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _handle.dispose();
  }
}
