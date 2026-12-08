import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/admin_page.dart';
import 'pages/auth_page.dart';
import 'pages/community_page.dart';
import 'pages/confirm_page.dart';
import 'pages/map_page.dart';
import 'pages/profile_page.dart';
import 'pages/report_page.dart';
import 'pages/routes_page.dart';
import 'services/safe_route_api.dart';
import 'theme/app_theme.dart';
import 'utils/formatters.dart';
import 'widgets/sr_components.dart';
import 'widgets/sr_modals.dart';

void main() => runApp(const SafeRouteApp());

/// Aplicação principal SafeRoute com design alinhado ao mobile web.
class SafeRouteApp extends StatefulWidget {
  const SafeRouteApp({super.key});

  @override
  State<SafeRouteApp> createState() => _SafeRouteAppState();
}

class _SafeRouteAppState extends State<SafeRouteApp> {
  late final SafeRouteApi _api = SafeRouteApi(resolveApiBase());
  final _navKey = GlobalKey<NavigatorState>();

  Map<String, dynamic>? _user;
  String? _token;
  bool _anonymous = false;
  bool _ready = false;
  bool _loading = false;
  bool _adminMode = false;
  int _tabIndex = 0;
  int? _confirmOccId;
  String _city = 'Todas';
  String? _authError;
  String? _toastMsg;
  Timer? _toastTimer;

  A11ySettings _a11y = const A11ySettings();
  List<Map<String, dynamic>> _occurrences = [];
  List<Map<String, dynamic>> _spots = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _weatherCities = [];
  List<Map<String, dynamic>> _rainAlerts = [];
  bool _hasHighRainRisk = false;

  String _routeMode = 'carro';
  final LatLng _originCoords = const LatLng(-22.7391, -47.3314);
  String _originLabel = 'Centro, Americana - SP';
  LatLng _destCoords = const LatLng(-22.8225, -47.2740);
  String _destLabel = 'Vila Diva, Sumaré - SP';
  List<Map<String, dynamic>> _routes = [];
  Map<String, dynamic>? _activeRoute;
  bool _routeWarning = false;
  String? _warningMsg;

  @override
  void initState() {
    super.initState();
    if (kIsWeb &&
        (Uri.base.path == '/admin' || Uri.base.path == '/admin.html')) {
      _adminMode = true;
      _anonymous = true;
    }
    _restoreSession();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final rawA11y = prefs.getString('sr_a11y');
    if (rawA11y != null) {
      _a11y = A11ySettings.fromJson(
        Map<String, dynamic>.from(jsonDecode(rawA11y) as Map),
      );
      if (_a11y.pcdRoute) _routeMode = 'pcd';
    }
    _token = prefs.getString('sr_token');
    _api.token = _token;
    final savedUser = prefs.getString('sr_user');
    if (savedUser != null && _token != null) {
      _user = Map<String, dynamic>.from(jsonDecode(savedUser) as Map);
      await _loadData();
    } else if (_adminMode) {
      await _loadData();
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SrPalette.of(_a11y.theme);
    return MaterialApp(
      navigatorKey: _navKey,
      title: 'SafeRoute — Navegação Inteligente e Colaborativa',
      debugShowCheckedModeBanner: false,
      theme: buildSafeRouteTheme(palette),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data:
              mq.copyWith(textScaler: TextScaler.linear(_a11y.textScaleFactor)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _buildRoot(palette),
    );
  }

  Widget _buildRoot(SrPalette palette) {
    if (!_ready) {
      return Scaffold(
        backgroundColor: palette.bg,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_adminMode) return _buildAdminView(palette);
    return _buildMobileShellFrame(palette);
  }

  Widget _buildMobileShellFrame(SrPalette palette) {
    final wide = MediaQuery.sizeOf(context).width >= 768;
    final content = Stack(
      children: [
        _buildShellContent(palette),
        if (_toastMsg != null) _buildToastBanner(),
      ],
    );
    if (!wide)
      return Scaffold(
          backgroundColor: palette.bg, body: SafeArea(child: content));
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1922), Color(0xFF0F172A), Color(0xFF09252E)],
          ),
        ),
        child: Column(
          children: [
            SrDesktopUtilityBar(onOpenAdmin: _openAdminMode),
            Expanded(child: _desktopFrameBox(palette, content)),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _desktopFrameBox(SrPalette palette, Widget child) {
    return Center(
      child: Container(
        width: 440,
        constraints: const BoxConstraints(maxHeight: 844),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.bg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0x99334155)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x8C000000),
              blurRadius: 70,
              offset: Offset(0, 25),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _buildShellContent(SrPalette palette) {
    if (_user == null && !_anonymous) {
      return AuthPage(
        palette: palette,
        loading: _loading,
        error: _authError,
        onLogin: _login,
        onRegister: _register,
        onAnonymous: _openAnonymous,
        onOpenA11y: () => _openA11yModal(palette),
        onOpenAdmin: _openAdminMode,
      );
    }
    return Column(
      children: [
        SrMobileHeader(
          palette: palette,
          cityInfo: _headerCityWeather(),
          selectedCity: _city,
          hasRainAlert: _hasHighRainRisk,
          initials: _user == null
              ? 'AN'
              : initialsFromName(_user!['nome'] as String?),
          onOpenA11y: () => _openA11yModal(palette),
          onOpenWeather: () => _openWeatherModal(palette),
          onOpenProfile: () => setState(() {
            _confirmOccId = null;
            _tabIndex = 4;
          }),
        ),
        Expanded(child: _buildCurrentScreen(palette)),
        SrBottomNav(
          palette: palette,
          activeIndex: _confirmOccId != null ? 3 : _tabIndex,
          onSelect: (idx) => setState(() {
            _confirmOccId = null;
            _tabIndex = idx;
          }),
        ),
      ],
    );
  }

  Widget _buildCurrentScreen(SrPalette palette) {
    if (_confirmOccId != null) {
      final occ = _findOccurrence(_confirmOccId!);
      if (occ != null) return _buildConfirmPage(palette, occ);
    }
    return IndexedStack(
      index: _tabIndex,
      children: [
        _buildMapPage(palette),
        _buildRoutesPage(palette),
        _buildReportPage(palette),
        _buildCommunityPage(palette),
        _buildProfilePage(palette),
      ],
    );
  }

  Widget _buildMapPage(SrPalette p) => MapPage(
        palette: p,
        api: _api,
        selectedCity: _city,
        occurrences: _occurrences,
        chronicSpots: _spots,
        weatherCities: _weatherCities,
        rainAlerts: _rainAlerts,
        hasHighRainRisk: _hasHighRainRisk,
        calculatedRoutes: _routes,
        activeRoute: _activeRoute,
        onCityChanged: (c) => setState(() => _city = c),
        onSelectPlace: _onPlaceSelectedFromMap,
        onOpenReport: () => setState(() => _tabIndex = 2),
        onOpenConfirm: (id) => setState(() => _confirmOccId = id),
        onOpenCommunity: () => setState(() => _tabIndex = 3),
        onSpeakSummary: _speakSummaryToast,
        onShowToast: _showToast,
      );

  Widget _buildRoutesPage(SrPalette p) => RoutesPage(
        palette: p,
        api: _api,
        originLabel: _originLabel,
        originCoords: _originCoords,
        destLabel: _destLabel,
        destCoords: _destCoords,
        mode: _routeMode,
        routes: _routes,
        activeRoute: _activeRoute,
        occurrences: _occurrences,
        chronicSpots: _spots,
        safeRouteWarning: _routeWarning,
        warningMessage: _warningMsg,
        hasHighRainRisk: _hasHighRainRisk,
        loading: _loading,
        onModeChanged: (m) => setState(() => _routeMode = m),
        onSelectRoute: (idx) => setState(() => _activeRoute = _routes[idx]),
        onCalculate: _calculateRoutes,
        onUseGps: () {
          setState(() => _originLabel = 'Centro, Americana - SP');
          _showToast('Origem definida para GPS atual.');
        },
        onShowToast: _showToast,
      );

  Widget _buildReportPage(SrPalette p) => ReportPage(
        palette: p,
        loggedIn: _token != null && _user != null,
        onBackToMap: () => setState(() => _tabIndex = 0),
        onGoLogin: _requireLogin,
        onSubmitReport: _submitReport,
        onShowToast: _showToast,
      );

  Widget _buildCommunityPage(SrPalette p) => CommunityPage(
        palette: p,
        selectedCity: _city,
        occurrences: _occurrences,
        chronicSpots: _spots,
        history: _history,
        onOpenConfirm: (id) => setState(() => _confirmOccId = id),
        onOpenAdmin: _openAdminMode,
      );

  Widget _buildProfilePage(SrPalette p) => ProfilePage(
        palette: p,
        user: _user,
        a11y: _a11y,
        onA11yChanged: _updateA11y,
        onSpeakSummary: _speakSummaryToast,
        onOpenAdmin: _openAdminMode,
        onGoAuth: _requireLogin,
        onLogout: _logout,
      );

  Widget _buildConfirmPage(SrPalette p, Map<String, dynamic> occ) =>
      ConfirmPage(
        palette: p,
        occurrence: occ,
        currentUserId: _user?['id']?.toString(),
        onBack: () => setState(() => _confirmOccId = null),
        onAction: (action, {descricao = ''}) =>
            _sendConfirmAction(occ, action, descricao),
        onCalcDetour: () => _calcDetourFromOccurrence(occ),
        onSpeak: () => _showToast(
          '${occ['tipo']} em ${occ['cidade']}, ${occ['endereco']}.',
        ),
      );

  Widget _buildAdminView(SrPalette p) => AdminPage(
        palette: p,
        spots: _spots,
        occurrences: _occurrences,
        city: _city,
        loading: _loading,
        onCityChanged: (c) => setState(() => _city = c),
        onSaveSpot: _saveSpot,
        onDeleteSpot: _deleteSpot,
        onModerate: _moderate,
        onRefresh: _loadData,
        onBackToMobile: () => setState(() => _adminMode = false),
        onShowToast: _showToast,
      );

  Widget _buildToastBanner() {
    return Positioned(
      top: 14,
      left: 20,
      right: 20,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0x6622D3EE)),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 14)],
          ),
          child: Text(
            _toastMsg!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastMsg = msg);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toastMsg = null);
    });
  }

  void _speakSummaryToast() {
    final active = _occurrences
        .where((o) => o['status'] == 'ativo' || o['status'] == 'confirmado')
        .length;
    final rain =
        _hasHighRainRisk ? 'Alerta de chuva ativo.' : 'Sem chuva forte.';
    _showToast(
        '$active ocorrências ativas • ${_spots.length} pts crônicos • $rain');
  }

  Future<void> _updateA11y(A11ySettings next) async {
    setState(() {
      _a11y = next;
      if (next.pcdRoute) _routeMode = 'pcd';
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sr_a11y', jsonEncode(next.toJson()));
  }

  Future<void> _login(String email, String password) async {
    setState(() {
      _loading = true;
      _authError = null;
    });
    try {
      final res = await _api.request(
        '/auth/login',
        method: 'POST',
        body: {'email': email, 'senha': password},
      ) as Map<String, dynamic>;
      await _persistAuth(res);
      _showToast('Bem-vindo(a), ${_user?['nome']}!');
    } catch (err) {
      setState(
          () => _authError = err.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _register(Map<String, dynamic> payload) async {
    setState(() {
      _loading = true;
      _authError = null;
    });
    try {
      final res = await _api.request(
        '/auth/register',
        method: 'POST',
        body: payload,
      ) as Map<String, dynamic>;
      await _persistAuth(res);
      _showToast('Cadastro realizado! Você já pode reportar ocorrências.');
    } catch (err) {
      setState(
          () => _authError = err.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _persistAuth(Map<String, dynamic> result) async {
    _token = result['token'] as String?;
    _user = Map<String, dynamic>.from(result['user'] as Map);
    _api.token = _token;
    _anonymous = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sr_token', _token!);
    await prefs.setString('sr_user', jsonEncode(_user));
    await _loadData();
    if (mounted) setState(() => _tabIndex = 0);
  }

  Future<void> _openAnonymous() async {
    setState(() {
      _anonymous = true;
      _user = null;
      _token = null;
      _api.token = null;
      _tabIndex = 0;
    });
    await _loadData();
    _showToast('Modo consulta anônima ativo (RN01).');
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
      _confirmOccId = null;
      _tabIndex = 0;
    });
    _showToast('Você saiu da conta.');
  }

  void _requireLogin() {
    setState(() {
      _anonymous = false;
      _confirmOccId = null;
      _tabIndex = 0;
    });
  }

  void _openAdminMode() {
    setState(() => _adminMode = true);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        _api.request('/occurrences'),
        _api.request('/chronic-spots?onlyActive=true'),
        _api.request('/history'),
        _api.request('/weather'),
      ]);
      if (!mounted) return;
      final weather = Map<String, dynamic>.from(res[3] as Map);
      setState(() {
        _occurrences = asMapList(res[0]);
        _spots = asMapList(res[1]);
        _history = asMapList(res[2]);
        _weatherCities = asMapList(weather['cities']);
        _rainAlerts = asMapList(weather['rainAlerts']);
        _hasHighRainRisk = weather['hasHighRainRisk'] == true;
      });
    } catch (_) {
      _showToast('Aviso: falha parcial ao sincronizar com o servidor.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _calculateRoutes(
      String origin, String dest, LatLng destPt) async {
    setState(() {
      _loading = true;
      _originLabel = origin;
      _destLabel = dest;
      _destCoords = destPt;
    });
    try {
      final res = Map<String, dynamic>.from(await _api.request(
        '/routes/calculate',
        method: 'POST',
        body: {
          'origin': {
            'lat': _originCoords.latitude,
            'lng': _originCoords.longitude,
            'label': origin
          },
          'destination': {
            'lat': destPt.latitude,
            'lng': destPt.longitude,
            'label': dest
          },
          'mode': _routeMode,
        },
      ) as Map);
      if (!mounted) return;
      final list = asMapList(res['routes']);
      setState(() {
        _routes = list;
        _activeRoute = list.isNotEmpty ? list.first : null;
        _routeWarning = res['safeRouteWarning'] == true;
        _warningMsg = res['warningMessage'] as String?;
      });
    } catch (err) {
      _showToast(err.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onPlaceSelectedFromMap(Map<String, dynamic> place) {
    final dest = LatLng(asDouble(place['lat']), asDouble(place['lng']));
    final label = '${place['name']}, ${place['city']}';
    setState(() => _tabIndex = 1);
    _calculateRoutes(_originLabel, label, dest);
  }

  Future<void> _submitReport(Map<String, dynamic> body) async {
    await _api.request('/occurrences', method: 'POST', body: body);
    await _loadData();
    if (mounted) setState(() => _tabIndex = 0);
    _showToast('Ocorrência registrada e publicada no mapa!');
  }

  Future<void> _sendConfirmAction(
    Map<String, dynamic> occ,
    String action,
    String desc,
  ) async {
    if (_token == null || _user == null) {
      _showToast('Faça login para confirmar, liberar ou denunciar (RN01).');
      _requireLogin();
      return;
    }
    try {
      await _api.request(
        '/occurrences/${asDouble(occ['id']).toInt()}/confirm',
        method: 'POST',
        body: {'action': action, 'descricao': desc},
      );
      await _loadData();
      _showToast('Avaliação registrada com sucesso.');
    } catch (err) {
      _showToast(err.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _calcDetourFromOccurrence(Map<String, dynamic> occ) {
    final dest = LatLng(
      asDouble(occ['latitude']) + 0.012,
      asDouble(occ['longitude']) + 0.012,
    );
    setState(() {
      _confirmOccId = null;
      _tabIndex = 1;
    });
    _calculateRoutes(_originLabel, 'Destino após ${occ['endereco']}', dest);
  }

  Future<void> _saveSpot(Map<String, dynamic> body, {int? id}) async {
    await _api.request(
      id == null ? '/chronic-spots' : '/chronic-spots/$id',
      method: id == null ? 'POST' : 'PUT',
      body: body,
    );
    await _loadData();
  }

  Future<void> _deleteSpot(int id) async {
    await _api.request('/chronic-spots/$id', method: 'DELETE');
    await _loadData();
  }

  Future<void> _moderate(int id, String status) async {
    await _api.request(
      '/occurrences/$id/moderate',
      method: 'PATCH',
      body: {'status': status},
    );
    await _loadData();
  }

  void _openWeatherModal(SrPalette palette) {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    showSrWeatherModal(
      context: ctx,
      palette: palette,
      cities: _weatherCities,
      rainAlerts: _rainAlerts,
    );
  }

  void _openA11yModal(SrPalette palette) {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    showSrA11yModal(
      context: ctx,
      palette: palette,
      settings: _a11y,
      onChanged: _updateA11y,
      onSpeakSummary: _speakSummaryToast,
    );
  }

  Map<String, dynamic>? _headerCityWeather() {
    final target = _city == 'Todas' ? 'Americana' : _city;
    for (final w in _weatherCities) {
      if (w['cidade'] == target) return w;
    }
    return _weatherCities.isNotEmpty ? _weatherCities.first : null;
  }

  Map<String, dynamic>? _findOccurrence(int id) {
    for (final o in _occurrences) {
      if (asDouble(o['id']).toInt() == id) return o;
    }
    return null;
  }
}
