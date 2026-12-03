import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferoute/main.dart';

void main() {
  testWidgets('shows the login screen without a saved session', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SafeRouteApp());
    await tester.pumpAndSettle();

    expect(find.text('SafeRoute'), findsOneWidget);
    expect(find.text('Entrar no SafeRoute'), findsOneWidget);
  });
}
