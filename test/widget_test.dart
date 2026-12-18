import 'package:flutter_test/flutter_test.dart';
import 'package:smart_edit_studio/main.dart';

void main() {
  testWidgets('Smart Edit Studio home screen loads', (tester) async {
    await tester.pumpWidget(const SmartEditApp());
    expect(find.text('Smart Edit Studio'), findsOneWidget);
    expect(find.text('PHOTO TOOLS'), findsOneWidget);
    expect(find.text('PDF TOOLS'), findsOneWidget);
  });
}
