import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/main.dart';

void main() {
  testWidgets('consulta anônima abre as áreas principais', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('SafeRoute'), findsOneWidget);
    expect(find.text('Acesso Rápido Anônimo (Emergência)'), findsOneWidget);

    await tester.ensureVisible(find.text('Acesso Rápido Anônimo (Emergência)'));
    await tester.tap(find.text('Acesso Rápido Anônimo (Emergência)'));
    await tester.pumpAndSettle();

    expect(find.text('Mapa'), findsOneWidget);
    expect(find.text('Rotas'), findsOneWidget);
    expect(find.text('Reportar'), findsOneWidget);
    expect(find.text('Comunidade'), findsOneWidget);
    expect(find.text('Perfil/PCD'), findsOneWidget);

    await tester.tap(find.text('Reportar'));
    await tester.pumpAndSettle();
    expect(find.text('Reportar Ocorrência'), findsOneWidget);

    await tester.tap(find.text('Rotas'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha de Rota Segura'), findsOneWidget);

    await tester.tap(find.text('Comunidade'));
    await tester.pumpAndSettle();
    expect(find.text('Comunidade & Histórico'), findsOneWidget);
  });
}
