import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/safe_route_api.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/map_tiles.dart';
import '../widgets/sr_components.dart';

/// Tela 3: Escolha de rota segura, comparação no mapa e navegação ativa.
class RoutesPage extends StatefulWidget {
  const RoutesPage({
    super.key,
    required this.palette,
    required this.api,
    required this.originLabel,
    required this.originCoords,
    required this.destLabel,
    required this.destCoords,
    required this.mode,
    required this.routes,
    required this.activeRoute,
    required this.occurrences,
    required this.chronicSpots,
    required this.safeRouteWarning,
    required this.warningMessage,
    required this.hasHighRainRisk,
    required this.loading,
    required this.onModeChanged,
    required this.onSelectRoute,
    required this.onCalculate,
    required this.onUseGps,
    required this.onShowToast,
  });

  final SrPalette palette;
  final SafeRouteApi api;
  final String originLabel;
  final LatLng originCoords;
  final String destLabel;
  final LatLng destCoords;
  final String mode;
  final List<Map<String, dynamic>> routes;
  final Map<String, dynamic>? activeRoute;
  final List<Map<String, dynamic>> occurrences;
  final List<Map<String, dynamic>> chronicSpots;
  final bool safeRouteWarning;
  final String? warningMessage;
  final bool hasHighRainRisk;
  final bool loading;
  final ValueChanged<String> onModeChanged;
  final ValueChanged<int> onSelectRoute;
  final Future<void> Function(String origin, String dest, LatLng destPt) onCalculate;
  final VoidCallback onUseGps;
  final ValueChanged<String> onShowToast;

  @override
  State<RoutesPage> createState() => _RoutesPageState();
}

class _RoutesPageState extends State<RoutesPage> {
  late final TextEditingController _originCtrl;
  late final TextEditingController _destCtrl;
  late LatLng _destCoords;
  Timer? _debounce;
  List<Map<String, dynamic>> _suggestions = [];
  bool _navActive = false;
  int _navStep = 0;

  @override
  void initState() {
    super.initState();
    _originCtrl = TextEditingController(text: widget.originLabel);
    _destCtrl = TextEditingController(text: widget.destLabel);
    _destCoords = widget.destCoords;
  }

  @override
  void didUpdateWidget(covariant RoutesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destLabel != widget.destLabel) {
      _destCtrl.text = widget.destLabel;
      _destCoords = widget.destCoords;
    }
    if (oldWidget.originLabel != widget.originLabel) {
      _originCtrl.text = widget.originLabel;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _originCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildHeader(p),
        const SizedBox(height: 10),
        _buildFormCard(p),
        const SizedBox(height: 10),
        _buildRouteMap(p),
        if (widget.safeRouteWarning) ...[
          const SizedBox(height: 10),
          _buildRn08Banner(p),
        ],
        if (_navActive && widget.activeRoute != null) ...[
          const SizedBox(height: 10),
          _buildActiveNavPanel(p, widget.activeRoute!),
        ],
        const SizedBox(height: 12),
        const Text(
          'Rotas Disponíveis',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        _buildRoutesList(p),
      ],
    );
  }

  Widget _buildHeader(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Escolha de Rota Segura',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        SrBadge(
          label: 'Desvio Inteligente',
          bgColor: p.safeBg,
          textColor: p.safe,
        ),
      ],
    );
  }

  Widget _buildFormCard(SrPalette p) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(p, 'Origem (GPS)'),
          _originRow(p),
          const SizedBox(height: 10),
          _fieldLabel(p, 'Destino'),
          _destField(p),
          if (_suggestions.isNotEmpty) _suggestionsCard(p),
          const SizedBox(height: 10),
          _buildModesRow(p),
          const SizedBox(height: 12),
          SrPrimaryButton(
            palette: p,
            icon: Icons.alt_route,
            label: widget.loading ? 'Calculando...' : 'Calcular Rotas Seguras',
            onPressed: widget.loading ? null : _triggerCalc,
          ),
        ],
      ),
    );
  }

  Widget _originRow(SrPalette p) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: [
          Icon(Icons.trip_origin, size: 18, color: p.safe),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _originCtrl,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          TextButton(
            onPressed: widget.onUseGps,
            child: Text(
              'GPS',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan),
            ),
          ),
        ],
      ),
    );
  }

  Widget _destField(SrPalette p) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: [
          Icon(Icons.location_on, size: 18, color: p.danger),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _destCtrl,
              onChanged: _onDestChanged,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                hintText: 'Ex: Ponte Roldão, Vila Diva...',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onDestChanged(String raw) {
    _debounce?.cancel();
    final q = raw.trim();
    if (q.length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      try {
        final res = await widget.api.request(
          '/places/search?q=${Uri.encodeQueryComponent(q)}',
        );
        if (mounted) setState(() => _suggestions = asMapList(res));
      } catch (_) {
        if (mounted) setState(() => _suggestions = []);
      }
    });
  }

  Widget _suggestionsCard(SrPalette p) {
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
                '${place['name']}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${place['neighborhood'] ?? ''} • ${place['city'] ?? ''}',
                style: TextStyle(fontSize: 10, color: p.muted),
              ),
              onTap: () {
                _destCtrl.text = '${place['name']}, ${place['city']}';
                _destCoords = LatLng(
                  asDouble(place['lat']),
                  asDouble(place['lng']),
                );
                setState(() => _suggestions = []);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildModesRow(SrPalette p) {
    const modes = [
      ('carro', 'Carro', Icons.directions_car),
      ('moto', 'Moto', Icons.two_wheeler),
      ('pe', 'A pé', Icons.directions_walk),
      ('pcd', 'PCD', Icons.accessible),
    ];
    return Row(
      children: modes.map((m) {
        final active = widget.mode == m.$1;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onModeChanged(m.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: active ? p.primary : p.cardAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: active ? p.primary : p.border),
                ),
                child: Column(
                  children: [
                    Icon(
                      m.$3,
                      size: 18,
                      color: active ? p.onPrimary : p.text,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      m.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active ? p.onPrimary : p.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRouteMap(SrPalette p) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 220,
        decoration: BoxDecoration(border: Border.all(color: p.border)),
        child: Stack(
          children: [
            FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(-22.772, -47.31),
                initialZoom: 12,
              ),
              children: [
                buildSafeRouteTileLayer(p),
                CircleLayer(circles: _chronicCircles()),
                PolylineLayer(polylines: _routeLines()),
                MarkerLayer(markers: _incidentMarkers()),
              ],
            ),
            _routeLegend(),
          ],
        ),
      ),
    );
  }

  List<CircleMarker> _chronicCircles() {
    return widget.chronicSpots
        .map((s) => CircleMarker(
              point: LatLng(asDouble(s['latitude']), asDouble(s['longitude'])),
              radius: asDouble(s['raioMetros'], 120),
              useRadiusInMeter: true,
              color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
              borderColor: const Color(0xFFF59E0B),
              borderStrokeWidth: 1.5,
            ))
        .toList();
  }

  List<Polyline> _routeLines() {
    return widget.routes.map((r) {
      final isSel = widget.activeRoute?['id'] == r['id'];
      final isSafe = r['blockingCount'] == 0;
      final coords = (r['coords'] as List? ?? [])
          .map((e) => LatLng(asDouble(e[0]), asDouble(e[1])))
          .toList();
      return Polyline(
        points: coords,
        strokeWidth: isSel ? 6 : 3.5,
        color: isSafe
            ? const Color(0xFF10B981).withValues(alpha: isSel ? 0.95 : 0.45)
            : const Color(0xFFEF4444).withValues(alpha: isSel ? 0.95 : 0.45),
      );
    }).toList();
  }

  List<Marker> _incidentMarkers() {
    return widget.occurrences
        .where((o) => o['status'] == 'ativo' || o['status'] == 'confirmado')
        .map((o) {
          final meta = typeMetaOf(o['tipo'] as String?);
          return Marker(
            point: LatLng(asDouble(o['latitude']), asDouble(o['longitude'])),
            width: 16,
            height: 16,
            child: Container(
              decoration: BoxDecoration(
                color: meta.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          );
        })
        .toList();
  }

  Widget _routeLegend() {
    return Positioned(
      bottom: 8,
      left: 8,
      right: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xD90F172A),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RouteLegendItem(color: Color(0xFF34D399), label: 'Rota Segura'),
            _RouteLegendItem(
              color: Color(0xFFF87171),
              label: 'Trecho c/ Alagamento',
            ),
            _RouteLegendItem(color: Color(0xFFFBBF24), label: 'Ponto Crônico'),
          ],
        ),
      ),
    );
  }

  Widget _buildRn08Banner(SrPalette p) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.warnBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.warn.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning, color: p.warn, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.warningMessage ??
                  'Não há rota alternativa totalmente livre de pontos críticos.',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveNavPanel(SrPalette p, Map<String, dynamic> route) {
    final steps = asMapList(route['steps']);
    final idx = steps.isEmpty ? 0 : _navStep.clamp(0, steps.length - 1);
    final instruction = steps.isEmpty
        ? 'Siga em direção a ${_destCtrl.text}'
        : steps[idx]['instruction'] as String? ?? 'Siga pela rota segura';
    final dist = steps.isEmpty ? 0 : steps[idx]['distanceMeters'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A5C6B), Color(0xFF083D47)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _navHeaderRow(),
          const SizedBox(height: 10),
          _navInstructionRow(instruction, idx, steps.length, dist, route),
          if (widget.hasHighRainRisk || (route['hazards'] as List? ?? []).isNotEmpty)
            _navHazardAlert(route),
          const SizedBox(height: 10),
          _navButtonsRow(),
        ],
      ),
    );
  }

  Widget _navHeaderRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SrBadge(
          label: 'NAVEGAÇÃO EM ANDAMENTO',
          bgColor: Color(0x3334D399),
          textColor: Color(0xFF6EE7B7),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            setState(() => _navActive = false);
            widget.onShowToast('Navegação encerrada.');
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Encerrar',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _navInstructionRow(
    String instruction,
    int idx,
    int total,
    dynamic dist,
    Map<String, dynamic> route,
  ) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.turn_right, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                instruction,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Trecho ${idx + 1} de ${total == 0 ? 1 : total} • $dist m • ${route['durationMin'] ?? '--'} min',
                style: const TextStyle(color: Color(0xFFA5F3FC), fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _navHazardAlert(Map<String, dynamic> route) {
    final hazards = asMapList(route['hazards']);
    final text = hazards.isNotEmpty
        ? 'Atenção: ${hazards.first['titulo']} a ${hazards.first['distanceMeters']}m da rota.'
        : 'Alerta de chuva na região: mantenha velocidade reduzida.';
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xE6EF4444),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.crisis_alert, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navButtonsRow() {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Colors.white24,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => setState(() => _navStep += 1),
            child: const Text(
              'Simular Avanço',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFF22D3EE),
              foregroundColor: const Color(0xFF020617),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _triggerCalc,
            child: const Text(
              'Recalcular Desvio',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoutesList(SrPalette p) {
    if (widget.routes.isEmpty) {
      return SrCard(
        palette: p,
        child: Text(
          'Toque em "Calcular Rotas Seguras" para gerar opções.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: p.muted),
        ),
      );
    }
    return Column(
      children: List.generate(widget.routes.length, (i) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildRouteCard(p, widget.routes[i], i),
        );
      }),
    );
  }

  Widget _buildRouteCard(SrPalette p, Map<String, dynamic> r, int idx) {
    final safe = r['blockingCount'] == 0;
    final selected = widget.activeRoute?['id'] == r['id'];
    final hazards = asMapList(r['hazards']);
    final hazardText = hazards.isEmpty
        ? 'Nenhum ponto de alagamento ou interdição detectado'
        : hazards.map((h) => '${h['titulo']} (${h['distanceMeters']}m)').join(', ');
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => widget.onSelectRoute(idx),
      child: SrCard(
        palette: p,
        borderColor: selected ? p.cyan : p.border,
        borderWidth: selected ? 2 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _routeBadgesRow(p, r, safe),
            const SizedBox(height: 8),
            _routeMetricRow(p, r),
            const SizedBox(height: 4),
            Text(
              r['viaLabel'] as String? ?? '',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            Text(hazardText, style: TextStyle(fontSize: 11, color: p.muted)),
            const SizedBox(height: 10),
            SrPrimaryButton(
              palette: p,
              icon: Icons.navigation,
              label: 'Iniciar Navegação',
              onPressed: () {
                widget.onSelectRoute(idx);
                setState(() {
                  _navActive = true;
                  _navStep = 0;
                });
                widget.onShowToast('Navegação iniciada para ${_destCtrl.text}');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _routeBadgesRow(SrPalette p, Map<String, dynamic> r, bool safe) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SrBadge(
          label: r['statusBadge'] as String? ?? 'Rota',
          bgColor: safe ? p.safeBg : p.dangerBg,
          textColor: safe ? p.safe : p.danger,
        ),
        if (r['recommended'] == true)
          SrBadge(
            label: 'Mais Segura',
            bgColor: p.cyan.withValues(alpha: 0.16),
            textColor: p.cyan,
          ),
      ],
    );
  }

  Widget _routeMetricRow(SrPalette p, Map<String, dynamic> r) {
    final modeLabel =
        widget.mode == 'pcd' ? 'Modo PCD Acessível' : widget.mode.toUpperCase();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '${r['durationMin'] ?? '--'} min • ${r['distanceKm'] ?? '--'} km',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        Text(
          modeLabel,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.cyan),
        ),
      ],
    );
  }

  Widget _fieldLabel(SrPalette p, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.muted),
      ),
    );
  }

  void _triggerCalc() {
    widget.onCalculate(_originCtrl.text.trim(), _destCtrl.text.trim(), _destCoords);
  }
}

class _RouteLegendItem extends StatelessWidget {
  const _RouteLegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 3, color: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
      ],
    );
  }
}
