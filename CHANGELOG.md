## 0.1.0

* Initial release wrapping `image_blur` (`v0.3.0`) via `flutter_rust_bridge` 2.x.
* Added `ImageEditor` with `open`, `fromRgba`, `prepare`, `preview`, `blur`, `applyStroke`, `applyStrokes`, `rotateLeft`, `rotateRight`, `crop`, `undo`, `reset`, `setMaxLayers`, `export`, and `dispose`.
* Added one-shot helpers `blurImage`, `blurRgba`, and `blurBrush`.
* Added `ImageEditorException` with stable `ImageErrorCodes` across all platforms.
