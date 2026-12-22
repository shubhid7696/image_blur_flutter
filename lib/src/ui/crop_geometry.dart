import 'dart:math' as math;
import 'dart:ui';

/// What part of the crop frame a drag started on.
class CropHit {
  final bool left, top, right, bottom, move;
  const CropHit({
    this.left = false,
    this.top = false,
    this.right = false,
    this.bottom = false,
    this.move = false,
  });
}

/// The handle or inside of [area] under [p], or null when [p] is outside it.
CropHit? cropHit(Rect? area, Offset p, double reach) {
  if (area == null || !area.inflate(reach).contains(p)) return null;
  final dl = (p.dx - area.left).abs(), dr = (p.dx - area.right).abs();
  final dt = (p.dy - area.top).abs(), db = (p.dy - area.bottom).abs();
  final left = dl <= reach && dl <= dr, right = dr <= reach && dr < dl;
  final top = dt <= reach && dt <= db, bottom = db <= reach && db < dt;
  return left || right || top || bottom
      ? CropHit(left: left, top: top, right: right, bottom: bottom)
      : const CropHit(move: true);
}

/// The frame after dragging from [start] to [p], kept inside [bounds].
///
/// With no [hit] a new frame is drawn from [start].
Rect dragCrop(Rect? base, CropHit? hit, Offset start, Offset p, Size bounds) {
  final q = Offset(
    p.dx.clamp(0.0, bounds.width),
    p.dy.clamp(0.0, bounds.height),
  );
  if (base == null || hit == null) return Rect.fromPoints(start, q);
  if (hit.move) {
    final left = math.max(
      0.0,
      math.min(bounds.width - base.width, base.left + p.dx - start.dx),
    );
    final top = math.max(
      0.0,
      math.min(bounds.height - base.height, base.top + p.dy - start.dy),
    );
    return Offset(left, top) & base.size;
  }
  return Rect.fromPoints(
    Offset(hit.left ? q.dx : base.left, hit.top ? q.dy : base.top),
    Offset(hit.right ? q.dx : base.right, hit.bottom ? q.dy : base.bottom),
  );
}
