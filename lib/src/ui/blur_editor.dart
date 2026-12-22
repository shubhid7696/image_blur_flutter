
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../errors.dart';
import '../image_editor.dart';
import '../models.dart';
import 'canvas.dart';
import 'color_picker.dart';
import 'controller.dart';
import 'strings.dart';

/// A complete image editor, the counterpart of React's `<BlurEditor>`.
///
/// Needs a bounded height from its parent.
class BlurEditor extends StatefulWidget {
  const BlurEditor({
    super.key,
    required this.bytes,
    this.sigma = 12,
    this.onSave,
    this.onError,
    this.errorMessages = const {},
    this.allowLargeImages = false,
    this.defaultOptionsVisible = true,
  });

  /// PNG, JPEG or WebP file. A new list opens a new image.
  final Uint8List bytes;

  /// Starting blur level, `1..50`.
  final double sigma;
  final void Function(ExportedImage image)? onSave;
  final void Function(ImageEditorException error)? onError;

  /// Your own text per error code, for other languages.
  final Map<String, String> errorMessages;
  final bool allowLargeImages;
  final bool defaultOptionsVisible;

  @override
  State<BlurEditor> createState() => _BlurEditorState();
}

class _BlurEditorState extends State<BlurEditor> {
  late final _c = BlurEditorController(
    settings: BlurEditorSettings(blurLevel: widget.sigma),
    allowLargeImages: widget.allowLargeImages,
    onError: (e) => widget.onError?.call(e),
  );
  late bool _options = widget.defaultOptionsVisible;

  @override
  void initState() {
    super.initState();
    _c.open(widget.bytes);
  }

  @override
  void didUpdateWidget(BlurEditor old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _c.open(widget.bytes);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final image = await _c.save();
    if (image != null) widget.onSave?.call(image);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _c.undo,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _c.undo,
      const SingleActivator(LogicalKeyboardKey.escape): _c.cancelCrop,
      const SingleActivator(LogicalKeyboardKey.enter): _c.applyCrop,
    },
    child: Focus(
      autofocus: true,
      child: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: BlurEditorCanvas(controller: _c)),
            if (_c.largeImageBytes case final bytes?)
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(EditorStrings.largeImage(bytes)),
                  OutlinedButton(
                    onPressed: _c.openLargeImage,
                    child: const Text(EditorStrings.openAnyway),
                  ),
                ],
              ),
            if (_c.error case final error?)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    widget.errorMessages[error.code] ?? error.message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            _toolbar(context),
            if (_options) ...[const SizedBox(height: 8), _optionsRow(context)],
          ],
        ),
      ),
    ),
  );

  Widget _button(String label, VoidCallback? onPressed, {bool? selected}) =>
      selected == true
      ? FilledButton(onPressed: onPressed, child: Text(label))
      : OutlinedButton(onPressed: onPressed, child: Text(label));

  Widget _toolbar(BuildContext context) {
    final idle = _c.ready && !_c.busy;
    final cropping = _c.mode == BlurEditorMode.crop;
    final moving = _c.mode == BlurEditorMode.move;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _button(
          _options ? EditorStrings.hideOptions : EditorStrings.showOptions,
          () => setState(() => _options = !_options),
        ),
        _button(EditorStrings.rotateLeft, idle ? _c.rotateLeft : null),
        _button(EditorStrings.rotateRight, idle ? _c.rotateRight : null),
        _button(
          EditorStrings.crop,
          idle
              ? () => _c.setMode(
                  cropping ? BlurEditorMode.brush : BlurEditorMode.crop,
                )
              : null,
          selected: cropping,
        ),
        if (cropping) ...[
          _button(
            EditorStrings.applyCrop,
            _c.cropArea == null ? null : _c.applyCrop,
          ),
          _button(EditorStrings.cancel, _c.cancelCrop),
        ],
        _button(EditorStrings.undo, _c.canUndo ? _c.undo : null),
        _button(EditorStrings.reset, _c.canReset ? _c.reset : null),
        _button(EditorStrings.save, idle ? _save : null),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: EditorStrings.zoomOut,
              onPressed: _c.ready && _c.zoom > 1 ? _c.zoomOut : null,
              icon: const Icon(Icons.zoom_out),
            ),
            TextButton(
              onPressed: _c.zoom == 1 ? null : _c.resetZoom,
              child: Text('${(_c.zoom * 100).round()}%'),
            ),
            IconButton(
              tooltip: EditorStrings.zoomIn,
              onPressed: _c.ready && _c.zoom < 4 ? _c.zoomIn : null,
              icon: const Icon(Icons.zoom_in),
            ),
            if (_c.zoom > 1)
              _button(
                moving ? EditorStrings.paint : EditorStrings.move,
                () => _c.setMode(
                  moving ? BlurEditorMode.brush : BlurEditorMode.move,
                ),
                selected: moving,
              ),
          ],
        ),
        Text(
          EditorStrings.undoHint(ImageEditor.undoLimit),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _optionsRow(BuildContext context) {
    final s = _c.settings;
    void set(BlurEditorSettings next) => _c.updateSettings(next);
    Widget slider(
      String label,
      double value,
      double min,
      double max,
      ValueChanged<double>? onChanged,
    ) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        SizedBox(
          width: 160,
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            semanticFormatterCallback: (v) => '$label ${v.round()}',
            onChanged: onChanged,
          ),
        ),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        slider(
          EditorStrings.dotSize(s.dotSize.round()),
          s.dotSize,
          4,
          80,
          (v) => set(s.copyWith(dotSize: v.roundToDouble())),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: s.blurEnabled,
              semanticLabel: EditorStrings.blur,
              onChanged: (v) => set(s.copyWith(blurEnabled: v)),
            ),
            const Text(EditorStrings.blur),
          ],
        ),
        slider(
          EditorStrings.blurLevel(s.blurLevel.round()),
          s.blurLevel,
          1,
          50,
          s.blurEnabled
              ? (v) => set(s.copyWith(blurLevel: v.roundToDouble()))
              : null,
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final color = await showBrushColorPicker(context, s.color);
            if (mounted) set(_c.settings.copyWith(color: color));
          },
          icon: Icon(Icons.circle, color: s.color),
          label: const Text(EditorStrings.colour),
        ),
        slider(
          EditorStrings.opacity((s.opacity * 100).round()),
          s.opacity,
          0,
          1,
          (v) => set(s.copyWith(opacity: v)),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(EditorStrings.maxLayers),
            const SizedBox(width: 8),
            DropdownButton<int>(
              value: s.maxLayers,
              items: [
                for (final n in [1, 2, 3])
                  DropdownMenuItem(value: n, child: Text('$n')),
              ],
              onChanged: (v) => set(s.copyWith(maxLayers: v)),
            ),
          ],
        ),
      ],
    );
  }
}
