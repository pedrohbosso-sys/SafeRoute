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
import '../theme/sr_theme.dart';

/// Token público Mapbox informado via `--dart-define-from-file=config.local.json`.
const mapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

/// Indica se um token Mapbox válido foi configurado em tempo de compilação.
const mapboxConfigured =
    mapboxToken != '' && mapboxToken != 'PUT_YOUR_MAPBOX_ACCESS_TOKEN_HERE';

/// Lista de municípios atendidos na RPT.
const List<String> rptCities = [
  'Americana',
  "Santa Bárbara d'Oeste",
  'Nova Odessa',
  'Sumaré',
];

/// Coordenadas padrão por município da RPT.
const Map<String, LatLng> rptCityCenters = {
  'Americana': LatLng(-22.7391, -47.3314),
  "Santa Bárbara d'Oeste": LatLng(-22.7539, -47.4147),
  'Nova Odessa': LatLng(-22.7794, -47.2952),
  'Sumaré': LatLng(-22.8219, -47.2669),
};

/// Locais de referência regionais para busca rápida offline/sem token.
const List<Map<String, dynamic>> rptFallbackPlaces = [
  {
    'name': 'Av. Bandeirantes, 1200',
    'neighborhood': 'Centro / Vila Medon',
    'city': 'Americana',
    'lat': -22.7426,
    'lng': -47.3264,
  },
  {
    'name': 'Rua Carioba, 450',
    'neighborhood': 'Carioba',
    'city': 'Americana',
    'lat': -22.7358,
    'lng': -47.3422,
  },
  {
    'name': 'Ponte Roldão Jorge Ferreira',
    'neighborhood': 'San Marino',
    'city': "Santa Bárbara d'Oeste",
    'lat': -22.7554,
    'lng': -47.4195,
  },
  {
    'name': 'Av. Ampélio Gazzetta',
    'neighborhood': 'Córrego Capuava',
    'city': 'Nova Odessa',
    'lat': -22.7855,
    'lng': -47.2950,
  },
  {
    'name': 'Vila Diva (Ribeirão Quilombo)',
    'neighborhood': 'Vila Diva',
    'city': 'Sumaré',
    'lat': -22.8225,
    'lng': -47.2740,
  },
];

/// Representa uma alternativa de rota calculada.
class RouteChoice {
  const RouteChoice({
    required this.points,
    required this.km,
    required this.minutes,
    required this.safe,
    this.viaLabel = 'Rota sugerida',
  });

  final List<LatLng> points;
  final double km;
  final int minutes;
  final bool safe;
  final String viaLabel;
}

/// Snapshot meteorológico obtido pela API Open-Meteo.
class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperatureC,
    required this.precipitationMm,
    required this.precipitationProbability,
    required this.weatherCode,
    required this.observedAt,
    this.humidity = 70,
  });

  final double temperatureC;
  final double precipitationMm;
  final int precipitationProbability;
  final int weatherCode;
  final DateTime observedAt;
  final int humidity;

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

/// Agrupamento colaborativo de ocorrências recorrentes de alagamento.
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

/// Controlador central de estado, Firebase, clima, rotas e acessibilidade.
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
  List<Ocorrencia> allHistory = [];
  List<FloodHotspot> floodHotspots = [];
  List<RouteChoice> routes = [];
  WeatherSnapshot? weather;
  Map<String, WeatherSnapshot> cityWeathers = {};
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
  bool rainLayerVisible = true;

  String selectedCity = 'Todas';
  String transportMode = 'carro';
  SrThemeMode themeMode = SrThemeMode.light;
  SrFontScale fontScale = SrFontScale.normal;
  bool ttsEnabled = false;
  bool pcdRouteDefault = false;
  bool reducedMotion = false;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _weatherTimer;
  String? _savedRouteId;

  bool get authenticated => auth?.currentUser != null;
  String? get userId => auth?.currentUser?.uid;
  String? get userName => auth?.currentUser?.displayName;
  String? get userEmail => auth?.currentUser?.email;
  bool get configured => auth != null && firestore != null;
  double get textScaleFactor => switch (fontScale) {
    SrFontScale.normal => 1.0,
    SrFontScale.lg => 1.14,
    SrFontScale.xl => 1.28,
  };

  Future<void> start() async {
    await locate(updateWeather: false);
    await Future.wait([loadIncidents(), refreshWeather()]);
    _weatherTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => refreshWeather(),
    );
  }

  void setSelectedCity(String city) {
    selectedCity = city;
    notifyListeners();
  }

  void setTransportMode(String mode) {
    if (transportMode == mode) return;
    transportMode = mode;
    routes = [];
    selectedRoute = 0;
    error = null;
    notifyListeners();
  }

  void setThemeMode(SrThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  void setFontScale(SrFontScale scale) {
    fontScale = scale;
    notifyListeners();
  }

  void setTtsEnabled(bool value) {
    ttsEnabled = value;
    notifyListeners();
  }

  void setPcdRouteDefault(bool value) {
    pcdRouteDefault = value;
    if (value && transportMode != 'pcd') {
      setTransportMode('pcd');
    } else {
      notifyListeners();
    }
  }

  void setReducedMotion(bool value) {
    reducedMotion = value;
    notifyListeners();
  }

  (LatLng, double) currentCityCamera() => switch (selectedCity) {
    'Americana' => (const LatLng(-22.7391, -47.3314), 14.0),
    "Santa Bárbara d'Oeste" => (const LatLng(-22.7539, -47.4147), 14.0),
    'Nova Odessa' => (const LatLng(-22.7794, -47.2952), 14.0),
    'Sumaré' => (const LatLng(-22.8219, -47.2669), 14.0),
    _ => (position, 12.0),
  };

  Future<void> locate({bool updateWeather = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _useFallbackLocation();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _useFallbackLocation();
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
      _useFallbackLocation();
    }
  }

  void _useFallbackLocation() {
    position = fallback;
    locationAvailable = false;
    notifyListeners();
  }

  Future<void> refreshWeather() async {
    weatherBusy = true;
    weatherError = null;
    notifyListeners();
    try {
      weather = await _fetchWeatherAt(position);
      await _refreshRegionalWeather();
    } catch (e) {
      weatherError = 'Não foi possível atualizar o clima: $e';
    } finally {
      weatherBusy = false;
      notifyListeners();
    }
  }

  Future<void> _refreshRegionalWeather() async {
    final next = <String, WeatherSnapshot>{};
    for (final entry in rptCityCenters.entries) {
      try {
        next[entry.key] = await _fetchWeatherAt(entry.value);
      } catch (_) {
        // Mantém fallback quando alguma requisição falhar.
      }
    }
    if (next.isNotEmpty) cityWeathers = next;
  }

  Future<WeatherSnapshot> _fetchWeatherAt(LatLng point) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': point.latitude.toString(),
      'longitude': point.longitude.toString(),
      'current':
          'temperature_2m,relative_humidity_2m,precipitation,weather_code',
      'hourly': 'precipitation_probability',
      'forecast_days': '1',
      'timezone': 'auto',
    });
    final response = await _httpClient
        .get(uri)
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200)
      throw StateError('Serviço de clima indisponível.');
    return _parseWeatherResponse(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  WeatherSnapshot _parseWeatherResponse(Map<String, dynamic> data) {
    final current = data['current'] as Map<String, dynamic>;
    final hourly = data['hourly'] as Map<String, dynamic>;
    final times = (hourly['time'] as List).cast<String>();
    final probs = (hourly['precipitation_probability'] as List).cast<num>();
    final currentTime = DateTime.parse(current['time'] as String);
    final idx = _nearestHourIndex(times, currentTime);
    return WeatherSnapshot(
      temperatureC: (current['temperature_2m'] as num).toDouble(),
      precipitationMm: (current['precipitation'] as num).toDouble(),
      precipitationProbability: probs[idx].toInt(),
      weatherCode: (current['weather_code'] as num).toInt(),
      humidity: (current['relative_humidity_2m'] as num?)?.toInt() ?? 70,
      observedAt: currentTime,
    );
  }

  int _nearestHourIndex(List<String> times, DateTime currentTime) {
    var nearest = 0;
    for (var i = 1; i < times.length; i++) {
      if (DateTime.parse(times[i]).difference(currentTime).abs() <
          DateTime.parse(times[nearest]).difference(currentTime).abs()) {
        nearest = i;
      }
    }
    return nearest;
  }

  Future<void> signIn(String email, String password) async {
    if (auth == null) throw StateError('Configure o Firebase para entrar.');
    await auth!.signInWithEmailAndPassword(email: email, password: password);
    notifyListeners();
    await loadIncidents();
  }

  Future<String?> signUp(String name, String email, String password) async {
    if (auth == null) throw StateError('Configure o Firebase para cadastrar.');
    final credential = await auth!.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('O Firebase criou a conta, mas não retornou o usuário.');
    }
    String? warning;
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException {
      warning =
          'Conta criada, mas não foi possível salvar seu nome de exibição.';
    }
    notifyListeners();
    await loadIncidents();
    return warning;
  }

  Future<void> resetPassword(String email) async {
    if (auth == null)
      throw StateError('Configure o Firebase para recuperar a senha.');
    await auth!.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async {
    await stopNavigation(completed: false);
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
      allHistory = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Ocorrencia.fromJson(data);
      }).toList();
      incidents = allHistory.where((item) => item.ativa).toList();
      floodHotspots = _findFloodHotspots(allHistory);
      error = null;
    } catch (e) {
      error = 'Não foi possível carregar as ocorrências: $e';
    }
    notifyListeners();
  }

  List<FloodHotspot> _findFloodHotspots(List<Ocorrencia> values) {
    final clusters = <_HotspotCluster>[];
    for (final item in values.where(_isFloodWithLocation)) {
      final match = _matchingCluster(clusters, item);
      if (match == null) {
        clusters.add(_HotspotCluster(item));
      } else {
        match.add(item);
      }
    }
    return clusters
        .where((c) => c.reportCount >= 2)
        .map(
          (c) => FloodHotspot(
            location: LatLng(c.latitude, c.longitude),
            reportCount: c.reportCount,
            latestReport: c.latestReport,
          ),
        )
        .toList();
  }

  bool _isFloodWithLocation(Ocorrencia item) =>
      (item.tipo == 'alagamento' || item.tipo == 'enchente') &&
      item.local != null;

  _HotspotCluster? _matchingCluster(
    List<_HotspotCluster> clusters,
    Ocorrencia item,
  ) {
    for (final c in clusters) {
      final meters = const Distance().as(
        LengthUnit.Meter,
        LatLng(c.latitude, c.longitude),
        LatLng(item.local!.latitude, item.local!.longitude),
      );
      if (meters < 300) return c;
    }
    return null;
  }

  Future<bool> report({
    required String type,
    required String description,
    required LatLng point,
    required int severity,
    String? addressLabel,
    int? validityHours,
    Uint8List? photoBytes,
  }) async {
    if (!authenticated) throw StateError('Entre para publicar ocorrências.');
    if (firestore == null)
      throw StateError('Configure o Firebase para publicar.');
    final now = DateTime.now().toUtc();
    final hours = validityHours ?? (severity == 3 ? 4 : 2);
    final doc = firestore!.collection('ocorrencias').doc();
    await doc.set(
      _reportPayload(
        doc.id,
        type,
        description,
        point,
        severity,
        addressLabel,
        now,
        hours,
      ),
    );
    final saved = await _uploadPhotoIfPresent(doc, photoBytes);
    await loadIncidents();
    return saved;
  }

  Map<String, dynamic> _reportPayload(
    String id,
    String type,
    String desc,
    LatLng pt,
    int severity,
    String? addressLabel,
    DateTime now,
    int hours,
  ) {
    final fallbackAddr =
        '${pt.latitude.toStringAsFixed(5)}, ${pt.longitude.toStringAsFixed(5)}';
    return {
      'usuario_id': userId,
      'tipo': type,
      'descricao': desc,
      'gravidade': severity,
      'data_ocorrencia': Timestamp.fromDate(now),
      'validade': Timestamp.fromDate(now.add(Duration(hours: hours))),
      'status': 'ativa',
      'local': {
        'id': id,
        'endereco': (addressLabel != null && addressLabel.isNotEmpty)
            ? addressLabel
            : fallbackAddr,
        'latitude': pt.latitude,
        'longitude': pt.longitude,
      },
      'confirmacoes': <String, bool>{},
    };
  }

  Future<bool> _uploadPhotoIfPresent(
    DocumentReference doc,
    Uint8List? bytes,
  ) async {
    if (bytes == null) return true;
    if (storage == null) return false;
    try {
      final ref = storage!.ref('incident-photos/$userId/${doc.id}.jpg');
      await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      await doc.update({'foto_url': await ref.getDownloadURL()});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> confirm(Ocorrencia incident, bool exists) async {
    if (!authenticated) throw StateError('Entre para confirmar ocorrências.');
    if (incident.usuarioId == userId) {
      throw StateError('Você não pode confirmar sua própria ocorrência.');
    }
    if (firestore == null)
      throw StateError('Configure o Firebase para confirmar.');
    final voterId = userId;
    if (voterId == null) throw StateError('Entre para confirmar ocorrências.');
    final ref = firestore!.collection('ocorrencias').doc(incident.id);
    await firestore!.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw StateError('Esta ocorrência não está mais disponível.');
      }
      final data = snap.data() ?? {};
      final validity = data['validade'];
      if (data['status'] != 'ativa' ||
          validity is! Timestamp ||
          !validity.toDate().isAfter(DateTime.now())) {
        throw StateError('Esta ocorrência não está mais ativa para avaliação.');
      }
      final map = Map<String, dynamic>.from(data['confirmacoes'] as Map? ?? {});
      if (map.containsKey(voterId)) {
        throw StateError(
          'Você já avaliou esta ocorrência. Só é permitido um voto por pessoa.',
        );
      }
      map[voterId] = exists;
      tx.update(ref, {'confirmacoes': map});
    });
    await loadIncidents();
  }

  /// Pesquisa sugestões de lugares usando Mapbox ou fallback local/Nominatim.
  Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    final clean = query.trim().toLowerCase();
    if (clean.length < 2) return [];
    if (mapboxConfigured) return _searchMapboxPlaces(query.trim());
    return rptFallbackPlaces
        .where(
          (p) =>
              (p['name'] as String).toLowerCase().contains(clean) ||
              (p['city'] as String).toLowerCase().contains(clean),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> _searchMapboxPlaces(String query) async {
    final uri = Uri.https(
      'api.mapbox.com',
      '/geocoding/v5/mapbox.places/${Uri.encodeComponent(query)}.json',
      {
        'access_token': mapboxToken,
        'language': 'pt',
        'limit': '5',
        'proximity': '${position.longitude},${position.latitude}',
      },
    );
    final response = await _httpClient.get(uri);
    if (response.statusCode != 200) return [];
    final features =
        (jsonDecode(response.body) as Map<String, dynamic>)['features'] as List;
    return features.map((raw) {
      final f = raw as Map<String, dynamic>;
      final center = f['center'] as List;
      return {
        'name': f['text'] ?? f['place_name'] ?? query,
        'neighborhood': f['place_name'] ?? '',
        'city': 'RPT',
        'lat': (center[1] as num).toDouble(),
        'lng': (center[0] as num).toDouble(),
      };
    }).toList();
  }

  Future<void> searchDestination(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) throw StateError('Informe um destino.');
    destination = null;
    destinationName = '';
    routes = [];
    selectedRoute = 0;
    error = null;
    notifyListeners();
    try {
      if (mapboxConfigured) {
        await _searchMapboxDestination(cleanQuery);
      } else {
        await _searchFallbackDestination(cleanQuery);
      }
    } catch (e) {
      error = e is StateError ? e.message.toString() : e.toString();
      notifyListeners();
      rethrow;
    }
    notifyListeners();
    await calculateRoutes();
  }

  Future<void> _searchMapboxDestination(String query) async {
    final places = await _searchMapboxPlaces(query);
    if (places.isEmpty) throw StateError('Destino não encontrado.');
    final first = places.first;
    destination = LatLng(first['lat'] as double, first['lng'] as double);
    destinationName = '${first['neighborhood']}';
  }

  Future<void> _searchFallbackDestination(String query) async {
    final matches = await searchPlaces(query);
    if (matches.isNotEmpty) {
      final p = matches.first;
      destination = LatLng(p['lat'] as double, p['lng'] as double);
      destinationName = '${p['name']}, ${p['city']}';
      return;
    }
    throw StateError('Destino não encontrado. Escolha um local da lista.');
  }

  Future<void> calculateRoutes() async {
    final target = destination;
    if (target == null) return;
    busy = true;
    error = null;
    routes = [];
    selectedRoute = 0;
    notifyListeners();
    try {
      if (transportMode == 'pcd') {
        throw StateError(
          'O serviço de rotas atual não fornece dados para garantir acessibilidade PCD.',
        );
      }
      routes = mapboxConfigured
          ? await _fetchMapboxRoutes(target)
          : await _fetchOsrmRoutes(target);
      selectedRoute = 0;
      if (routes.isEmpty) error = 'Nenhuma rota encontrada para esse destino.';
    } catch (e) {
      routes = [];
      selectedRoute = 0;
      error = e is StateError ? e.message.toString() : e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<List<RouteChoice>> _fetchMapboxRoutes(LatLng target) async {
    final profile = transportMode == 'pe' ? 'walking' : 'driving';
    final uri = Uri.https(
      'api.mapbox.com',
      '/directions/v5/mapbox/$profile/${position.longitude},${position.latitude};${target.longitude},${target.latitude}',
      {
        'access_token': mapboxToken,
        'alternatives': 'true',
        'geometries': 'geojson',
        'overview': 'full',
        'steps': 'false',
      },
    );
    final response = await _httpClient
        .get(uri)
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200)
      throw StateError('Serviço de rotas indisponível.');
    return _parseGeoJsonRoutes(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<List<RouteChoice>> _fetchOsrmRoutes(LatLng target) async {
    final profile = transportMode == 'pe' ? 'foot' : 'driving';
    final uri = Uri.https(
      'router.project-osrm.org',
      '/route/v1/$profile/${position.longitude},${position.latitude};${target.longitude},${target.latitude}',
      {'alternatives': 'true', 'overview': 'full', 'geometries': 'geojson'},
    );
    final response = await _httpClient
        .get(uri)
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      throw StateError('Serviço de rotas indisponível.');
    }
    return _parseGeoJsonRoutes(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  List<RouteChoice> _parseGeoJsonRoutes(Map<String, dynamic> data) {
    final list = (data['routes'] as List).cast<Map<String, dynamic>>();
    if (list.isEmpty) return [];
    final parsed = list.asMap().entries.map((entry) {
      final coords = (entry.value['geometry']['coordinates'] as List)
          .cast<List>();
      if (coords.length < 2) {
        throw StateError('O serviço de rotas retornou um trajeto inválido.');
      }
      final pts = coords
          .map(
            (p) => LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
          )
          .toList();
      return RouteChoice(
        points: pts,
        km: (entry.value['distance'] as num).toDouble() / 1000,
        minutes: ((entry.value['duration'] as num).toDouble() / 60)
            .round()
            .clamp(1, 999),
        safe: !_crossesIncident(pts),
        viaLabel: entry.key == 0 ? 'Via Principal' : 'Desvio Alternativo',
      );
    }).toList();
    parsed.sort(
      (a, b) =>
          a.safe != b.safe ? (a.safe ? -1 : 1) : a.minutes.compareTo(b.minutes),
    );
    return parsed;
  }

  bool _crossesIncident(List<LatLng> points) {
    return incidents.where((i) => i.ativa && i.local != null).any((item) {
      final point = LatLng(item.local!.latitude, item.local!.longitude);
      for (var i = 1; i < points.length; i++) {
        if (_distanceToSegment(point, points[i - 1], points[i]) < 80)
          return true;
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
    final lenSq = (bx - ax) * (bx - ax) + (by - ay) * (by - ay);
    if (lenSq == 0) return math.sqrt(ax * ax + ay * ay);
    final t = (-(ax * (bx - ax) + ay * (by - ay)) / lenSq).clamp(0.0, 1.0);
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

  void toggleRainLayer() {
    rainLayerVisible = !rainLayerVisible;
    notifyListeners();
  }

  Future<void> startNavigation() async {
    if (routes.isEmpty ||
        selectedRoute < 0 ||
        selectedRoute >= routes.length ||
        !routes[selectedRoute].safe ||
        routes[selectedRoute].points.length < 2) {
      throw StateError('Nenhuma rota segura disponível.');
    }
    final routeStart = routes[selectedRoute].points.first;
    await locate(updateWeather: false);
    if (!locationAvailable) {
      throw StateError(
        'Ative a localização do dispositivo para iniciar a navegação.',
      );
    }
    if (const Distance().as(LengthUnit.Meter, position, routeStart) > 100) {
      throw StateError(
        'Sua localização mudou. Recalcule a rota antes de iniciar.',
      );
    }
    await _saveRouteHistory();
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

  Future<void> _saveRouteHistory() async {
    if (!authenticated || destination == null || firestore == null) return;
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

  Future<void> stopNavigation({bool completed = true}) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    navigating = false;
    if (_savedRouteId != null && firestore != null) {
      try {
        await firestore!.collection('rotas').doc(_savedRouteId).update({
          'status': completed ? 'concluida' : 'cancelada',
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
