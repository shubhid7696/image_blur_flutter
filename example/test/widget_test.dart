import 'package:flutter_test/flutter_test.dart';
import 'package:img_edito_rust_example/main.dart';

void main() {
  testWidgets('ExampleApp renders title and action buttons', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(find.text('img_edito_rust Example'), findsOneWidget);
    expect(find.text('Blur'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });
}
