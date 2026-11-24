import 'package:flutter_test/flutter_test.dart';
import 'package:hub_me/main.dart';

void main() {
  testWidgets("l'app si avvia anche senza chiavi", (tester) async {
    await tester.pumpWidget(const HubMeApp());
    expect(find.text('Hub-ME'), findsOneWidget);
    expect(find.text('Google Sign-In'), findsOneWidget);
  });
}
