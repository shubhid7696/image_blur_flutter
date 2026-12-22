import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust/src/ui/crop_geometry.dart';

void main() {
  const bounds = Size(100, 80);
  const base = Rect.fromLTRB(20, 20, 60, 50);

  test('drawing a new frame stays inside the image', () {
    final r = dragCrop(
      null,
      null,
      const Offset(90, 70),
      const Offset(200, -5),
      bounds,
    );
    expect(r, const Rect.fromLTRB(90, 0, 100, 70));
  });

  test('dragging a corner resizes, dragging inside moves', () {
    final corner = cropHit(base, const Offset(61, 51), 12)!;
    expect(corner.right && corner.bottom, isTrue);
    expect(
      dragCrop(
        base,
        corner,
        const Offset(61, 51),
        const Offset(80, 70),
        bounds,
      ),
      const Rect.fromLTRB(20, 20, 80, 70),
    );
    final inside = cropHit(base, const Offset(40, 35), 12)!;
    expect(inside.move, isTrue);
    expect(
      dragCrop(
        base,
        inside,
        const Offset(40, 35),
        const Offset(500, 35),
        bounds,
      ),
      const Rect.fromLTRB(60, 20, 100, 50),
    );
  });

  test('a press outside hits nothing', () {
    expect(cropHit(base, const Offset(95, 75), 12), isNull);
  });
}
