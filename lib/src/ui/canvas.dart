import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'controller.dart';
import 'crop_geometry.dart';

const _handleReach = 12.0;
const _minCrop = 8.0;

/// The image, its brush and crop overlay, zoom and panning.
///
/// Needs a bounded size from its parent.
class BlurEditorCanvas extends StatefulWidget {
  const BlurEditorCanvas({super.key, required this.controller});

  final BlurEditorController controller;

  @override
  State<BlurEditorCanvas> createState() => _BlurEditorCanvasState();
}

class _BlurEditorCanvasState extends State<BlurEditorCanvas> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();

  /// Brush path in screen pixels of the shown image.
  List<Offset> _stroke = [];
  int? _pointer;
  Offset _start = Offset.zero;
  Rect? _cropBase;
  CropHit? _cropHit;

  BlurEditorController get _c => widget.controller;

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  /// [scale] is screen pixels per image pixel.
  void _down(PointerDownEvent e, double scale, Size shown) {
    if (_pointer != null || _c.busy) return;
    final p = e.localPosition;
    if (_c.mode == BlurEditorMode.crop) {
      final area = _c.cropArea;
      final base = area == null ? null : _scale(area, scale);
      final hit = cropHit(base, p, _handleReach);
      // A press outside the frame cancels the crop.
      if (base != null && hit == null) return _c.cancelCrop();
      _cropBase = base;
      _cropHit = hit;
    } else if (_c.mode == BlurEditorMode.brush) {
      setState(() => _stroke = [p]);
    }
    _pointer = e.pointer;
    _start = p;
  }

  void _move(PointerMoveEvent e, double scale, Size shown) {
    if (e.pointer != _pointer) return;
    final p = e.localPosition;
    switch (_c.mode) {
      case BlurEditorMode.move:
        _pan(_horizontal, e.delta.dx);
        _pan(_vertical, e.delta.dy);
      case BlurEditorMode.crop:
        _c.cropArea = _scale(
          dragCrop(_cropBase, _cropHit, _start, p, shown),
          1 / scale,
        );
      case BlurEditorMode.brush:
        if (_stroke.isEmpty) return;
        if ((p - _stroke.last).distance < _c.settings.dotSize / 8) return;
        setState(() => _stroke = [..._stroke, p]);
    }
  }

  void _end(PointerEvent e, double scale) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final cancelled = e is PointerCancelEvent;
    if (_c.mode == BlurEditorMode.crop) {
      final area = _c.cropArea;
      // A click without a drag cancels the crop.
      if (cancelled ||
          area == null ||
          area.width * scale < _minCrop ||
          area.height * scale < _minCrop) {
        _c.cancelCrop();
      }
      return;
    }
    if (_stroke.isEmpty) return;
    final points = [
      for (final p in _stroke) StrokePoint(p.dx / scale, p.dy / scale),
    ];
    final radius = _c.settings.dotSize / 2 / scale;
    final done = cancelled ? Future<void>.value() : _c.paint(points, radius);
    // Keep the preview on screen until the real result is drawn.
    done.whenComplete(() {
      if (mounted) setState(() => _stroke = []);
    });
  }

  void _pan(ScrollController scroll, double delta) {
    if (!scroll.hasClients) return;
    scroll.jumpTo(
      (scroll.offset - delta).clamp(0.0, scroll.position.maxScrollExtent),
    );
  }

  Rect _scale(Rect r, double by) =>
      Rect.fromLTRB(r.left * by, r.top * by, r.right * by, r.bottom * by);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) {
      final image = _c.image;
      if (image == null) {
        return Center(
          child: _c.busy ? const CircularProgressIndicator() : null,
        );
      }
      return LayoutBuilder(
        builder: (context, box) {
          // Fit inside the box, never enlarging, then apply the zoom.
          final fit = [
            box.maxWidth / image.width,
            box.maxHeight / image.height,
            1.0,
          ].reduce((a, b) => a < b ? a : b);
          final scale = fit * _c.zoom;
          final shown = Size(image.width * scale, image.height * scale);
          return Center(
            child: SingleChildScrollView(
              controller: _vertical,
              physics: const NeverScrollableScrollPhysics(),
              child: SingleChildScrollView(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: MouseRegion(
                  cursor: _c.mode == BlurEditorMode.move
                      ? SystemMouseCursors.grab
                      : SystemMouseCursors.precise,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _down(e, scale, shown),
                    onPointerMove: (e) => _move(e, scale, shown),
                    onPointerUp: (e) => _end(e, scale),
                    onPointerCancel: (e) => _end(e, scale),
                    // Stops a parent scroll view from taking the drag.
                    child: GestureDetector(
                      onPanStart: (_) {},
                      child: CustomPaint(
                        size: shown,
                        painter: _EditorPainter(
                          image: image,
                          stroke: _stroke,
                          settings: _c.settings,
                          crop: _c.cropArea == null
                              ? null
                              : _scale(_c.cropArea!, scale),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _EditorPainter extends CustomPainter {
  _EditorPainter({
    required this.image,
    required this.stroke,
    required this.settings,
    required this.crop,
  });

  final ui.Image image;
  final List<Offset> stroke;
  final BlurEditorSettings settings;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    if (stroke.isNotEmpty) {
      if (settings.blurEnabled) {
        _paintStroke(canvas, Colors.white.withValues(alpha: 0.45));
      }
      if (settings.opacity > 0) {
        _paintStroke(
          canvas,
          settings.color.withValues(alpha: settings.opacity),
        );
      }
    }
    final area = crop;
    if (area != null && !area.isEmpty) _paintCrop(canvas, size, area);
  }

  void _paintStroke(Canvas canvas, Color color) {
    final paint = Paint()..color = color;
    if (stroke.length == 1) {
      canvas.drawCircle(stroke.first, settings.dotSize / 2, paint);
      return;
    }
    final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
    for (final p in stroke.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = settings.dotSize
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _paintCrop(Canvas canvas, Size size, Rect area) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(area),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );
    final white = Paint()..color = Colors.white;
    final line = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke;
    canvas.drawRect(
      area,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // Eight handles: the corners and the middle of each side.
    for (final x in [area.left, area.center.dx, area.right]) {
      for (final y in [area.top, area.center.dy, area.bottom]) {
        if (x == area.center.dx && y == area.center.dy) continue;
        final handle = Rect.fromCenter(
          center: Offset(x, y),
          width: 10,
          height: 10,
        );
        canvas
          ..drawRect(handle, white)
          ..drawRect(handle, line);
      }
    }
  }

  @override
  bool shouldRepaint(_EditorPainter old) =>
      old.image != image ||
      old.stroke != stroke ||
      old.settings != settings ||
      old.crop != crop;
}
