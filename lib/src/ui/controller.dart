import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../constants.dart';
import '../errors.dart';
import '../image_editor.dart';
import '../models.dart';

/// What a drag on the image does.
enum BlurEditorMode { brush, crop, move }

/// Brush options. The defaults match the React wrapper.
@immutable
class BlurEditorSettings {
  /// Brush diameter in screen pixels.
  final double dotSize;
  final bool blurEnabled;
  final double blurLevel;
  final ui.Color color;

  /// Colour opacity, `0..1`. Zero paints blur only.
  final double opacity;

  /// How many strokes can stack on one pixel, `1..3`.
  final int maxLayers;

  const BlurEditorSettings({
    this.dotSize = 24,
    this.blurEnabled = true,
    this.blurLevel = 12,
    this.color = const ui.Color(0xFFFF0000),
    this.opacity = 0.4,
    this.maxLayers = ImageConstants.defaultMaxLayers,
  });

  BlurEditorSettings copyWith({
    double? dotSize,
    bool? blurEnabled,
    double? blurLevel,
    ui.Color? color,
    double? opacity,
    int? maxLayers,
  }) => BlurEditorSettings(
    dotSize: dotSize ?? this.dotSize,
    blurEnabled: blurEnabled ?? this.blurEnabled,
    blurLevel: blurLevel ?? this.blurLevel,
    color: color ?? this.color,
    opacity: opacity ?? this.opacity,
    maxLayers: maxLayers ?? this.maxLayers,
  );
}

/// State and actions of an image editor, the counterpart of `useBlurEditor`.
class BlurEditorController extends ChangeNotifier {
  BlurEditorController({
    this._settings = const BlurEditorSettings(),
    this.allowLargeImages = false,
    this.onError,
  });

  static const List<double> zoomSteps = [1, 1.5, 2, 3, 4];

  /// Open images over the default limits without asking first.
  final bool allowLargeImages;

  /// Called with every failure.
  final void Function(ImageEditorException error)? onError;

  ImageEditor? _editor;
  Uint8List? _original;
  Uint8List? _heldBack;
  ui.Image? _image;
  BlurEditorSettings _settings;
  BlurEditorMode _mode = BlurEditorMode.brush;
  ui.Rect? _cropArea;
  double _zoom = 1;
  int _pending = 0;
  int _generation = 0;
  ImageEditorException? _error;
  Future<void> _queue = Future<void>.value();
  bool _disposed = false;

  /// The picture to draw.
  ui.Image? get image => _image;
  BlurEditorSettings get settings => _settings;
  BlurEditorMode get mode => _mode;

  /// Crop frame in image pixels.
  ui.Rect? get cropArea => _cropArea;
  double get zoom => _zoom;
  bool get ready => _editor != null;
  bool get busy => _pending > 0;
  bool get canUndo => _editor?.canUndo ?? false;
  bool get canReset => _editor?.canReset ?? false;
  ImageEditorException? get error => _error;

  /// Size in bytes of an image held back for being large, else null.
  int? get largeImageBytes => _heldBack?.length;

  /// Replaces the current image with [bytes] (PNG, JPEG or WebP).
  Future<void> open(Uint8List bytes) {
    final generation = ++_generation;
    _heldBack = null;
    _original = null;
    _image?.dispose();
    _image = null;
    _editor?.dispose();
    _editor = null;
    _cropArea = null;
    _mode = BlurEditorMode.brush;
    _zoom = 1;
    return _load(bytes, allowLargeImages, generation);
  }

  /// Opens the image that was held back for being large.
  Future<void> openLargeImage() {
    final bytes = _heldBack;
    if (bytes == null) return Future<void>.value();
    _heldBack = null;
    return _load(bytes, true, _generation);
  }

  Future<void> _load(Uint8List bytes, bool large, int generation) =>
      _run(() async {
        if (generation != _generation) return;
        final ImageEditor editor;
        try {
          editor = await ImageEditor.open(
            bytes,
            limits: large ? ImageLimits.largest : null,
          );
        } on ImageEditorException catch (e) {
          final tooBig =
              e.code == ImageErrorCodes.inputTooLarge ||
              e.code == ImageErrorCodes.tooManyPixels;
          if (!tooBig || large) rethrow;
          if (generation == _generation) _heldBack = bytes;
          return;
        }
        if (generation != _generation) {
          await editor.dispose();
          return;
        }
        if (_settings.maxLayers != ImageConstants.defaultMaxLayers) {
          await editor.setMaxLayers(_settings.maxLayers);
        }
        _editor = editor;
        _original = bytes;
        await _refresh(editor);
      });

  Future<void> _refresh(ImageEditor editor) async {
    // shortcut: redraws the whole frame after each edit; apply the returned
    // patch instead if large images feel slow.
    final frame = await editor.preview();
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final next = await done.future;
    if (_disposed || !identical(editor, _editor)) {
      next.dispose();
      return;
    }
    _image?.dispose();
    _image = next;
  }

  /// Runs [task] after the ones already queued.
  Future<void> _run(Future<void> Function() task) {
    _pending++;
    _error = null;
    _notify();
    return _queue = _queue.then((_) async {
      try {
        if (!_disposed) await task();
      } on ImageEditorException catch (e) {
        _fail(e);
      } catch (e) {
        _fail(
          ImageEditorException(
            code: ImageErrorCodes.unknown,
            message: e.toString(),
          ),
        );
      } finally {
        _pending--;
        _notify();
      }
    });
  }

  void _fail(ImageEditorException e) {
    _error = e;
    onError?.call(e);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _edit(Future<Object?> Function(ImageEditor editor) change) {
    if (!ready) return Future<void>.value();
    return _run(() async {
      final editor = _editor;
      if (editor == null) return;
      await change(editor);
      await _refresh(editor);
    });
  }

  /// Leaves crop mode; any other action cancels an unfinished crop.
  void cancelCrop() {
    if (_mode != BlurEditorMode.crop) return;
    _mode = BlurEditorMode.brush;
    _cropArea = null;
    _notify();
  }

  void setMode(BlurEditorMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _cropArea = null;
    _notify();
  }

  set cropArea(ui.Rect? area) {
    _cropArea = area;
    _notify();
  }

  void updateSettings(BlurEditorSettings next) {
    final layersChanged = next.maxLayers != _settings.maxLayers;
    _settings = next;
    cancelCrop();
    _notify();
    if (layersChanged) _edit((e) => e.setMaxLayers(next.maxLayers));
  }

  /// Blurs the whole image with the current blur level.
  Future<void> blurAll() {
    cancelCrop();
    return _edit((e) => e.blur(_settings.blurLevel));
  }

  /// Paints along [points] (image pixels) with the current brush settings.
  Future<void> paint(List<StrokePoint> points, double radius) {
    if (points.isEmpty) return Future<void>.value();
    final s = _settings;
    if (!s.blurEnabled && s.opacity <= 0) return Future<void>.value();
    return _edit(
      (e) => e.applyStroke(
        BrushStroke(
          points: points,
          radius: radius,
          blur: s.blurEnabled ? s.blurLevel : 0,
          color: BrushColor.fromRgbInt(s.color.toARGB32()),
          opacity: s.opacity,
        ),
      ),
    );
  }

  Future<void> rotateLeft() {
    cancelCrop();
    return _edit((e) => e.rotateLeft());
  }

  Future<void> rotateRight() {
    cancelCrop();
    return _edit((e) => e.rotateRight());
  }

  Future<void> applyCrop() {
    final area = _cropArea;
    final image = _image;
    if (area == null || image == null) return Future<void>.value();
    final left = area.left.round().clamp(0, image.width);
    final top = area.top.round().clamp(0, image.height);
    final width = area.right.round().clamp(0, image.width) - left;
    final height = area.bottom.round().clamp(0, image.height) - top;
    if (width <= 0 || height <= 0) return Future<void>.value();
    cancelCrop();
    return _edit((e) => e.crop(x: left, y: top, width: width, height: height));
  }

  Future<void> undo() {
    if (!canUndo) return Future<void>.value();
    cancelCrop();
    return _edit((e) => e.undo());
  }

  Future<void> reset() {
    if (!canReset) return Future<void>.value();
    cancelCrop();
    return _edit((e) => e.reset());
  }

  void _setZoom(double zoom) {
    if (zoom == _zoom) return;
    _zoom = zoom;
    _cropArea = null;
    if (_mode == BlurEditorMode.crop || zoom == 1) {
      _mode = BlurEditorMode.brush;
    }
    _notify();
  }

  void zoomIn() =>
      _setZoom(zoomSteps.firstWhere((z) => z > _zoom, orElse: () => _zoom));

  void zoomOut() =>
      _setZoom(zoomSteps.lastWhere((z) => z < _zoom, orElse: () => _zoom));

  void resetZoom() => _setZoom(1);

  /// The edited file in its original format, or null if it could not be made.
  ///
  /// An unedited image is returned byte for byte.
  Future<ExportedImage?> save() async {
    cancelCrop();
    ExportedImage? result;
    await _run(() async {
      final editor = _editor;
      final original = _original;
      if (editor == null || original == null) return;
      final mime = editor.mimeType;
      result = !editor.canReset && mime != null
          ? ExportedImage(bytes: original, mimeType: mime)
          : await editor.export();
    });
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    _image?.dispose();
    _editor?.dispose();
    super.dispose();
  }
}
