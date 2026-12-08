import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saferoute/main.dart';

void main() {
  testWidgets('renderiza tela de login e navega em modo anônimo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SafeRouteApp());
    await tester.pumpAndSettle();

    expect(find.text('SafeRoute'), findsOneWidget);
    expect(find.text('Entrar no SafeRoute'), findsOneWidget);
    expect(find.text('Acesso Rápido Anônimo (Emergência)'), findsOneWidget);

    await tester.ensureVisible(find.text('Acesso Rápido Anônimo (Emergência)'));
    await tester.tap(find.text('Acesso Rápido Anônimo (Emergência)'));
    await tester.pumpAndSettle();

    expect(find.text('Mapa'), findsOneWidget);
    expect(find.text('Rotas'), findsOneWidget);
    expect(find.text('Reportar'), findsOneWidget);
    expect(find.text('Comunidade'), findsOneWidget);
    expect(find.text('Perfil/PCD'), findsOneWidget);

    await tester.tap(find.text('Perfil/PCD'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil & Acessibilidade'), findsOneWidget);
    expect(find.text('Alto Contraste'), findsOneWidget);
  });
}
