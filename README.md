# img_edito_rust

Cross-platform Flutter plugin wrapping the [`image_blur`](https://github.com/shubhid7696/image-blur) (`v0.3.0`) Rust image editing engine via `flutter_rust_bridge` 2.x.

Use the ready-made `BlurEditor` widget, or build your own UI and call the async `ImageEditor` API or one-shot helpers (`blurImage`, `blurRgba`, `blurBrush`). All decoding, pixel editing, and encoding (PNG, JPEG, WebP) runs in Rust via `image_blur`'s `codecs` feature, so every platform produces identical output.

## Ready-made editor (like the React wrapper)

```dart
import 'package:img_edito_rust/widgets.dart';

// Give it a bounded height, for example inside Expanded.
BlurEditor(
  bytes: fileBytes,
  onSave: (image) => saveSomewhere(image.bytes, image.mimeType),
  onError: (e) => log(e.code),
)
```

It has a blur and colour brush, colour picker, opacity, dot size, max layers,
crop with a draggable frame, rotate, zoom and move, undo, reset and save.
For your own controls, use `BlurEditorController` with `BlurEditorCanvas`
(the counterpart of React's `useBlurEditor`).

| React | Flutter |
| --- | --- |
| `<BlurEditor src>` | `BlurEditor(bytes:)` |
| `useBlurEditor()` | `BlurEditorController` |
| `canvasRef` + `overlayProps` | `BlurEditorCanvas` |

`BlurEditor` takes file bytes, not a URL: download the image yourself first.

## Features

- **Whole-image blur:** `blurImage(bytes, sigma)`, `blurRgba(...)`, and undoable `editor.blur(sigma)`.
- **Brush strokes:** `applyStroke` and `applyStrokes` with blur (`0..100`) and/or RGB tint colour (`opacity: 0..1`) and configurable `setMaxLayers(1..3)`.
- **Transformations:** `rotateLeft()`, `rotateRight()`, `crop(x, y, width, height)`.
- **History:** `undo()` (up to 14 steps) and `reset()`.
- **Preview & Export:** `preview()` returns RGBA pixels + dimensions for custom rendering; `export()` encodes back to the original format (`image/png`, `image/jpeg`, or `image/webp`).
- **Size limits & stable error codes:** `ImageLimits` (`20 MiB` / `40M` pixels default; up to `150 MiB` / `100M` pixels) and `ImageEditorException` with a stable `code` string.

## Install

```yaml
dependencies:
  # Not on pub.dev yet, so use the Git repository.
  img_edito_rust:
    git: https://github.com/shubhid7696/image_blur_flutter
```

```sh
flutter pub get
```

### Local `image_blur` development override

By default, `rust/Cargo.toml` pulls `image_blur` from `tag = "v0.3.0"`. To build against a local `image_blur` checkout, add a git-ignored `.cargo/config.toml` at the repository root:

```toml
[patch."https://github.com/shubhid7696/image-blur"]
image_blur = { path = "/path/to/image_blur" }
```

## Platform Setup

### Native (Android, iOS, macOS, Windows, Linux)

Native builds use `cargokit` automatically during `flutter build` / `flutter run`. Developers building from source need:

- **Rust toolchain:** `rustup` + `cargo` installed and on `PATH`.
- **Android:** Android NDK installed (via Android Studio SDK Manager) and Rust Android targets:
  ```sh
  rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android
  ```
- **iOS / macOS:** Xcode and CocoaPods (`pod install` runs automatically with `flutter build`), plus Rust Apple targets for iOS:
  ```sh
  rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
  ```
- **Linux / Windows:** Platform C/C++ build tools required by Flutter desktop and Cargo.

### Web (WebAssembly)

On web, `img_edito_rust` loads the compiled WebAssembly module lazily from `web/pkg/` on the first editing call (or ahead of time when you call `await init()`).

1. Ensure the Rust `wasm32-unknown-unknown` target and `wasm-pack` are installed:
   ```sh
   rustup target add wasm32-unknown-unknown
   cargo install wasm-pack
   ```
2. Build the WebAssembly assets into your Flutter app's `web/pkg/` directory (for example, pointing to the plugin's `rust/` crate):
   ```sh
   wasm-pack build -t no-modules --no-typescript --out-name img_edito_rust -d web/pkg path/to/img_edito_rust/rust
   ```
   This produces `web/pkg/img_edito_rust.js` and `web/pkg/img_edito_rust_bg.wasm` (single-threaded WASM, no COOP/COEP headers required).
3. Optionally call `await init();` during app startup or screen hover to preload the `.wasm` module; otherwise it initializes automatically on first use.

## Usage

### One-shot whole-image blur

```dart
import 'dart:typed_data';
import 'package:img_edito_rust/img_edito_rust.dart';

Future<Uint8List> blurPhoto(Uint8List fileBytes) async {
  // Auto-initializes on first call (or call `await init()` earlier).
  return blurImage(fileBytes, 12.0);
}
```

### Custom UI with `ImageEditor`

```dart
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:img_edito_rust/img_edito_rust.dart';
import 'package:material_ui/material_ui.dart';

class CustomEditorController {
  ImageEditor? _editor;
  ui.Image? previewImage;
  String? errorCode;

  Future<void> open(Uint8List bytes) async {
    try {
      await _editor?.dispose();
      _editor = await ImageEditor.open(bytes);
      await _refreshPreview();
    } on ImageEditorException catch (e) {
      errorCode = e.code; // e.g. 'UNSUPPORTED_FORMAT', 'TOO_MANY_PIXELS'
    }
  }

  Future<void> blurAndBrush() async {
    final editor = _editor;
    if (editor == null) return;
    await editor.blur(8.0);
    await editor.applyStroke(
      const BrushStroke(
        points: [StrokePoint(40, 40), StrokePoint(120, 80)],
        radius: 18,
        blur: 14,
        color: BrushColor(255, 0, 0),
        opacity: 0.35,
      ),
    );
    await _refreshPreview();
  }

  Future<ExportedImage?> save() async => _editor?.export();

  Future<void> _refreshPreview() async {
    final frame = await _editor!.preview();
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    previewImage?.dispose();
    previewImage = await completer.future;
  }

  Future<void> dispose() async {
    previewImage?.dispose();
    await _editor?.dispose();
  }
}
```

## Error Codes

Failures throw `ImageEditorException` with a stable `code` string so your UI can translate messages and a fallback English `message`:

| Code | Meaning |
|---|---|
| `INVALID_SIGMA` | Blur `sigma` is not finite, `<= 0`, or `> 100`. |
| `INVALID_STROKE` | Stroke has no points, non-finite coordinates, `radius <= 0`, `blur` outside `0..100`, RGB outside `0..255`, or `opacity` outside `0..1`. |
| `INVALID_CROP` | Crop rectangle has non-positive dimensions or starts outside the image. |
| `INVALID_MAX_LAYERS` | `maxLayers` is not `1`, `2`, or `3`. |
| `INPUT_TOO_LARGE` | Encoded input bytes exceed `ImageLimits.maxInputBytes`. |
| `TOO_MANY_PIXELS` | Decoded `width * height` exceeds `ImageLimits.maxPixels`. |
| `UNSUPPORTED_FORMAT` | Input is not PNG, JPEG, or WebP, or `export()` was called on a `fromRgba` editor. |
| `DAMAGED_IMAGE` | Image header matches PNG/JPEG/WebP, but decoding failed. |
| `INVALID_IMAGE` | Raw RGBA dimensions are `<= 0` or pixel buffer length does not equal `width * height * 4`. |
| `DISPOSED` | Method called after `dispose()`. |
| `INIT_FAILED` | Rust/WASM runtime failed to initialize. |
| `UNKNOWN` | Unclassified internal or FFI failure. |

## Size Limits

`ImageLimits()` defaults to `20 MiB` (`20 * 1024 * 1024` bytes) and `40,000,000` pixels. Pass `ImageLimits.largest` (or custom values) to `ImageEditor.open` to raise limits up to the hard cap of `150 MiB` and `100,000,000` pixels. Plan on roughly 28 bytes of RAM per pixel during editing.

## Testing Status (Honest Platform Matrix)

| Platform / Check | Status | Notes |
|---|---|---|
| Rust unit tests (`cargo test`) & `cargo clippy` | **Tested & passing** | Verified on macOS host (`aarch64-apple-darwin`). |
| Dart unit & FFI tests (`flutter test`) | **Tested & passing** | Runs against compiled `libimg_edito_rust.dylib` on macOS. |
| macOS example build (`flutter build macos --debug`) | **Tested & passing** | Built via `cargokit` + Xcode on macOS. |
| Web build (`flutter build web` + `wasm-pack`) | **Tested by hand** | Editor used in Chrome-based browsers. |
| iOS | **Partly tested** | iPhone 17 simulator: brush, colour picker, crop, rotate. Release build made; no real device. |
| Android | **Build only** | Release APKs built; not run on a device or emulator. |
| Windows, Linux | **Not tested** | |

## License

MIT
