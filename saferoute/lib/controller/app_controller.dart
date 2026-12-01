import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../model/ocorrencia.dart';

const mapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');
const mapboxConfigured =
    mapboxToken != '' && mapboxToken != 'PUT_YOUR_MAPBOX_ACCESS_TOKEN_HERE';

class RouteChoice {
  const RouteChoice({
    required this.points,
    required this.km,
    required this.minutes,
    required this.safe,
  });
  final List<LatLng> points;
  final double km;
  final int minutes;
  final bool safe;
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperatureC,
    required this.precipitationMm,
    required this.precipitationProbability,
    required this.weatherCode,
    required this.observedAt,
  });

  final double temperatureC;
  final double precipitationMm;
  final int precipitationProbability;
  final int weatherCode;
  final DateTime observedAt;

  bool get rainAlert =>
      precipitationMm > 0 ||
      precipitationProbability >= 60 ||
      (weatherCode >= 51 && weatherCode <= 67) ||
      (weatherCode >= 80 && weatherCode <= 82) ||
      weatherCode >= 95;

  String get description => switch (weatherCode) {
    0 => 'Céu limpo',
    1 => 'Predominantemente aberto',
    2 => 'Parcialmente nublado',
    3 => 'Nublado',
    45 || 48 => 'Neblina',
    >= 51 && <= 55 => 'Garoa',
    >= 56 && <= 57 => 'Garoa congelante',
    >= 61 && <= 65 => 'Chuva',
    >= 66 && <= 67 => 'Chuva congelante',
    >= 71 && <= 77 => 'Neve',
    >= 80 && <= 82 => 'Pancadas de chuva',
    >= 85 && <= 86 => 'Pancadas de neve',
    >= 95 => 'Trovoada',
    _ => 'Condição não identificada',
  };
}

class FloodHotspot {
  const FloodHotspot({
    required this.location,
    required this.reportCount,
    required this.latestReport,
  });

  final LatLng location;
  final int reportCount;
  final DateTime latestReport;
}

class _HotspotCluster {
  _HotspotCluster(Ocorrencia incident)
    : latitude = incident.local!.latitude,
      longitude = incident.local!.longitude,
      reportCount = 1,
      latestReport = incident.dataOcorrencia;

  double latitude;
  double longitude;
  int reportCount;
  DateTime latestReport;

  void add(Ocorrencia incident) {
    latitude =
        (latitude * reportCount + incident.local!.latitude) / (reportCount + 1);
    longitude =
        (longitude * reportCount + incident.local!.longitude) /
        (reportCount + 1);
    reportCount++;
    if (incident.dataOcorrencia.isAfter(latestReport)) {
      latestReport = incident.dataOcorrencia;
    }
  }
}

class AppController extends ChangeNotifier {
  AppController({
    this.auth,
    this.firestore,
    this.storage,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final FirebaseStorage? storage;
  final http.Client _httpClient;
  static const fallback = LatLng(-22.7371, -47.3331);

  LatLng position = fallback;
  bool locationAvailable = false;
  LatLng? destination;
  String destinationName = '';
  List<Ocorrencia> incidents = [];
  List<FloodHotspot> floodHotspots = [];
  List<RouteChoice> routes = [];
  WeatherSnapshot? weather;
  bool weatherBusy = false;
  String? weatherError;
  bool busy = false;
  String? error;
  int selectedRoute = 0;
  bool navigating = false;
  bool mapLayerVisible = true;
  bool routesLayerVisible = true;
  bool detourLayerVisible = true;
  bool hotspotsLayerVisible = true;
  StreamSubscription<Position>? _positionSubscription;
  Timer? _weatherTimer;
  String? _savedRouteId;

  bool get authenticated => auth?.currentUser != null;
  String? get userId => auth?.currentUser?.uid;
  bool get configured => auth != null && firestore != null;

  Future<void> start() async {
    await locate(updateWeather: false);
    await Future.wait([loadIncidents(), refreshWeather()]);
    _weatherTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => refreshWeather(),
    );
  }

  Future<void> locate({bool updateWeather = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final value = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      position = LatLng(value.latitude, value.longitude);
      locationAvailable = true;
      notifyListeners();
      if (updateWeather) await refreshWeather();
    } catch (_) {
      // The map remains usable around the initial service area.
    }
  }

  Future<void> refreshWeather() async {
    weatherBusy = true;
    weatherError = null;
    notifyListeners();
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': position.latitude.toString(),
        'longitude': position.longitude.toString(),
        'current': 'temperature_2m,precipitation,weather_code',
        'hourly': 'precipitation_probability',
        'forecast_days': '1',
        'timezone': 'auto',
      });
      final response = await _httpClient
          .get(uri)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw StateError('Serviço de clima indisponível.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>;
      final hourly = data['hourly'] as Map<String, dynamic>;
      final times = (hourly['time'] as List).cast<String>();
      final probabilities = (hourly['precipitation_probability'] as List)
          .cast<num>();
      final currentTime = DateTime.parse(current['time'] as String);
      var nearestHour = 0;
      for (var index = 1; index < times.length; index++) {
        if (DateTime.parse(times[index]).difference(currentTime).abs() <
            DateTime.parse(times[nearestHour]).difference(currentTime).abs()) {
          nearestHour = index;
        }
      }
      weather = WeatherSnapshot(
        temperatureC: (current['temperature_2m'] as num).toDouble(),
        precipitationMm: (current['precipitation'] as num).toDouble(),
        precipitationProbability: probabilities[nearestHour].toInt(),
        weatherCode: (current['weather_code'] as num).toInt(),
        observedAt: currentTime,
      );
    } catch (e) {
      weatherError = 'Não foi possível atualizar o clima: $e';
    } finally {
      weatherBusy = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) async {
    if (auth == null) {
      throw StateError('Configure o Firebase para entrar.');
    }
    await auth!.signInWithEmailAndPassword(email: email, password: password);
    notifyListeners();
    await loadIncidents();
  }

  Future<void> signUp(String name, String email, String password) async {
    if (auth == null) {
      throw StateError('Configure o Firebase para cadastrar.');
    }
    final credential = await auth!.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await credential.user?.updateDisplayName(name);
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    if (auth == null) {
      throw StateError('Configure o Firebase para recuperar a senha.');
    }
    await auth!.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async {
    await auth?.signOut();
    notifyListeners();
  }

  Future<void> loadIncidents() async {
    if (firestore == null) return;
    try {
      final snapshot = await firestore!
          .collection('ocorrencias')
          .orderBy('data_ocorrencia', descending: true)
          .limit(500)
          .get();
      final allIncidents = snapshot.docs.map((document) {
        final data = document.data();
        data['id'] = document.id;
        return Ocorrencia.fromJson(data);
      }).toList();
      incidents = allIncidents.where((item) => item.ativa).toList();
      floodHotspots = _findFloodHotspots(allIncidents);
      error = null;
    } catch (e) {
      error = 'Não foi possível carregar as ocorrências: $e';
    }
    notifyListeners();
  }

  List<FloodHotspot> _findFloodHotspots(List<Ocorrencia> values) {
    final clusters = <_HotspotCluster>[];
    for (final incident in values.where(
      (item) =>
          (item.tipo == 'alagamento' || item.tipo == 'enchente') &&
          item.local != null,
    )) {
      final cluster = clusters.cast<_HotspotCluster?>().firstWhere(
        (candidate) =>
            candidate != null &&
            const Distance().as(
                  LengthUnit.Meter,
                  LatLng(candidate.latitude, candidate.longitude),
                  LatLng(incident.local!.latitude, incident.local!.longitude),
                ) <
                300,
        orElse: () => null,
      );
      if (cluster == null) {
        clusters.add(_HotspotCluster(incident));
      } else {
        cluster.add(incident);
      }
    }
    return clusters
        .where((cluster) => cluster.reportCount >= 2)
        .map(
          (cluster) => FloodHotspot(
            location: LatLng(cluster.latitude, cluster.longitude),
            reportCount: cluster.reportCount,
            latestReport: cluster.latestReport,
          ),
        )
        .toList();
  }

  Future<bool> report({
    required String type,
    required String description,
    required LatLng point,
    required int severity,
    Uint8List? photoBytes,
  }) async {
    if (!authenticated) throw StateError('Entre para publicar ocorrências.');
    if (firestore == null) {
      throw StateError('Configure o Firebase para publicar ocorrências.');
    }
    if (!locationAvailable && point == fallback) {
      throw StateError(
        'Ative o GPS ou ajuste as coordenadas antes de publicar.',
      );
    }
    final now = DateTime.now().toUtc();
    final occurrence = firestore!.collection('ocorrencias').doc();
    await occurrence.set({
      'usuario_id': userId,
      'tipo': type,
      'descricao': description,
      'gravidade': severity,
      'data_ocorrencia': Timestamp.fromDate(now),
      'validade': Timestamp.fromDate(
        now.add(Duration(hours: severity == 3 ? 4 : 2)),
      ),
      'status': 'ativa',
      'local': {
        'id': occurrence.id,
        'endereco':
            '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
        'latitude': point.latitude,
        'longitude': point.longitude,
      },
      'confirmacoes': <String, bool>{},
    });
    var photoSaved = true;
    if (photoBytes != null) {
      if (storage == null) {
        photoSaved = false;
      } else {
        try {
          final photo = storage!.ref(
            'incident-photos/$userId/${occurrence.id}.jpg',
          );
          await photo.putData(
            photoBytes,
            SettableMetadata(contentType: 'image/jpeg'),
          );
          await occurrence.update({'foto_url': await photo.getDownloadURL()});
        } catch (_) {
          photoSaved = false;
        }
      }
    }
    await loadIncidents();
    return photoSaved;
  }

  Future<void> confirm(Ocorrencia incident, bool exists) async {
    if (!authenticated) throw StateError('Entre para confirmar ocorrências.');
    if (incident.usuarioId == userId) {
      throw StateError('Você não pode confirmar sua própria ocorrência.');
    }
    if (firestore == null) {
      throw StateError('Configure o Firebase para confirmar ocorrências.');
    }
    final reference = firestore!.collection('ocorrencias').doc(incident.id);
    await firestore!.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw StateError('Esta ocorrência não está mais disponível.');
      }
      final confirmations = Map<String, dynamic>.from(
        snapshot.data()?['confirmacoes'] as Map? ?? {},
      );
      confirmations[userId!] = exists;
      transaction.update(reference, {'confirmacoes': confirmations});
    });
    await loadIncidents();
  }

  Future<void> searchDestination(String query) async {
    if (!mapboxConfigured) {
      throw StateError(
        'Configure MAPBOX_ACCESS_TOKEN para pesquisar destinos.',
      );
    }
    final uri = Uri.https(
      'api.mapbox.com',
      '/geocoding/v5/mapbox.places/${Uri.encodeComponent(query)}.json',
      {
        'access_token': mapboxToken,
        'language': 'pt',
        'limit': '1',
        'proximity': '${position.longitude},${position.latitude}',
      },
    );
    final response = await _httpClient.get(uri);
    if (response.statusCode != 200) {
      throw StateError('Falha na busca de destino.');
    }
    final features =
        (jsonDecode(response.body) as Map<String, dynamic>)['features'] as List;
    if (features.isEmpty) throw StateError('Destino não encontrado.');
    final feature = features.first as Map<String, dynamic>;
    final center = feature['center'] as List;
    destination = LatLng(
      (center[1] as num).toDouble(),
      (center[0] as num).toDouble(),
    );
    destinationName = feature['place_name'] as String;
    notifyListeners();
    await calculateRoutes();
  }

  Future<void> calculateRoutes() async {
    final target = destination;
    if (target == null || !mapboxConfigured) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final uri = Uri.https(
        'api.mapbox.com',
        '/directions/v5/mapbox/driving/${position.longitude},${position.latitude};${target.longitude},${target.latitude}',
        {
          'access_token': mapboxToken,
          'alternatives': 'true',
          'geometries': 'geojson',
          'overview': 'full',
          'steps': 'false',
        },
      );
      final response = await _httpClient.get(uri);
      if (response.statusCode != 200) {
        throw StateError('Serviço de rotas indisponível.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (data['routes'] as List).cast<Map<String, dynamic>>();
      routes =
          results.map((item) {
            final geometry = item['geometry'] as Map<String, dynamic>;
            final coordinates = (geometry['coordinates'] as List).cast<List>();
            final points = coordinates
                .map(
                  (p) => LatLng(
                    (p[1] as num).toDouble(),
                    (p[0] as num).toDouble(),
                  ),
                )
                .toList();
            return RouteChoice(
              points: points,
              km: (item['distance'] as num).toDouble() / 1000,
              minutes: ((item['duration'] as num).toDouble() / 60).round(),
              safe: !_crossesIncident(points),
            );
          }).toList()..sort((a, b) {
            if (a.safe != b.safe) return a.safe ? -1 : 1;
            return a.minutes.compareTo(b.minutes);
          });
      selectedRoute = 0;
      if (routes.isEmpty) error = 'Nenhuma rota encontrada para esse destino.';
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  bool _crossesIncident(List<LatLng> points) {
    return incidents.where((item) => item.ativa && item.local != null).any((
      item,
    ) {
      final point = LatLng(item.local!.latitude, item.local!.longitude);
      for (var i = 1; i < points.length; i++) {
        if (_distanceToSegment(point, points[i - 1], points[i]) < 80) {
          return true;
        }
      }
      return points.length == 1 &&
          const Distance().as(LengthUnit.Meter, point, points.first) < 80;
    });
  }

  double _distanceToSegment(LatLng point, LatLng a, LatLng b) {
    final scaleX = 111320 * math.cos(point.latitude * math.pi / 180);
    const scaleY = 111320.0;
    final ax = (a.longitude - point.longitude) * scaleX;
    final ay = (a.latitude - point.latitude) * scaleY;
    final bx = (b.longitude - point.longitude) * scaleX;
    final by = (b.latitude - point.latitude) * scaleY;
    final lengthSquared = (bx - ax) * (bx - ax) + (by - ay) * (by - ay);
    if (lengthSquared == 0) return math.sqrt(ax * ax + ay * ay);
    final t = (-(ax * (bx - ax) + ay * (by - ay)) / lengthSquared).clamp(
      0.0,
      1.0,
    );
    final dx = ax + t * (bx - ax);
    final dy = ay + t * (by - ay);
    return math.sqrt(dx * dx + dy * dy);
  }

  void chooseRoute(int index) {
    selectedRoute = index;
    notifyListeners();
  }

  void toggleMapLayer() {
    mapLayerVisible = !mapLayerVisible;
    notifyListeners();
  }

  void toggleRoutesLayer() {
    routesLayerVisible = !routesLayerVisible;
    notifyListeners();
  }

  void toggleDetourLayer() {
    detourLayerVisible = !detourLayerVisible;
    notifyListeners();
  }

  void toggleHotspotsLayer() {
    hotspotsLayerVisible = !hotspotsLayerVisible;
    notifyListeners();
  }

  Future<void> startNavigation() async {
    if (routes.isEmpty ||
        selectedRoute >= routes.length ||
        !routes[selectedRoute].safe) {
      throw StateError('Nenhuma rota segura disponível.');
    }
    await locate(updateWeather: false);
    if (!locationAvailable) {
      throw StateError('Permita o acesso ao GPS para acompanhar sua rota.');
    }
    if (authenticated && destination != null && firestore != null) {
      try {
        final selected = routes[selectedRoute];
        final saved = await firestore!.collection('rotas').add({
          'usuario_id': userId,
          'origem': {
            'latitude': position.latitude,
            'longitude': position.longitude,
          },
          'destino': {
            'nome': destinationName,
            'latitude': destination!.latitude,
            'longitude': destination!.longitude,
          },
          'distancia_km': selected.km,
          'tempo_estimado_minutos': selected.minutes,
          'status': 'em_andamento',
          'created_at': FieldValue.serverTimestamp(),
        });
        _savedRouteId = saved.id;
      } catch (e) {
        error = 'Rota iniciada, mas não foi salva no histórico: $e';
      }
    }
    await _positionSubscription?.cancel();
    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 20,
          ),
        ).listen((value) {
          position = LatLng(value.latitude, value.longitude);
          locationAvailable = true;
          notifyListeners();
        });
    navigating = true;
    notifyListeners();
  }

  Future<void> stopNavigation() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    navigating = false;
    if (_savedRouteId != null && firestore != null) {
      try {
        await firestore!.collection('rotas').doc(_savedRouteId).update({
          'status': 'concluida',
        });
      } catch (e) {
        error = 'Navegação encerrada, mas o histórico não foi atualizado: $e';
      }
      _savedRouteId = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _weatherTimer?.cancel();
    _httpClient.close();
    super.dispose();
  }
}
