import 'package:flutter_test/flutter_test.dart';
import 'package:organizer_app/main.dart';

void main() {
  testWidgets('App loads', (WidgetTester tester) async {
    await tester.pumpWidget(const OrganizerApp());
    expect(find.text('Downloads'), findsOneWidget);
  });
}
