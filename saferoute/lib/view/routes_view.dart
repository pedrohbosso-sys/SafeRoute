import 'dart:async';

import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import 'widgets.dart';

/// Tela 3: Escolha de rota segura, modos de transporte e navegação ativa.
class RoutesView extends StatefulWidget {
  const RoutesView({
    super.key,
    required this.controller,
    required this.palette,
  });

  final AppController controller;
  final SrPalette palette;

  @override
  State<RoutesView> createState() => _RoutesViewState();
}

class _RoutesViewState extends State<RoutesView> {
  final _destCtrl = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _suggestions = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _destCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = widget.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildHeader(p),
        const SizedBox(height: 10),
        _buildFormCard(p, c),
        const SizedBox(height: 10),
        _buildMap(p, c),
        if (c.routes.isNotEmpty && c.routes.every((r) => !r.safe)) ...[
          const SizedBox(height: 10),
          _buildRn08Warning(p),
        ],
        if (c.navigating) ...[
          const SizedBox(height: 10),
          _buildActiveNavPanel(c),
        ],
        const SizedBox(height: 12),
        const Text('Rotas Disponíveis', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        _buildRoutesList(p, c),
      ],
    );
  }

  Widget _buildHeader(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Escolha de Rota Segura', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        SrBadge(label: 'Desvio Inteligente', bgColor: p.safeBg, textColor: p.safe),
      ],
    );
  }

  Widget _buildFormCard(SrPalette p, AppController c) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(p, 'Origem (GPS)'),
          _originTile(p, c),
          const SizedBox(height: 10),
          _label(p, 'Destino'),
          _destField(p, c),
          if (_suggestions.isNotEmpty) _suggestionsList(p),
          const SizedBox(height: 10),
          _modesRow(p, c),
          const SizedBox(height: 12),
          SrPrimaryButton(
            palette: p,
            icon: Icons.alt_route,
            label: c.busy ? 'Calculando...' : 'Calcular Rotas Seguras',
            onPressed: c.busy ? null : _search,
          ),
        ],
      ),
    );
  }

  Widget _originTile(SrPalette p, AppController c) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.trip_origin, size: 18, color: p.safe),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              c.locationAvailable ? 'Sua localização GPS atual' : 'Centro, Americana - SP',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(onPressed: c.locate, child: Text('GPS', style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan))),
        ],
      ),
    );
  }

  Widget _destField(SrPalette p, AppController c) {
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
              onSubmitted: (_) => _search(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: c.destinationName.isEmpty ? 'Ex: Vila Diva, Av. Bandeirantes...' : c.destinationName,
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
    if (raw.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      final res = await widget.controller.searchPlaces(raw);
      if (mounted) setState(() => _suggestions = res);
    });
  }

  Widget _suggestionsList(SrPalette p) {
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
              onTap: () {
                _destCtrl.text = '${place['name']}, ${place['city']}';
                setState(() => _suggestions = []);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _modesRow(SrPalette p, AppController c) {
    const modes = [
      ('carro', 'Carro', Icons.directions_car),
      ('moto', 'Moto', Icons.two_wheeler),
      ('pe', 'A pé', Icons.directions_walk),
      ('pcd', 'PCD', Icons.accessible),
    ];
    return Row(
      children: modes.map((m) {
        final active = c.transportMode == m.$1;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => c.setTransportMode(m.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: active ? p.primary : p.cardAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: active ? p.primary : p.border),
                ),
                child: Column(
                  children: [
                    Icon(m.$3, size: 18, color: active ? p.onPrimary : p.text),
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

  Widget _buildMap(SrPalette p, AppController c) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 220,
        decoration: BoxDecoration(border: Border.all(color: p.border)),
        child: Stack(
          children: [
            RouteMap(controller: c, palette: p, showRouteLinesOnly: true),
            _routeLegend(),
          ],
        ),
      ),
    );
  }

  Widget _routeLegend() {
    return Positioned(
      bottom: 8,
      left: 8,
      right: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xD90F172A), borderRadius: BorderRadius.circular(12)),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RouteDot(color: Color(0xFF34D399), label: 'Rota Segura'),
            _RouteDot(color: Color(0xFFF87171), label: 'Trecho c/ Alagamento'),
            _RouteDot(color: Color(0xFFFBBF24), label: 'Ponto Crônico'),
          ],
        ),
      ),
    );
  }

  Widget _buildRn08Warning(SrPalette p) {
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
          const Expanded(
            child: Text(
              'Nenhuma rota alternativa totalmente livre identificada (RN08). Redobre a atenção.',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveNavPanel(AppController c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [Color(0xFF0A5C6B), Color(0xFF083D47)]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SrBadge(label: 'NAVEGAÇÃO EM ANDAMENTO', bgColor: Color(0x3334D399), textColor: Color(0xFF6EE7B7)),
              TextButton(
                style: TextButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
                onPressed: c.stopNavigation,
                child: const Text('Encerrar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Siga em direção a ${c.destinationName}',
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildRoutesList(SrPalette p, AppController c) {
    if (c.error != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(c.error!, style: TextStyle(color: p.danger, fontSize: 12)),
      );
    }
    if (c.routes.isEmpty && !c.busy) {
      return SrCard(
        palette: p,
        child: Text(
          'Pesquise um destino e toque em "Calcular Rotas Seguras".',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: p.muted),
        ),
      );
    }
    return Column(
      children: c.routes.asMap().entries.map((entry) => _routeCard(p, c, entry.key, entry.value)).toList(),
    );
  }

  Widget _routeCard(SrPalette p, AppController c, int idx, RouteChoice r) {
    final chosen = c.selectedRoute == idx;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => c.chooseRoute(idx),
        child: SrCard(
          palette: p,
          borderColor: chosen ? p.cyan : p.border,
          borderWidth: chosen ? 2 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SrBadge(
                label: r.safe ? '100% Livre de Alagamentos' : 'Atenção: Ocorrência no Trecho',
                bgColor: r.safe ? p.safeBg : p.dangerBg,
                textColor: r.safe ? p.safe : p.danger,
              ),
              const SizedBox(height: 8),
              Text('${r.minutes} min • ${r.km.toStringAsFixed(1)} km', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(r.viaLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SrPrimaryButton(
                palette: p,
                icon: r.safe ? Icons.navigation : Icons.block,
                label: c.navigating ? 'Navegação Ativa' : 'Iniciar Navegação',
                onPressed: r.safe ? () => _toggleNav(c) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleNav(AppController c) async {
    try {
      if (c.navigating) {
        await c.stopNavigation();
      } else {
        await c.startNavigation();
      }
    } catch (e) {
      if (mounted) message(context, e.toString());
    }
  }

  Future<void> _search() async {
    final text = _destCtrl.text.trim().isEmpty ? 'Vila Diva, Sumaré' : _destCtrl.text.trim();
    try {
      await widget.controller.searchDestination(text);
    } catch (e) {
      if (mounted) message(context, e.toString());
    }
  }

  Widget _label(SrPalette p, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.muted)),
    );
  }
}

class _RouteDot extends StatelessWidget {
  const _RouteDot({required this.color, required this.label});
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
