import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust/img_edito_rust.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => init());

  test('Can edit raw RGBA pixels', () async {
    final editor = await ImageEditor.fromRgba(
      width: 4,
      height: 4,
      pixels: Uint8List(4 * 4 * 4),
    );
    await editor.rotateRight();
    expect(editor.width, equals(4));
    expect(editor.height, equals(4));
    await editor.dispose();
  });
}
