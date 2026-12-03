import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color _ink = Color(0xFF0B090A);
const Color _panel = Color(0xFF161A1D);
const Color _panelAlt = Color(0xFF212529);
const Color _cyan = Color(0xFF00B4D8);
const Color _red = Color(0xFFE63946);
const Color _amber = Color(0xFFF4A261);
const List<String> _cities = [
  'Americana',
  "Santa Bárbara d'Oeste",
  'Nova Odessa',
  'Sumaré',
];

String _apiBase() {
  const configured = String.fromEnvironment('API_BASE_URL');
  if (configured.isNotEmpty) {
    if (kIsWeb && configured.startsWith('/')) {
      return '${Uri.base.origin}${configured.replaceAll(RegExp(r'/$'), '')}';
    }
    return configured.replaceAll(RegExp(r'/$'), '');
  }
  if (kIsWeb) return '${Uri.base.origin}/api';
  return 'http://10.0.2.2:3003/api';
}

class SafeRouteApi {
  SafeRouteApi(this.baseUrl, {this.token});

  final String baseUrl;
  String? token;

  Future<dynamic> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    late http.Response response;
    switch (method) {
      case 'POST':
        response = await http.post(uri, headers: headers, body: jsonEncode(body));
        break;
      case 'PUT':
        response = await http.put(uri, headers: headers, body: jsonEncode(body));
        break;
      case 'PATCH':
        response = await http.patch(uri, headers: headers, body: jsonEncode(body));
        break;
      case 'DELETE':
        response = await http.delete(uri, headers: headers);
        break;
      default:
        response = await http.get(uri, headers: headers);
        break;
    }
    final decoded = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['error'] : null;
      throw Exception(message ?? 'Erro HTTP ${response.statusCode}');
    }
    return decoded;
  }
}

class SafeRouteApp extends StatefulWidget {
  const SafeRouteApp({super.key});

  @override
  State<SafeRouteApp> createState() => _SafeRouteAppState();
}

class _SafeRouteAppState extends State<SafeRouteApp> {
  late final SafeRouteApi _api = SafeRouteApi(_apiBase());
  Map<String, dynamic>? _user;
  String? _token;
  bool _anonymous = false;
  bool _ready = false;
  bool _loading = false;
  bool _dark = true;
  int _tab = 0;
  String _city = 'Todas';
  String? _error;
  List<Map<String, dynamic>> _occurrences = [];
  List<Map<String, dynamic>> _spots = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _weather = [];
  List<Map<String, dynamic>> _routes = [];
  bool _routeWarning = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && (Uri.base.path == '/admin' || Uri.base.path == '/admin.html')) {
      _tab = 4;
      _anonymous = true;
    }
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUser = prefs.getString('sr_user');
    _token = prefs.getString('sr_token');
    _api.token = _token;
    if (savedUser != null && _token != null) {
      _user = Map<String, dynamic>.from(jsonDecode(savedUser) as Map);
      await _loadData();
    }
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _authenticate(String email, String password, {String? name}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.request(
        name == null ? '/auth/login' : '/auth/register',
        method: 'POST',
        body: name == null
            ? {'email': email, 'senha': password}
            : {
                'nome': name,
                'email': email,
                'senha': password,
                'cargo': 'motorista',
                'endereco': 'Americana - SP',
                'acessibilidadePcd': false,
              },
      ) as Map<String, dynamic>;
      _token = result['token'] as String?;
      _user = Map<String, dynamic>.from(result['user'] as Map);
      _api.token = _token;
      _anonymous = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('sr_token', _token!);
      await prefs.setString('sr_user', jsonEncode(_user));
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.request('/occurrences'),
        _api.request('/chronic-spots?onlyActive=true'),
        _api.request('/history'),
        _api.request('/weather'),
      ]);
      if (!mounted) return;
      setState(() {
        _occurrences = _maps(results[0]);
        _spots = _maps(results[1]);
        _history = _maps(results[2]);
        final weather = Map<String, dynamic>.from(results[3] as Map);
        _weather = _maps(weather['cities']);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sr_token');
    await prefs.remove('sr_user');
    setState(() {
      _token = null;
      _user = null;
      _anonymous = false;
      _api.token = null;
      _tab = 0;
    });
  }

  void _requireLogin() {
    setState(() {
      _anonymous = false;
      _tab = 0;
    });
  }

  Future<void> _report(Map<String, dynamic> body) async {
    await _api.request('/occurrences', method: 'POST', body: body);
    await _loadData();
  }

  Future<void> _moderate(int id, String status) async {
    await _api.request('/occurrences/$id/moderate',
        method: 'PATCH', body: {'status': status});
    await _loadData();
  }

  Future<void> _confirm(int id, String action) async {
    await _api.request('/occurrences/$id/confirm',
        method: 'POST', body: {'action': action});
    await _loadData();
  }

  Future<void> _saveSpot(Map<String, dynamic> body, {int? id}) async {
    await _api.request(
      id == null ? '/chronic-spots' : '/chronic-spots/$id',
      method: id == null ? 'POST' : 'PUT',
      body: body,
    );
    await _loadData();
  }

  Future<void> _removeSpot(int id) async {
    await _api.request('/chronic-spots/$id', method: 'DELETE');
    await _loadData();
  }

  Future<void> _calculateRoutes(Map<String, dynamic> body) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = Map<String, dynamic>.from(await _api.request(
        '/routes/calculate',
        method: 'POST',
        body: body,
      ) as Map);
      if (!mounted) return;
      setState(() {
        _routes = _maps(result['routes']);
        _routeWarning = result['safeRouteWarning'] == true;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openAnonymous() async {
    setState(() {
      _anonymous = true;
      _user = null;
      _tab = 0;
    });
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _cyan,
      brightness: _dark ? Brightness.dark : Brightness.light,
      surface: _dark ? _ink : const Color(0xFFF1F5F9),
    );
    return MaterialApp(
      title: 'SafeRoute',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: _dark ? _ink : const Color(0xFFF1F5F9),
        cardColor: _dark ? _panel : Colors.white,
        appBarTheme: AppBarTheme(
          backgroundColor: _dark ? _panel : Colors.white,
          foregroundColor: scheme.onSurface,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _dark ? _panelAlt : const Color(0xFFF8FAFC),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      home: !_ready
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (_user == null && !_anonymous)
              ? LoginPage(onLogin: _authenticate, onAnonymous: _openAnonymous, error: _error, loading: _loading)
              : _buildWorkspace(),
    );
  }

  Widget _buildWorkspace() {
    final compact = MediaQuery.sizeOf(context).width < 760;
    final pages = <Widget>[
      MapPage(
        city: _city,
        onCityChanged: (city) => setState(() => _city = city),
        spots: _spots,
        occurrences: _occurrences,
        weather: _weather,
        loading: _loading,
        onRefresh: _loadData,
        onGoToRoutes: () => setState(() => _tab = 1),
      ),
      RoutesPage(api: _api, routes: _routes, warning: _routeWarning, onCalculate: _calculateRoutes),
      ReportPage(
        loggedIn: _token != null,
        onReport: _report,
        onLogin: _requireLogin,
      ),
      CommunityPage(
        occurrences: _occurrences,
        spots: _spots,
        history: _history,
        loggedIn: _token != null,
        onConfirm: _confirm,
        onModerate: _moderate,
        onRefresh: _loadData,
      ),
      ManagementPage(
        spots: _spots,
        occurrences: _occurrences,
        city: _city,
        onCityChanged: (city) => setState(() => _city = city),
        onSave: _saveSpot,
        onDelete: _removeSpot,
        onModerate: _moderate,
        loading: _loading,
        onRefresh: _loadData,
      ),
      ProfilePage(
        user: _user,
        anonymous: _anonymous,
        dark: _dark,
        onToggleTheme: () => setState(() => _dark = !_dark),
        onLogout: _logout,
      ),
    ];
    const destinations = [
      NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
      NavigationDestination(icon: Icon(Icons.alt_route), label: 'Rotas'),
      NavigationDestination(icon: Icon(Icons.add_location_alt_outlined), label: 'Reportar'),
      NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Comunidade'),
      NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Gestão'),
      NavigationDestination(icon: Icon(Icons.person_outline), label: 'Perfil'),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Row(
          children: [
            Icon(Icons.water_drop, color: _cyan),
            SizedBox(width: 8),
            Text('SafeRoute', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          if (_error != null)
            IconButton(
              tooltip: _error,
              onPressed: () => setState(() => _error = null),
              icon: const Icon(Icons.error_outline, color: _red),
            ),
          IconButton(
            tooltip: 'Atualizar dados',
            onPressed: _loading ? null : _loadData,
            icon: const Icon(Icons.refresh),
          ),
          if (compact)
            IconButton(
              tooltip: 'Perfil',
              onPressed: () => setState(() => _tab = 5),
              icon: const Icon(Icons.account_circle_outlined),
            ),
        ],
      ),
      body: Row(
        children: [
          if (!compact)
            NavigationRail(
              selectedIndex: _tab.clamp(0, 5).toInt(),
              onDestinationSelected: (index) => setState(() => _tab = index),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: Text('Mapa')),
                NavigationRailDestination(icon: Icon(Icons.alt_route), label: Text('Rotas')),
                NavigationRailDestination(icon: Icon(Icons.add_location_alt_outlined), label: Text('Reportar')),
                NavigationRailDestination(icon: Icon(Icons.groups_outlined), label: Text('Comunidade')),
                NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), label: Text('Gestão')),
                NavigationRailDestination(icon: Icon(Icons.person_outline), label: Text('Perfil')),
              ],
            ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1500),
                child: IndexedStack(index: _tab, children: pages),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: compact
          ? NavigationBar(
              selectedIndex: _tab.clamp(0, 5).toInt(),
              onDestinationSelected: (index) => setState(() => _tab = index),
              destinations: destinations,
            )
          : null,
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin, required this.onAnonymous, this.error, required this.loading});
  final Future<void> Function(String, String, {String? name}) onLogin;
  final VoidCallback onAnonymous;
  final String? error;
  final bool loading;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController(text: 'motorista@saferoute.com.br');
  final _password = TextEditingController(text: '123456');
  bool _register = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: _panel,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.water_drop, size: 52, color: _cyan),
                      const SizedBox(height: 8),
                      Text('SafeRoute', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const Text('Vias seguras & Defesa Civil', textAlign: TextAlign.center, style: TextStyle(color: _cyan)),
                      const SizedBox(height: 24),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Entrar')),
                          ButtonSegment(value: true, label: Text('Cadastrar')),
                        ],
                        selected: {_register},
                        onSelectionChanged: (selection) => setState(() => _register = selection.first),
                      ),
                      if (widget.error != null) ...[
                        const SizedBox(height: 12),
                        Text(widget.error!, style: const TextStyle(color: _red)),
                      ],
                      if (_register) ...[
                        const SizedBox(height: 16),
                        TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nome completo'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe seu nome' : null),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-mail'), validator: (v) => (v == null || !v.contains('@')) ? 'Informe um e-mail válido' : null),
                      const SizedBox(height: 14),
                      TextFormField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Senha'), validator: (v) => (v == null || v.length < 4) ? 'A senha deve ter ao menos 4 caracteres' : null),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: widget.loading
                            ? null
                            : () {
                                if (_form.currentState!.validate()) {
                                  widget.onLogin(_email.text.trim(), _password.text, name: _register ? _name.text.trim() : null);
                                }
                              },
                        icon: widget.loading ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
                        label: Text(_register ? 'Criar conta' : 'Entrar no SafeRoute'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: widget.onAnonymous,
                        icon: const Icon(Icons.verified_user_outlined),
                        label: const Text('Acesso anônimo (somente leitura)'),
                      ),
                      const SizedBox(height: 12),
                      Text('Demonstração: motorista@saferoute.com.br • senha 123456', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MapPage extends StatelessWidget {
  const MapPage({super.key, required this.city, required this.onCityChanged, required this.spots, required this.occurrences, required this.weather, required this.loading, required this.onRefresh, required this.onGoToRoutes});
  final String city;
  final ValueChanged<String> onCityChanged;
  final List<Map<String, dynamic>> spots;
  final List<Map<String, dynamic>> occurrences;
  final List<Map<String, dynamic>> weather;
  final bool loading;
  final Future<void> Function() onRefresh;
  final VoidCallback onGoToRoutes;

  @override
  Widget build(BuildContext context) {
    final citySpots = _filterCity(spots, city);
    final active = _filterCity(occurrences, city).where((item) => ['ativo', 'confirmado'].contains(item['status'])).toList();
    final cityWeather = weather.where((item) => city == 'Todas' ? item['cidade'] == 'Americana' : item['cidade'] == city).firstOrNull;
    final center = _cityCenter(city);
    final sortedSpots = [...citySpots]..sort((a, b) => _number(b['frequenciaAnual']).compareTo(_number(a['frequenciaAnual'])));
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _PageHeading(title: 'Navegação inteligente', subtitle: 'Americana • Santa Bárbara • Nova Odessa • Sumaré'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['Todas', ..._cities].map((item) => ChoiceChip(label: Text(item), selected: city == item, onSelected: (_) => onCityChanged(item))).toList(),
        ),
        const SizedBox(height: 12),
        if (cityWeather != null)
          _InfoCard(
            icon: Icons.cloud_outlined,
            title: '${cityWeather['temperatura'] ?? '--'}°C • ${cityWeather['condicao'] ?? 'Clima regional'}',
            detail: 'Chuva ${cityWeather['precipitacaoMm'] ?? 0} mm • Probabilidade ${cityWeather['probabilidadeChuva'] ?? 0}%',
            color: _cyan,
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 360,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: city == 'Todas' ? 11 : 13),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.saferoute.app'),
                MarkerLayer(
                  markers: [
                    ...citySpots.map((spot) => Marker(point: LatLng(_number(spot['latitude']), _number(spot['longitude'])), width: 42, height: 42, child: const Icon(Icons.water_drop, color: _amber, size: 32))),
                    ...active.map((item) => Marker(point: LatLng(_number(item['latitude']), _number(item['longitude'])), width: 42, height: 42, child: const Icon(Icons.warning_rounded, color: _red, size: 30))),
                  ],
                ),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          _MetricCard(label: 'Alertas ativos', value: '${active.length}', color: _red),
          _MetricCard(label: 'Pontos crônicos', value: '${citySpots.length}', color: _amber),
          _MetricCard(label: 'Rotas monitoradas', value: '${sortedSpots.length}', color: _cyan),
        ]),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Trechos com maior risco histórico', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          TextButton.icon(onPressed: onGoToRoutes, icon: const Icon(Icons.alt_route), label: const Text('Rotas')),
        ]),
        if (sortedSpots.isEmpty) const _EmptyState(text: 'Nenhum ponto de alagamento nesta cidade.'),
        ...sortedSpots.take(5).map((spot) => _SpotCard(spot: spot)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Ocorrências ativas', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          IconButton(onPressed: loading ? null : onRefresh, icon: const Icon(Icons.refresh)),
        ]),
        if (active.isEmpty) const _EmptyState(text: 'Nenhuma ocorrência ativa.'),
        ...active.take(5).map((item) => _OccurrenceCard(item: item, onConfirm: null)),
      ],
    );
  }
}

class RoutesPage extends StatefulWidget {
  const RoutesPage({super.key, required this.api, required this.routes, required this.warning, required this.onCalculate});
  final SafeRouteApi api;
  final List<Map<String, dynamic>> routes;
  final bool warning;
  final Future<void> Function(Map<String, dynamic>) onCalculate;

  @override
  State<RoutesPage> createState() => _RoutesPageState();
}

class _RoutesPageState extends State<RoutesPage> {
  final _origin = TextEditingController(text: 'Centro, Americana - SP');
  final _destination = TextEditingController(text: 'Vila Diva, Sumaré - SP');
  LatLng _originPoint = const LatLng(-22.7391, -47.3314);
  LatLng _destinationPoint = const LatLng(-22.8225, -47.2740);
  String _mode = 'carro';
  bool _searching = false;
  String? _searchError;
  List<Map<String, dynamic>> _suggestions = [];
  bool _originFocus = false;
  bool _originSelected = true;
  bool _destinationSelected = true;

  @override
  void dispose() {
    _origin.dispose();
    _destination.dispose();
    super.dispose();
  }

  Future<void> _search(String query, bool origin) async {
    if (query.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() {
      _searching = true;
      _originFocus = origin;
      _searchError = null;
    });
    try {
      final result = await widget.api.request('/places/search?q=${Uri.encodeQueryComponent(query)}');
      if (mounted) setState(() => _suggestions = _listMaps(result));
    } catch (_) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _searchError = 'Não foi possível pesquisar o endereço. Tente novamente.';
        });
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _select(Map<String, dynamic> place) {
    final point = LatLng(_number(place['lat']), _number(place['lng']));
    setState(() {
      if (_originFocus) {
        _origin.text = '${place['name']}, ${place['city']}';
        _originPoint = point;
        _originSelected = true;
      } else {
        _destination.text = '${place['name']}, ${place['city']}';
        _destinationPoint = point;
        _destinationSelected = true;
      }
      _suggestions = [];
      _searchError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const _PageHeading(title: 'Rotas seguras', subtitle: 'Compare trajetos e evite trechos com alagamento.'),
        const SizedBox(height: 14),
        Card(
          color: _panel,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _origin, decoration: const InputDecoration(labelText: 'Origem', prefixIcon: Icon(Icons.trip_origin)), onChanged: (value) {
                _originSelected = false;
                _search(value, true);
              }),
              const SizedBox(height: 10),
              TextField(controller: _destination, decoration: const InputDecoration(labelText: 'Destino', prefixIcon: Icon(Icons.location_on)), onChanged: (value) {
                _destinationSelected = false;
                _search(value, false);
              }),
              if (_searching) const LinearProgressIndicator(),
              if (_searchError != null) Text(_searchError!, style: const TextStyle(color: _red)),
              if (_suggestions.isNotEmpty)
                Card(
                  child: Column(
                    children: _suggestions.map((place) => ListTile(
                      dense: true,
                      title: Text('${place['name']}'),
                      subtitle: Text('${place['neighborhood'] ?? ''} • ${place['city']}'),
                      onTap: () => _select(place),
                    )).toList(),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: {
                'carro': 'Carro',
                'moto': 'Moto',
                'pe': 'A pé',
                'pcd': 'Acessível PCD',
              }.entries.map((entry) => ChoiceChip(label: Text(entry.value), selected: _mode == entry.key, onSelected: (_) => setState(() => _mode = entry.key))).toList()),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _originSelected && _destinationSelected ? () => widget.onCalculate({
                  'origin': {'lat': _originPoint.latitude, 'lng': _originPoint.longitude, 'label': _origin.text},
                  'destination': {'lat': _destinationPoint.latitude, 'lng': _destinationPoint.longitude, 'label': _destination.text},
                  'mode': _mode,
                }) : null,
                icon: const Icon(Icons.alt_route),
                label: const Text('Calcular rotas seguras'),
              ),
            ]),
          ),
        ),
        if (widget.warning) ...[
          const SizedBox(height: 12),
          const _InfoCard(icon: Icons.warning_amber, title: 'Atenção: não há trajeto totalmente livre', detail: 'Siga com cuidado e considere aguardar a liberação das vias.', color: _amber),
        ],
        const SizedBox(height: 14),
        ...widget.routes.map((route) => _RouteCard(route: route)),
      ],
    );
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.loggedIn, required this.onReport, required this.onLogin});
  final bool loggedIn;
  final Future<void> Function(Map<String, dynamic>) onReport;
  final VoidCallback onLogin;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _lat = TextEditingController(text: '-22.7391');
  final _lng = TextEditingController(text: '-47.3314');
  String _city = _cities.first;
  String _type = 'alagamento';
  String _severity = 'medio';
  bool _sending = false;

  @override
  void dispose() {
    _address.dispose();
    _description.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.loggedIn) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: _InfoCard(icon: Icons.lock_outline, title: 'Entre para reportar', detail: 'O acesso anônimo permite consultar o mapa. Para publicar um alerta é necessário entrar.', color: _amber, action: FilledButton(onPressed: widget.onLogin, child: const Text('Ir para login'))),
      ));
    }
    return ListView(padding: const EdgeInsets.all(18), children: [
      const _PageHeading(title: 'Reportar ocorrência', subtitle: 'Ajude outros motoristas com informações recentes.'),
      const SizedBox(height: 14),
      Card(color: _panel, child: Padding(padding: const EdgeInsets.all(16), child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(initialValue: _type, decoration: const InputDecoration(labelText: 'Tipo de incidente'), items: const [
          DropdownMenuItem(value: 'alagamento', child: Text('Alagamento')),
          DropdownMenuItem(value: 'enchente', child: Text('Enchente')),
          DropdownMenuItem(value: 'obra', child: Text('Obra na via')),
          DropdownMenuItem(value: 'interdicao', child: Text('Interdição')),
        ], onChanged: (value) => setState(() => _type = value ?? 'alagamento')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(initialValue: _severity, decoration: const InputDecoration(labelText: 'Gravidade'), items: const [
          DropdownMenuItem(value: 'lamina', child: Text("Lâmina d'água")),
          DropdownMenuItem(value: 'medio', child: Text('Nível médio')),
          DropdownMenuItem(value: 'grave', child: Text('Grave / intransitável')),
        ], onChanged: (value) => setState(() => _severity = value ?? 'medio')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(initialValue: _city, decoration: const InputDecoration(labelText: 'Cidade'), items: _cities.map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(), onChanged: (value) => setState(() => _city = value ?? _cities.first)),
        const SizedBox(height: 10),
        TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'Rua / avenida / referência'), validator: (value) => value == null || value.trim().isEmpty ? 'Informe o local' : null),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextFormField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude'), validator: _validateCoordinate)),
          const SizedBox(width: 10),
          Expanded(child: TextFormField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude'), validator: _validateCoordinate)),
        ]),
        const SizedBox(height: 10),
        TextField(controller: _description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Descrição (opcional)')),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _sending ? null : () async {
            if (!_form.currentState!.validate()) return;
            final messenger = ScaffoldMessenger.of(context);
            setState(() => _sending = true);
            try {
              await widget.onReport({
                'tipo': _type,
                'gravidade': _severity,
                'cidade': _city,
                'endereco': _address.text.trim(),
                'latitude': double.parse(_lat.text.replaceAll(',', '.')),
                'longitude': double.parse(_lng.text.replaceAll(',', '.')),
                'descricao': _description.text.trim(),
                'validadeHoras': 4,
              });
              _address.clear();
              _description.clear();
              if (!mounted) return;
              messenger.showSnackBar(const SnackBar(content: Text('Ocorrência enviada. Obrigado por colaborar!')));
            } catch (error) {
              if (!mounted) return;
              messenger.showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
            } finally {
              if (mounted) setState(() => _sending = false);
            }
          },
          icon: const Icon(Icons.send),
          label: Text(_sending ? 'Enviando...' : 'Enviar alerta'),
        ),
      ])))),
    ]);
  }

  String? _validateCoordinate(String? value) {
    if (value == null || double.tryParse(value.replaceAll(',', '.')) == null) return 'Coordenada inválida';
    return null;
  }
}

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key, required this.occurrences, required this.spots, required this.history, required this.loggedIn, required this.onConfirm, required this.onModerate, required this.onRefresh});
  final List<Map<String, dynamic>> occurrences;
  final List<Map<String, dynamic>> spots;
  final List<Map<String, dynamic>> history;
  final bool loggedIn;
  final Future<void> Function(int, String) onConfirm;
  final Future<void> Function(int, String) onModerate;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final active = occurrences.where((item) => ['ativo', 'confirmado'].contains(item['status'])).toList();
    final topSpots = [...spots]..sort((a, b) => _number(b['frequenciaAnual']).compareTo(_number(a['frequenciaAnual'])));
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        const Padding(padding: EdgeInsets.fromLTRB(18, 18, 18, 10), child: _PageHeading(title: 'Comunidade & histórico', subtitle: 'Atualizações colaborativas e locais monitorados.')),
        const TabBar(tabs: [Tab(text: 'Tempo real'), Tab(text: 'Pontos crônicos'), Tab(text: 'Histórico')]),
        Expanded(child: TabBarView(children: [
          ListView(padding: const EdgeInsets.all(16), children: [
            Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: onRefresh, icon: const Icon(Icons.refresh), label: const Text('Atualizar'))),
            if (active.isEmpty) const _EmptyState(text: 'Sem ocorrências ativas.'),
            ...active.map((item) => _OccurrenceCard(item: item, onConfirm: loggedIn ? (action) => onConfirm(_number(item['id']).toInt(), action) : null)),
          ]),
          ListView(padding: const EdgeInsets.all(16), children: [
            if (topSpots.isEmpty) const _EmptyState(text: 'Nenhum ponto crônico cadastrado.'),
            ...topSpots.map((spot) => _SpotCard(spot: spot)),
          ]),
          ListView(padding: const EdgeInsets.all(16), children: [
            if (history.isEmpty) const _EmptyState(text: 'Ainda não há histórico disponível.'),
            ...history.map((item) => _HistoryCard(item: item)),
          ]),
        ])),
      ]),
    );
  }
}

class ManagementPage extends StatefulWidget {
  const ManagementPage({super.key, required this.spots, required this.occurrences, required this.city, required this.onCityChanged, required this.onSave, required this.onDelete, required this.onModerate, required this.loading, required this.onRefresh});
  final List<Map<String, dynamic>> spots;
  final List<Map<String, dynamic>> occurrences;
  final String city;
  final ValueChanged<String> onCityChanged;
  final Future<void> Function(Map<String, dynamic>, {int? id}) onSave;
  final Future<void> Function(int) onDelete;
  final Future<void> Function(int, String) onModerate;
  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  State<ManagementPage> createState() => _ManagementPageState();
}

class _ManagementPageState extends State<ManagementPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _district = TextEditingController();
  final _frequency = TextEditingController(text: '1');
  final _lat = TextEditingController(text: '-22.7391');
  final _lng = TextEditingController(text: '-47.3314');
  final _radius = TextEditingController(text: '140');
  final _cause = TextEditingController();
  final _source = TextEditingController(text: 'Cadastro Painel Web / Defesa Civil');
  String _city = _cities.first;
  String _risk = 'alto';
  int? _editingId;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _district.dispose();
    _frequency.dispose();
    _lat.dispose();
    _lng.dispose();
    _radius.dispose();
    _cause.dispose();
    _source.dispose();
    super.dispose();
  }

  void _resetForm() {
    _form.currentState?.reset();
    _name.clear();
    _district.clear();
    _frequency.text = '1';
    _lat.text = '-22.7391';
    _lng.text = '-47.3314';
    _radius.text = '140';
    _cause.clear();
    _source.text = 'Cadastro Painel Web / Defesa Civil';
    setState(() {
      _editingId = null;
      _city = _cities.first;
      _risk = 'alto';
    });
  }

  void _edit(Map<String, dynamic> spot) {
    setState(() {
      _editingId = _number(spot['id']).toInt();
      _city = spot['cidade'] as String? ?? _cities.first;
      _risk = spot['riscoNivel'] as String? ?? 'alto';
      _name.text = spot['nomeTrecho'] as String? ?? '';
      _district.text = spot['bairro'] as String? ?? '';
      _frequency.text = '${spot['frequenciaAnual'] ?? 1}';
      _lat.text = '${spot['latitude'] ?? ''}';
      _lng.text = '${spot['longitude'] ?? ''}';
      _radius.text = '${spot['raioMetros'] ?? 140}';
      _cause.text = spot['causaPrincipal'] as String? ?? '';
      _source.text = spot['fonteNoticia'] as String? ?? '';
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave({
        'cidade': _city,
        'nomeTrecho': _name.text.trim(),
        'bairro': _district.text.trim(),
        'riscoNivel': _risk,
        'frequenciaAnual': int.parse(_frequency.text),
        'latitude': double.parse(_lat.text.replaceAll(',', '.')),
        'longitude': double.parse(_lng.text.replaceAll(',', '.')),
        'raioMetros': int.parse(_radius.text),
        'causaPrincipal': _cause.text.trim(),
        'fonteNoticia': _source.text.trim(),
      }, id: _editingId);
      if (mounted) {
        _resetForm();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Local salvo e sincronizado com o SafeRoute.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final citySpots = _filterCity(widget.spots, widget.city);
    final ranked = [...citySpots]..sort((a, b) => _number(b['frequenciaAnual']).compareTo(_number(a['frequenciaAnual'])));
    final activeOccurrences = widget.occurrences.where((item) => ['ativo', 'confirmado'].contains(item['status'])).length;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(children: [
          Expanded(child: const _PageHeading(title: 'Gestão SafeRoute', subtitle: 'Painel regional de risco de alagamento e Defesa Civil.')),
          IconButton(tooltip: 'Atualizar dados', onPressed: widget.onRefresh, icon: const Icon(Icons.refresh)),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          _MetricCard(label: 'Locais monitorados', value: '${widget.spots.length}', color: _amber),
          _MetricCard(label: 'Ocorrências ativas', value: '$activeOccurrences', color: _red),
          _MetricCard(label: 'Cidades atendidas', value: '4', color: _cyan),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final form = _buildForm();
          final listing = _buildRankedList(ranked);
          if (constraints.maxWidth >= 1000) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: form),
              const SizedBox(width: 16),
              Expanded(flex: 7, child: listing),
            ]);
          }
          return Column(children: [form, const SizedBox(height: 16), listing]);
        }),
        const SizedBox(height: 18),
        Text('Moderação de ocorrências', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...widget.occurrences.take(8).map((item) => _ModerationCard(item: item, onModerate: (status) => widget.onModerate(_number(item['id']).toInt(), status))),
      ],
    );
  }

  Widget _buildForm() {
    return Card(
      color: _panel,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_editingId == null ? 'Cadastrar local de alagamento' : 'Editar local monitorado', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(initialValue: _city, decoration: const InputDecoration(labelText: 'Município'), items: _cities.map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(), onChanged: (value) => setState(() => _city = value ?? _cities.first)),
            const SizedBox(height: 10),
            TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nome da via / trecho'), validator: _required),
            const SizedBox(height: 10),
            TextFormField(controller: _district, decoration: const InputDecoration(labelText: 'Bairro / bacia')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(initialValue: _risk, decoration: const InputDecoration(labelText: 'Nível de risco histórico'), items: const [
              DropdownMenuItem(value: 'critico', child: Text('Crítico')),
              DropdownMenuItem(value: 'alto', child: Text('Alto')),
              DropdownMenuItem(value: 'moderado', child: Text('Moderado')),
            ], onChanged: (value) => setState(() => _risk = value ?? 'alto')),
            const SizedBox(height: 10),
            TextFormField(controller: _frequency, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Alagamentos já registrados (por ano)'), validator: (value) => (int.tryParse(value ?? '') == null || int.parse(value!) < 1) ? 'Informe ao menos 1 ocorrência' : null),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextFormField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude'), validator: _coordinate)),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude'), validator: _coordinate)),
            ]),
            const SizedBox(height: 10),
            TextFormField(controller: _radius, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Raio de risco (metros)'), validator: (value) => (int.tryParse(value ?? '') == null || int.parse(value!) < 1) ? 'Informe um raio válido' : null),
            const SizedBox(height: 10),
            TextFormField(controller: _cause, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: 'Causa / detalhes')),
            const SizedBox(height: 10),
            TextFormField(controller: _source, decoration: const InputDecoration(labelText: 'Fonte / referência')),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: _saving ? null : _submit, icon: const Icon(Icons.publish), label: Text(_saving ? 'Salvando...' : _editingId == null ? 'Salvar local' : 'Atualizar local')),
            if (_editingId != null) TextButton(onPressed: _resetForm, child: const Text('Cancelar edição')),
          ]),
        ),
      ),
    );
  }

  Widget _buildRankedList(List<Map<String, dynamic>> ranked) {
    return Card(
      color: _panel,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Trechos com maior recorrência', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(initialValue: widget.city, decoration: const InputDecoration(labelText: 'Filtrar cidade'), items: ['Todas', ..._cities].map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(), onChanged: (value) => widget.onCityChanged(value ?? 'Todas')),
          const SizedBox(height: 10),
          if (ranked.isEmpty) const _EmptyState(text: 'Nenhum local monitorado para este filtro.'),
          ...ranked.map((spot) => _SpotCard(spot: spot, actions: Wrap(spacing: 4, children: [
            IconButton(tooltip: 'Editar', onPressed: () => _edit(spot), icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Excluir', onPressed: () async {
              final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
                title: const Text('Excluir local?'),
                content: Text('Remover ${spot['nomeTrecho']} do monitoramento?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Excluir')),
                ],
              ));
              if (!mounted || confirmed != true) return;
              try {
                await widget.onDelete(_number(spot['id']).toInt());
              } catch (error) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
              }
            }, icon: const Icon(Icons.delete_outline, color: _red)),
          ]))),
          if (widget.loading) const LinearProgressIndicator(),
        ]),
      ),
    );
  }

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'Campo obrigatório' : null;
  String? _coordinate(String? value) => value == null || double.tryParse(value.replaceAll(',', '.')) == null ? 'Coordenada inválida' : null;
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.user, required this.anonymous, required this.dark, required this.onToggleTheme, required this.onLogout});
  final Map<String, dynamic>? user;
  final bool anonymous;
  final bool dark;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(18), children: [
      const _PageHeading(title: 'Perfil & acessibilidade', subtitle: 'Preferências do aplicativo SafeRoute.'),
      const SizedBox(height: 14),
      Card(color: _panel, child: ListTile(
        leading: const CircleAvatar(backgroundColor: _cyan, child: Icon(Icons.person, color: _ink)),
        title: Text(user?['nome'] as String? ?? 'Acesso anônimo'),
        subtitle: Text(user?['email'] as String? ?? 'Consulta somente leitura'),
      )),
      Card(color: _panel, child: SwitchListTile(
        secondary: const Icon(Icons.contrast),
        title: const Text('Tema escuro'),
        subtitle: const Text('Alto contraste com fundo noturno'),
        value: dark,
        onChanged: (_) => onToggleTheme(),
      )),
      Card(color: _panel, child: const ListTile(
        leading: Icon(Icons.accessibility_new, color: _cyan),
        title: Text('Acessibilidade'),
        subtitle: Text('Interface responsiva, texto escalável e navegação assistiva.'),
      )),
      if (!anonymous) FilledButton.icon(onPressed: onLogout, icon: const Icon(Icons.logout), label: const Text('Sair da conta')),
    ]);
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 3),
      Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Card(
        color: _panel,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.detail, required this.color, this.action});
  final IconData icon;
  final String title;
  final String detail;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _panel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(detail, style: Theme.of(context).textTheme.bodySmall),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
          ])),
        ]),
      ),
    );
  }
}

class _SpotCard extends StatelessWidget {
  const _SpotCard({required this.spot, this.actions});
  final Map<String, dynamic> spot;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final risk = spot['riscoNivel'] as String? ?? 'alto';
    final color = risk == 'critico' ? _red : risk == 'alto' ? _amber : _cyan;
    return Card(
      color: _panelAlt,
      child: ListTile(
        leading: Icon(Icons.water_drop, color: color),
        title: Text(spot['nomeTrecho'] as String? ?? 'Trecho sem nome', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${spot['cidade'] ?? ''} • ${spot['bairro'] ?? 'Região monitorada'}\n${spot['frequenciaAnual'] ?? 0} alagamentos registrados/ano • Risco ${risk.toUpperCase()}'),
        isThreeLine: true,
        trailing: actions ?? Text('${spot['frequenciaAnual'] ?? 0}/ano', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _OccurrenceCard extends StatelessWidget {
  const _OccurrenceCard({required this.item, required this.onConfirm});
  final Map<String, dynamic> item;
  final Future<void> Function(String action)? onConfirm;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _panel,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item['endereco'] as String? ?? 'Local sem endereço', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('${item['cidade'] ?? ''} • ${item['tipo'] ?? ''} • ${item['status'] ?? ''}', style: Theme.of(context).textTheme.bodySmall),
          if ((item['descricao'] as String?)?.isNotEmpty == true) Padding(padding: const EdgeInsets.only(top: 5), child: Text(item['descricao'] as String)),
          if (onConfirm != null) Wrap(spacing: 8, children: [
            TextButton.icon(onPressed: () => _run(context, 'confirmar'), icon: const Icon(Icons.thumb_up_outlined), label: Text('Confirmar (${item['confirmacoes'] ?? 0})')),
            TextButton.icon(onPressed: () => _run(context, 'liberar'), icon: const Icon(Icons.check_circle_outline), label: const Text('Liberada')),
          ]),
        ]),
      ),
    );
  }

  Future<void> _run(BuildContext context, String action) async {
    try {
      await onConfirm!(action);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registro atualizado.')));
    } catch (error) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    }
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route});
  final Map<String, dynamic> route;

  @override
  Widget build(BuildContext context) {
    final safe = route['blockingCount'] == 0;
    final hazards = route['hazards'] is List ? (route['hazards'] as List).length : 0;
    return Card(
      color: _panel,
      child: ListTile(
        leading: Icon(safe ? Icons.verified : Icons.warning_amber, color: safe ? Colors.greenAccent : _amber),
        title: Text(route['viaLabel'] as String? ?? 'Rota alternativa', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${route['statusBadge'] ?? 'Risco em avaliação'} • $hazards pontos de atenção'),
        trailing: Text('${route['distanceKm'] ?? '--'} km\n${route['durationMin'] ?? '--'} min', textAlign: TextAlign.end),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _panel,
      child: ListTile(
        leading: const Icon(Icons.history, color: _cyan),
        title: Text(item['localNome'] as String? ?? 'Local'),
        subtitle: Text('${item['cidade'] ?? ''} • ${item['quantidadeTotal'] ?? 0} registros • ${item['quantidadeConfirmadas'] ?? 0} confirmados'),
      ),
    );
  }
}

class _ModerationCard extends StatelessWidget {
  const _ModerationCard({required this.item, required this.onModerate});
  final Map<String, dynamic> item;
  final Future<void> Function(String status) onModerate;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _panel,
      child: ListTile(
        title: Text(item['endereco'] as String? ?? 'Ocorrência'),
        subtitle: Text('${item['cidade'] ?? ''} • ${item['tipo'] ?? ''} • ${item['status'] ?? ''}'),
        trailing: Wrap(spacing: 0, children: [
          IconButton(tooltip: 'Aprovar', onPressed: () => _moderate(context, 'confirmado'), icon: const Icon(Icons.check, color: Colors.green)),
          IconButton(tooltip: 'Liberar', onPressed: () => _moderate(context, 'liberado'), icon: const Icon(Icons.done_all, color: _cyan)),
          IconButton(tooltip: 'Remover', onPressed: () => _moderate(context, 'removido'), icon: const Icon(Icons.delete_outline, color: _red)),
        ]),
      ),
    );
  }

  Future<void> _moderate(BuildContext context, String status) async {
    try {
      await onModerate(status);
    } catch (error) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(18), child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium));
}

List<Map<String, dynamic>> _listMaps(dynamic value) {
  if (value is! List) return [];
  return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

List<Map<String, dynamic>> _filterCity(List<Map<String, dynamic>> values, String city) {
  if (city == 'Todas') return values;
  return values.where((value) => value['cidade'] == city).toList();
}

LatLng _cityCenter(String city) {
  switch (city) {
    case "Santa Bárbara d'Oeste":
      return const LatLng(-22.7539, -47.4147);
    case 'Nova Odessa':
      return const LatLng(-22.7794, -47.2952);
    case 'Sumaré':
      return const LatLng(-22.8219, -47.2669);
    default:
      return const LatLng(-22.772, -47.335);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

void main() {
  runApp(const SafeRouteApp());
}
