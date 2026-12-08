import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../model/ocorrencia.dart';
import '../theme/sr_theme.dart';
import 'incident_detail_view.dart';
import 'widgets.dart';

/// Tela de Comunidade, Pontos Crônicos e Histórico de Ocorrências (RF19).
class CommunityView extends StatefulWidget {
  const CommunityView({
    super.key,
    required this.controller,
    required this.palette,
    required this.onRoute,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onRoute;

  @override
  State<CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<CommunityView> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final c = widget.controller;
    return RefreshIndicator(
      onRefresh: c.loadIncidents,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _header(p, c),
          const SizedBox(height: 10),
          _subTabs(p),
          const SizedBox(height: 10),
          _activePanel(p, c),
        ],
      ),
    );
  }

  Widget _header(SrPalette p, AppController c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Comunidade & Histórico', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        IconButton(onPressed: c.loadIncidents, icon: Icon(Icons.refresh, color: p.cyan), tooltip: 'Atualizar'),
      ],
    );
  }

  Widget _subTabs(SrPalette p) {
    const labels = ['Tempo Real', 'Pts Crônicos', 'Histórico'];
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(4),
      radius: 12,
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = _tab == i;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _tab = i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active ? p.onPrimary : p.muted,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _activePanel(SrPalette p, AppController c) => switch (_tab) {
        0 => _feedPanel(p, c),
        1 => _chronicPanel(p, c),
        _ => _historyPanel(p, c),
      };

  Widget _feedPanel(SrPalette p, AppController c) {
    if (c.incidents.isEmpty) {
      return _empty(p, 'Nenhuma ocorrência ativa encontrada.');
    }
    return Column(
      children: c.incidents
          .map((o) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SrOccurrenceTile(palette: p, item: o, onTap: () => _openDetail(o)),
              ))
          .toList(),
    );
  }

  Widget _chronicPanel(SrPalette p, AppController c) {
    if (c.floodHotspots.isEmpty) {
      return _empty(p, 'Nenhum ponto recorrente identificado ainda.');
    }
    return Column(
      children: c.floodHotspots.map((h) => _hotspotCard(p, h)).toList(),
    );
  }

  Widget _hotspotCard(SrPalette p, FloodHotspot h) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SrCard(
        palette: p,
        leftAccentColor: p.warn,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SrBadge(label: 'RISCO RECORRENTE • ${h.reportCount} relatos', bgColor: p.warnBg, textColor: p.warn),
            const SizedBox(height: 6),
            Text(
              'Coordenadas ${h.location.latitude.toStringAsFixed(4)}, ${h.location.longitude.toStringAsFixed(4)}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            Text('Último relato ${formatTimeAgo(h.latestReport)}', style: TextStyle(fontSize: 11, color: p.muted)),
          ],
        ),
      ),
    );
  }

  Widget _historyPanel(SrPalette p, AppController c) {
    if (c.allHistory.isEmpty) {
      return _empty(p, 'Sem registros históricos disponíveis.');
    }
    return Column(
      children: c.allHistory.take(20).map((item) => _historyCard(p, item)).toList(),
    );
  }

  Widget _historyCard(SrPalette p, Ocorrencia item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SrCard(
        palette: p,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.local?.endereco ?? typeLabel(item.tipo), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(item.descricao.isEmpty ? typeLabel(item.tipo) : item.descricao, style: TextStyle(fontSize: 12, color: p.muted)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _histCell(p, typeLabel(item.tipo), 'Tipo', p.text)),
                const SizedBox(width: 6),
                Expanded(child: _histCell(p, '${item.confirmadas}', 'Confirmadas', p.safe)),
                const SizedBox(width: 6),
                Expanded(child: _histCell(p, '${item.contestadas}', 'Contestadas', p.danger)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _histCell(SrPalette p, String val, String label, Color color) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(vertical: 6),
      radius: 8,
      child: Column(
        children: [
          Text(val, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 10, color: p.muted)),
        ],
      ),
    );
  }

  Widget _empty(SrPalette p, String text) {
    return SrCard(palette: p, child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.muted)));
  }

  void _openDetail(Ocorrencia item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IncidentDetailView(
          controller: widget.controller,
          palette: widget.palette,
          incident: item,
          onRoute: widget.onRoute,
        ),
      ),
    );
  }
}
