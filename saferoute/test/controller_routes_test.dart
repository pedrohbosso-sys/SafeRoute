import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:saferoute/controller/app_controller.dart';

void main() {
  test(
    'destino desconhecido não mantém rota antiga nem usa local padrão',
    () async {
      final controller = AppController(
        httpClient: MockClient((_) async => http.Response('', 503)),
      );
      controller.destination = const LatLng(-22.8, -47.2);
      controller.destinationName = 'Destino antigo';
      controller.routes = [
        RouteChoice(
          points: const [LatLng(-22.8, -47.2), LatLng(-22.7, -47.3)],
          km: 2,
          minutes: 5,
          safe: true,
        ),
      ];

      await expectLater(
        controller.searchDestination('lugar inexistente'),
        throwsA(isA<StateError>()),
      );

      expect(controller.destination, isNull);
      expect(controller.destinationName, isEmpty);
      expect(controller.routes, isEmpty);
      expect(controller.error, contains('Destino'));
      controller.dispose();
    },
  );

  test('falha no serviço de rotas não cria trajetos sintéticos', () async {
    final controller = AppController(
      httpClient: MockClient((_) async => http.Response('', 503)),
    );
    controller.destination = const LatLng(-22.8, -47.2);

    await controller.calculateRoutes();

    expect(controller.routes, isEmpty);
    expect(controller.error, contains('rotas indisponível'));
    controller.dispose();
  });

  test('geometria vazia não é aceita como rota segura', () async {
    final controller = AppController(
      httpClient: MockClient(
        (_) async => http.Response(
          '{"routes":[{"geometry":{"coordinates":[]},"distance":0,"duration":0}]}',
          200,
        ),
      ),
    );
    controller.destination = const LatLng(-22.8, -47.2);

    await controller.calculateRoutes();

    expect(controller.routes, isEmpty);
    expect(controller.error, contains('trajeto inválido'));
    controller.dispose();
  });

  test('rota válida usa a geometria retornada pelo serviço', () async {
    final controller = AppController(
      httpClient: MockClient(
        (_) async => http.Response(
          '{"routes":[{"geometry":{"coordinates":[[-47.3,-22.7],[-47.2,-22.8]]},"distance":2000,"duration":600}]}',
          200,
        ),
      ),
    );
    controller.destination = const LatLng(-22.8, -47.2);

    await controller.calculateRoutes();

    expect(controller.routes, hasLength(1));
    expect(controller.routes.single.points, hasLength(2));
    expect(controller.routes.single.km, 2);
    expect(controller.routes.single.safe, isTrue);
    controller.dispose();
  });

  test('trocar o modo de transporte invalida as rotas anteriores', () {
    final controller = AppController();
    controller.routes = [
      RouteChoice(
        points: const [LatLng(-22.7, -47.3), LatLng(-22.8, -47.2)],
        km: 2,
        minutes: 5,
        safe: true,
      ),
    ];

    controller.setTransportMode('moto');

    expect(controller.routes, isEmpty);
    expect(controller.selectedRoute, 0);
    controller.dispose();
  });

  test('não apresenta rota a pé como acessível para PCD', () async {
    var requestedRoute = false;
    final controller = AppController(
      httpClient: MockClient((_) async {
        requestedRoute = true;
        return http.Response('', 200);
      }),
    );
    controller.destination = const LatLng(-22.8, -47.2);
    controller.setTransportMode('pcd');

    await controller.calculateRoutes();

    expect(requestedRoute, isFalse);
    expect(controller.routes, isEmpty);
    expect(controller.error, contains('acessibilidade PCD'));
    controller.dispose();
  });

  test('logout encerra a navegação ativa', () async {
    final controller = AppController();
    controller.navigating = true;

    await controller.signOut();

    expect(controller.navigating, isFalse);
    controller.dispose();
  });

  test('navegação não inicia sem posição GPS atual', () async {
    final controller = AppController(
      httpClient: MockClient((_) async => http.Response('', 503)),
    );
    controller.destination = const LatLng(-22.8, -47.2);
    controller.routes = [
      RouteChoice(
        points: const [LatLng(-22.7, -47.3), LatLng(-22.8, -47.2)],
        km: 2,
        minutes: 5,
        safe: true,
      ),
    ];

    await expectLater(controller.startNavigation(), throwsA(isA<StateError>()));

    expect(controller.navigating, isFalse);
    controller.dispose();
  });
}
