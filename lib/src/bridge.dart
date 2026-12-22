import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'constants.dart';
import 'errors.dart';
import 'messages.dart';
import 'models.dart';
import 'rust/api/editor.dart';
import 'rust/frb_generated.dart';

Future<void>? _initFuture;

/// Initializes the Rust/WebAssembly runtime if it has not been initialized yet.
///
/// Concurrent calls share the same initialization future. If initialization
/// fails, the cached future is cleared so a later call can retry.
Future<void> ensureRuntimeInitialized({ExternalLibrary? externalLibrary}) {
  if (RustLib.instance.initialized) {
    return Future<void>.value();
  }
  return _initFuture ??= RustLib.init(externalLibrary: externalLibrary)
      .catchError((Object error) {
        _initFuture = null;
        throw ImageEditorException(
          code: ImageErrorCodes.initFailed,
          message: '${ImageErrorMessages.initFailed} ($error)',
        );
      });
}

/// Resets cached initialization state when [RustLib.dispose] is called.
void resetRuntimeInitialization() {
  _initFuture = null;
  if (RustLib.instance.initialized) {
    RustLib.dispose();
  }
}

/// Executes an async Rust call and normalizes any thrown error into an
/// [ImageEditorException] with a stable [ImageErrorCodes] value.
Future<T> guardRustCall<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on ImageEditorException {
    rethrow;
  } on RustError catch (error) {
    throw ImageEditorException(code: error.code, message: error.message);
  } on FrbException catch (error) {
    throw ImageEditorException(
      code: ImageErrorCodes.unknown,
      message: error.toString(),
    );
  } catch (error) {
    throw ImageEditorException(
      code: ImageErrorCodes.unknown,
      message: error.toString(),
    );
  }
}

/// Converts Dart [ImageLimits] to [RustLimits], clamping negative values to `0`.
RustLimits toRustLimits(ImageLimits limits) {
  final bytes = limits.maxInputBytes < 0 ? 0 : limits.maxInputBytes;
  final pixels = limits.maxPixels < 0 ? 0 : limits.maxPixels;
  return RustLimits(
    maxInputBytes: BigInt.from(bytes),
    maxPixels: BigInt.from(pixels),
  );
}

/// Converts a Dart [BrushStroke] to [RustStroke], verifying RGB channel bounds.
RustStroke toRustStroke(BrushStroke stroke) {
  final color = stroke.color;
  if (color.r < 0 ||
      color.r > 255 ||
      color.g < 0 ||
      color.g > 255 ||
      color.b < 0 ||
      color.b > 255) {
    throw const ImageEditorException(
      code: ImageErrorCodes.invalidStroke,
      message: ImageErrorMessages.invalidStroke,
    );
  }
  return RustStroke(
    points: [for (final p in stroke.points) RustPoint(x: p.x, y: p.y)],
    radius: stroke.radius,
    blur: stroke.blur,
    colorR: color.r,
    colorG: color.g,
    colorB: color.b,
    opacity: stroke.opacity,
  );
}

/// Validates [maxLayers] against `u8` bounds before crossing FFI.
int checkMaxLayersArg(int maxLayers) {
  if (maxLayers < ImageConstants.minMaxLayers ||
      maxLayers > ImageConstants.maxMaxLayers) {
    throw const ImageEditorException(
      code: ImageErrorCodes.invalidMaxLayers,
      message: ImageErrorMessages.invalidMaxLayers,
    );
  }
  return maxLayers;
}

/// Converts a [RustPatch] into a public [ImagePatch].
ImagePatch toImagePatch(RustPatch patch) => ImagePatch(
  x: patch.x,
  y: patch.y,
  width: patch.width,
  height: patch.height,
  pixels: patch.pixels,
);
