import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../controller/app_controller.dart';
import '../model/ocorrencia.dart';
import '../theme/sr_theme.dart';
import 'incident_detail_view.dart';
import 'widgets.dart';

/// Tela 2: Mapa principal, busca com sugestões, clima, camadas e ocorrências.
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.controller,
    required this.palette,
    required this.onReport,
    required this.onRoutes,
    required this.onCommunity,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onReport;
  final VoidCallback onRoutes;
  final VoidCallback onCommunity;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  final _queryCtrl = TextEditingController();
  final _mapCtrl = MapController();
  Timer? _debounce;
  List<Map<String, dynamic>> _suggestions = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = widget.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildSearchBar(p),
        if (_suggestions.isNotEmpty) _buildSuggestions(p),
        const SizedBox(height: 10),
        _buildCityChips(p, c),
        if (c.weather?.rainAlert == true) ...[
          const SizedBox(height: 10),
          _buildRainAlertBanner(p, c.weather!),
        ],
        const SizedBox(height: 10),
        MapLayerControls(controller: c, palette: p),
        const SizedBox(height: 10),
        _buildMapBox(p, c),
        const SizedBox(height: 10),
        _buildStatsRow(p, c),
        const SizedBox(height: 12),
        _buildOccurrencesList(p, c),
      ],
    );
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
              controller: _queryCtrl,
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _searchSubmit(),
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
            onPressed: _speakSummary,
            icon: Icon(Icons.volume_up, size: 19, color: p.muted),
            tooltip: 'Leitura por voz do mapa',
          ),
        ],
      ),
    );
  }

  void _onQueryChanged(String raw) {
    _debounce?.cancel();
    if (raw.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      final list = await widget.controller.searchPlaces(raw);
      if (mounted) setState(() => _suggestions = list);
    });
  }

  Widget _buildSuggestions(SrPalette p) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SrCard(
        palette: p,
        padding: EdgeInsets.zero,
        child: Column(
          children: _suggestions.map((place) {
            return ListTile(
              dense: true,
              title: Text('${place['name']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              subtitle: Text('${place['neighborhood']} • ${place['city']}', style: TextStyle(fontSize: 10, color: p.muted)),
              trailing: Icon(Icons.north_east, size: 16, color: p.cyan),
              onTap: () {
                _queryCtrl.text = '${place['name']} (${place['city']})';
                setState(() => _suggestions = []);
                _searchSubmit();
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCityChips(SrPalette p, AppController c) {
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
        children: items.map((e) {
          final active = c.selectedCity == e.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () {
                c.setSelectedCity(e.$1);
                final (pt, zoom) = c.currentCityCamera();
                _mapCtrl.move(pt, zoom);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: active ? p.primary : p.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: active ? p.primary : p.border),
                ),
                child: Text(
                  e.$2,
                  style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: active ? p.onPrimary : p.text),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRainAlertBanner(SrPalette p, WeatherSnapshot w) {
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
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.flood, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    SrBadge(label: 'ALERTA DE CHUVA', bgColor: p.danger, textColor: Colors.white),
                    Text('${w.precipitationMm.toStringAsFixed(1)} mm', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.danger)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Risco de Chuva na Região', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
                Text('${w.description} • ${w.precipitationProbability}% na próxima hora.', style: TextStyle(fontSize: 11, color: p.muted)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _speakSummary,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(12)),
              child: const Text('Ouvir', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapBox(SrPalette p, AppController c) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 330,
        decoration: BoxDecoration(border: Border.all(color: p.border)),
        child: Stack(
          children: [
            RouteMap(
              controller: c,
              palette: p,
              mapController: _mapCtrl,
              onIncident: _openIncident,
            ),
            _mapLegend(),
            _gpsBtn(p, c),
            _reportFab(p),
          ],
        ),
      ),
    );
  }

  Widget _mapLegend() {
    return Positioned(
      top: 10,
      left: 10,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xD90F172A), borderRadius: BorderRadius.circular(12)),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MapLegendDot(color: Color(0xFFEF4444), label: 'Alagamento/Bloqueio'),
            SizedBox(width: 8),
            _MapLegendDot(color: Color(0xFFFBBF24), label: 'Crônico'),
            SizedBox(width: 8),
            _MapLegendDot(color: Color(0xFF34D399), label: 'Rota Segura'),
          ],
        ),
      ),
    );
  }

  Widget _gpsBtn(SrPalette p, AppController c) {
    return Positioned(
      bottom: 56,
      right: 12,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () async {
          await c.locate();
          _mapCtrl.move(c.position, 14);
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

  Widget _reportFab(SrPalette p) {
    return Positioned(
      bottom: 12,
      left: 12,
      child: SrPrimaryButton(
        palette: p,
        radius: 999,
        icon: Icons.add_location_alt,
        label: '+ Reportar Ocorrência',
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onPressed: widget.onReport,
      ),
    );
  }

  Widget _buildStatsRow(SrPalette p, AppController c) {
    final prob = c.weather?.precipitationProbability;
    return Row(
      children: [
        Expanded(child: _statBox(p, '${c.incidents.length}', 'Alertas Ativos', p.danger)),
        const SizedBox(width: 8),
        Expanded(child: _statBox(p, '${c.floodHotspots.length}', 'Locais Crônicos', p.warn)),
        const SizedBox(width: 8),
        Expanded(child: _statBox(p, prob == null ? '--%' : '$prob%', 'Prob. Chuva', p.cyan)),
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
          Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: p.muted, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildOccurrencesList(SrPalette p, AppController c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Ocorrências Ativas na Região', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            InkWell(
              onTap: widget.onCommunity,
              child: Text('Ver todas & Crônicos →', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.cyan)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (c.incidents.isEmpty)
          SrCard(
            palette: p,
            child: Text('Nenhuma ocorrência ativa registrada.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.muted)),
          )
        else
          ...c.incidents.take(4).map((o) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SrOccurrenceTile(palette: p, item: o, onTap: () => _openIncident(o)),
              )),
      ],
    );
  }

  void _openIncident(Ocorrencia item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IncidentDetailView(
          controller: widget.controller,
          palette: widget.palette,
          incident: item,
          onRoute: widget.onRoutes,
        ),
      ),
    );
  }

  Future<void> _searchSubmit() async {
    if (_queryCtrl.text.trim().isEmpty) return;
    try {
      await widget.controller.searchDestination(_queryCtrl.text.trim());
      if (mounted) widget.onRoutes();
    } catch (e) {
      if (mounted) message(context, e.toString());
    }
  }

  void _speakSummary() {
    final c = widget.controller;
    final rain = c.weather?.rainAlert == true ? 'Alerta de chuva ativo.' : 'Sem chuva forte.';
    message(context, '${c.incidents.length} ocorrências ativas • ${c.floodHotspots.length} pts crônicos • $rain');
  }
}

class _MapLegendDot extends StatelessWidget {
  const _MapLegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
      ],
    );
  }
}
