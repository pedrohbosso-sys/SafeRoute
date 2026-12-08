import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/safe_route_api.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/map_tiles.dart';
import '../widgets/sr_components.dart';

/// Tela 2: Mapa principal, busca de destino, clima, camadas e ocorrências.
class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.palette,
    required this.api,
    required this.selectedCity,
    required this.occurrences,
    required this.chronicSpots,
    required this.weatherCities,
    required this.rainAlerts,
    required this.hasHighRainRisk,
    required this.calculatedRoutes,
    required this.activeRoute,
    required this.onCityChanged,
    required this.onSelectPlace,
    required this.onOpenReport,
    required this.onOpenConfirm,
    required this.onOpenCommunity,
    required this.onSpeakSummary,
    required this.onShowToast,
  });

  final SrPalette palette;
  final SafeRouteApi api;
  final String selectedCity;
  final List<Map<String, dynamic>> occurrences;
  final List<Map<String, dynamic>> chronicSpots;
  final List<Map<String, dynamic>> weatherCities;
  final List<Map<String, dynamic>> rainAlerts;
  final bool hasHighRainRisk;
  final List<Map<String, dynamic>> calculatedRoutes;
  final Map<String, dynamic>? activeRoute;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<Map<String, dynamic>> onSelectPlace;
  final VoidCallback onOpenReport;
  final ValueChanged<int> onOpenConfirm;
  final VoidCallback onOpenCommunity;
  final VoidCallback onSpeakSummary;
  final ValueChanged<String> onShowToast;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final _searchCtrl = TextEditingController();
  final _mapCtrl = MapController();
  Timer? _debounce;
  List<Map<String, dynamic>> _suggestions = [];
  bool _showOccurrences = true;
  bool _showChronic = true;
  bool _showRain = true;
  bool _showRoutes = true;
  final LatLng _userGps = const LatLng(-22.7391, -47.3314);

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final occs = _activeOccurrences();
    final spots = filterByCity(widget.chronicSpots, widget.selectedCity);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildSearchBar(p),
        if (_suggestions.isNotEmpty) _buildSearchResults(p),
        const SizedBox(height: 10),
        _buildCityChips(p),
        if (widget.hasHighRainRisk) ...[
          const SizedBox(height: 10),
          _buildRainAlertBanner(p),
        ],
        const SizedBox(height: 10),
        _buildLayerControls(p),
        const SizedBox(height: 10),
        _buildInteractiveMap(p, occs, spots),
        const SizedBox(height: 10),
        _buildStatsRow(p, occs.length, spots.length),
        const SizedBox(height: 12),
        _buildOccurrencesSection(p, occs),
      ],
    );
  }

  List<Map<String, dynamic>> _activeOccurrences() {
    return filterByCity(widget.occurrences, widget.selectedCity)
        .where((o) => o['status'] == 'ativo' || o['status'] == 'confirmado')
        .toList();
  }

  Widget _buildSearchBar(SrPalette p) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(Icons.search, color: p.cyan, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Para onde você quer ir?',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          IconButton(
            onPressed: widget.onSpeakSummary,
            icon: Icon(Icons.volume_up, size: 19, color: p.muted),
            tooltip: 'Leitura por voz do mapa',
          ),
        ],
      ),
    );
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final q = raw.trim();
    if (q.length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      try {
        final data = await widget.api.request(
          '/places/search?q=${Uri.encodeQueryComponent(q)}',
        );
        if (mounted) setState(() => _suggestions = asMapList(data));
      } catch (_) {
        if (mounted) setState(() => _suggestions = []);
      }
    });
  }

  Widget _buildSearchResults(SrPalette p) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SrCard(
        palette: p,
        padding: EdgeInsets.zero,
        child: Column(
          children: _suggestions.map((place) {
            return ListTile(
              dense: true,
              title: Text(
                '${place['name'] ?? ''}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${place['neighborhood'] ?? ''} • ${place['city'] ?? ''}',
                style: TextStyle(fontSize: 10, color: p.muted),
              ),
              trailing: Icon(Icons.north_east, size: 16, color: p.cyan),
              onTap: () {
                _searchCtrl.text = '${place['name']} (${place['city']})';
                setState(() => _suggestions = []);
                widget.onSelectPlace(place);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCityChips(SrPalette p) {
    const items = [
      ('Todas', 'Todas (4 cidades)'),
      ('Americana', 'Americana'),
      ("Santa Bárbara d'Oeste", 'SBO'),
      ('Nova Odessa', 'Nova Odessa'),
      ('Sumaré', 'Sumaré'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((entry) {
          final active = widget.selectedCity == entry.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _selectCity(entry.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: active ? p.primary : p.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: active ? p.primary : p.border),
                ),
                child: Text(
                  entry.$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active ? p.onPrimary : p.text,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _selectCity(String city) {
    widget.onCityChanged(city);
    final (center, zoom) = cityCameraOf(city);
    _mapCtrl.move(center, zoom);
  }

  Widget _buildRainAlertBanner(SrPalette p) {
    final top = widget.rainAlerts.isNotEmpty ? widget.rainAlerts.first : null;
    final cityW = _currentCityWeather();
    final title = top?['titulo'] as String? ?? 'Risco de Chuva Forte';
    final msg = top?['mensagem'] as String? ??
        'Precipitação prevista (${cityW?['probabilidadeChuva'] ?? 80}%). Evite vias crônicas.';
    final mm = top?['precipitacaoMm'] ?? cityW?['precipitacaoMm'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.dangerBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.danger.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _rainIconBox(p),
          const SizedBox(width: 10),
          Expanded(child: _rainBannerBody(p, title, msg, '$mm mm')),
          const SizedBox(width: 8),
          _speakRainButton(p),
        ],
      ),
    );
  }

  Widget _rainIconBox(SrPalette p) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: p.danger,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.flood, color: Colors.white, size: 20),
    );
  }

  Widget _rainBannerBody(SrPalette p, String title, String msg, String mm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            SrBadge(
              label: 'ALERTA DE CHUVA',
              bgColor: p.danger,
              textColor: Colors.white,
            ),
            Text(
              mm,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: p.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        Text(msg, style: TextStyle(fontSize: 11, color: p.muted)),
      ],
    );
  }

  Widget _speakRainButton(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: widget.onSpeakSummary,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: p.danger,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.campaign, size: 15, color: Colors.white),
            SizedBox(width: 4),
            Text(
              'Ouvir',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLayerControls(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(8),
      radius: 12,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _layerCheck(p, 'Ocorrências', _showOccurrences, const Color(0xFFE63946),
                (v) => setState(() => _showOccurrences = v)),
            const SizedBox(width: 6),
            _layerCheck(p, 'Pts Crônicos', _showChronic, const Color(0xFFF59E0B),
                (v) => setState(() => _showChronic = v)),
            const SizedBox(width: 6),
            _layerCheck(p, 'Radar Chuva', _showRain, const Color(0xFF00B4D8),
                (v) => setState(() => _showRain = v)),
            const SizedBox(width: 6),
            _layerCheck(p, 'Rotas', _showRoutes, const Color(0xFF10B981),
                (v) => setState(() => _showRoutes = v)),
          ],
        ),
      ),
    );
  }

  Widget _layerCheck(
    SrPalette p,
    String label,
    bool value,
    Color accent,
    ValueChanged<bool> onChanged,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged(!value),
      child: SrCardAlt(
        palette: p,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        radius: 8,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              value ? Icons.check_box : Icons.check_box_outline_blank,
              size: 16,
              color: value ? accent : p.muted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveMap(
    SrPalette p,
    List<Map<String, dynamic>> occs,
    List<Map<String, dynamic>> spots,
  ) {
    final (center, zoom) = cityCameraOf(widget.selectedCity);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 330,
        decoration: BoxDecoration(border: Border.all(color: p.border)),
        child: Stack(
          children: [
            _buildFlutterMap(center, zoom, occs, spots),
            _buildMapLegend(),
            _buildGpsButton(p),
            _buildReportFab(p),
          ],
        ),
      ),
    );
  }

  Widget _buildFlutterMap(
    LatLng center,
    double zoom,
    List<Map<String, dynamic>> occs,
    List<Map<String, dynamic>> spots,
  ) {
    return FlutterMap(
      mapController: _mapCtrl,
      options: MapOptions(initialCenter: center, initialZoom: zoom),
      children: [
        buildSafeRouteTileLayer(widget.palette),
        CircleLayer(circles: _buildMapCircles(spots)),
        if (_showRoutes) PolylineLayer(polylines: _buildRoutePolylines()),
        MarkerLayer(markers: _buildMapMarkers(occs, spots)),
      ],
    );
  }

  List<CircleMarker> _buildMapCircles(List<Map<String, dynamic>> spots) {
    final circles = <CircleMarker>[];
    if (_showChronic) {
      for (final s in spots) {
        circles.add(CircleMarker(
          point: LatLng(asDouble(s['latitude']), asDouble(s['longitude'])),
          radius: asDouble(s['raioMetros'], 130),
          useRadiusInMeter: true,
          color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
          borderColor: const Color(0xFFF59E0B),
          borderStrokeWidth: 2,
        ));
      }
    }
    if (_showRain && widget.hasHighRainRisk) {
      circles.addAll(_rainZones());
    }
    return circles;
  }

  List<CircleMarker> _rainZones() {
    const coords = [
      (-22.743, -47.330, 1600.0),
      (-22.755, -47.415, 1400.0),
      (-22.783, -47.295, 1300.0),
      (-22.822, -47.271, 1500.0),
    ];
    return coords
        .map((c) => CircleMarker(
              point: LatLng(c.$1, c.$2),
              radius: c.$3,
              useRadiusInMeter: true,
              color: const Color(0xFF00B4D8).withValues(alpha: 0.14),
              borderColor: const Color(0xFF00B4D8),
              borderStrokeWidth: 1,
            ))
        .toList();
  }

  List<Polyline> _buildRoutePolylines() {
    final top = widget.activeRoute ??
        (widget.calculatedRoutes.isNotEmpty ? widget.calculatedRoutes.first : null);
    if (top == null || top['coords'] is! List) return [];
    final pts = (top['coords'] as List)
        .map((e) => LatLng(asDouble(e[0]), asDouble(e[1])))
        .toList();
    final safe = top['blockingCount'] == 0;
    return [
      Polyline(
        points: pts,
        strokeWidth: 5,
        color: safe ? const Color(0xFF10B981) : const Color(0xFFEF4444),
      ),
    ];
  }

  List<Marker> _buildMapMarkers(
    List<Map<String, dynamic>> occs,
    List<Map<String, dynamic>> spots,
  ) {
    final markers = <Marker>[];
    if (_showChronic) {
      markers.addAll(spots.map((s) => _pinMarker(
            LatLng(asDouble(s['latitude']), asDouble(s['longitude'])),
            const Color(0xFFD97706),
            Icons.flood,
            () => widget.onShowToast('${s['nomeTrecho']} (${s['cidade']})'),
          )));
    }
    if (_showOccurrences) {
      markers.addAll(occs.map((o) {
        final meta = typeMetaOf(o['tipo'] as String?);
        final id = asDouble(o['id']).toInt();
        return _pinMarker(
          LatLng(asDouble(o['latitude']), asDouble(o['longitude'])),
          meta.color,
          meta.icon,
          () => widget.onOpenConfirm(id),
        );
      }));
    }
    markers.add(_gpsUserMarker());
    return markers;
  }

  Marker _pinMarker(
    LatLng point,
    Color color,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Marker(
      point: point,
      width: 34,
      height: 34,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
      ),
    );
  }

  Marker _gpsUserMarker() {
    return Marker(
      point: _userGps,
      width: 18,
      height: 18,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF00B4D8),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }

  Widget _buildMapLegend() {
    return Positioned(
      top: 10,
      left: 10,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xD90F172A),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LegendDot(color: Color(0xFFEF4444), label: 'Alagamento/Bloqueio'),
            SizedBox(width: 8),
            _LegendDot(color: Color(0xFFFBBF24), label: 'Crônico'),
            SizedBox(width: 8),
            _LegendDot(color: Color(0xFF34D399), label: 'Rota Segura'),
          ],
        ),
      ),
    );
  }

  Widget _buildGpsButton(SrPalette p) {
    return Positioned(
      bottom: 56,
      right: 12,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          _mapCtrl.move(_userGps, 15);
          widget.onShowToast('GPS centralizado em Americana - SP.');
        },
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.card,
            shape: BoxShape.circle,
            border: Border.all(color: p.border),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
          ),
          child: Icon(Icons.my_location, size: 20, color: p.cyan),
        ),
      ),
    );
  }

  Widget _buildReportFab(SrPalette p) {
    return Positioned(
      bottom: 12,
      left: 12,
      child: SrPrimaryButton(
        palette: p,
        radius: 999,
        icon: Icons.add_location_alt,
        label: '+ Reportar Ocorrência',
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onPressed: widget.onOpenReport,
      ),
    );
  }

  Widget _buildStatsRow(SrPalette p, int occCount, int spotCount) {
    final cityW = _currentCityWeather();
    final prob = cityW?['probabilidadeChuva'] ?? '--';
    return Row(
      children: [
        Expanded(child: _statBox(p, '$occCount', 'Alertas Ativos', p.danger)),
        const SizedBox(width: 8),
        Expanded(child: _statBox(p, '$spotCount', 'Locais Crônicos', p.warn)),
        const SizedBox(width: 8),
        Expanded(child: _statBox(p, '$prob%', 'Prob. Chuva', p.cyan)),
      ],
    );
  }

  Widget _statBox(SrPalette p, String val, String label, Color color) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      radius: 12,
      child: Column(
        children: [
          Text(
            val,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: p.muted, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildOccurrencesSection(
    SrPalette p,
    List<Map<String, dynamic>> occs,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Ocorrências Ativas na Região',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            InkWell(
              onTap: widget.onOpenCommunity,
              child: Text(
                'Ver todas & Crônicos →',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: p.cyan,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (occs.isEmpty)
          SrCard(
            palette: p,
            child: Text(
              'Nenhuma ocorrência ativa registrada para ${widget.selectedCity}.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
          )
        else
          ...occs.take(4).map(
                (o) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SrOccurrenceCard(
                    palette: p,
                    item: o,
                    onTap: () => widget.onOpenConfirm(asDouble(o['id']).toInt()),
                  ),
                ),
              ),
      ],
    );
  }

  Map<String, dynamic>? _currentCityWeather() {
    final target =
        widget.selectedCity == 'Todas' ? 'Americana' : widget.selectedCity;
    for (final w in widget.weatherCities) {
      if (w['cidade'] == target) return w;
    }
    return widget.weatherCities.isNotEmpty ? widget.weatherCities.first : null;
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 10),
        ),
      ],
    );
  }
}
