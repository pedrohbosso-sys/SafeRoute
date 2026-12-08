import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/sr_components.dart';

/// Tela de Comunidade, Pontos Crônicos e Histórico por local (RF19).
class CommunityPage extends StatefulWidget {
  const CommunityPage({
    super.key,
    required this.palette,
    required this.selectedCity,
    required this.occurrences,
    required this.chronicSpots,
    required this.history,
    required this.onOpenConfirm,
    required this.onOpenAdmin,
  });

  final SrPalette palette;
  final String selectedCity;
  final List<Map<String, dynamic>> occurrences;
  final List<Map<String, dynamic>> chronicSpots;
  final List<Map<String, dynamic>> history;
  final ValueChanged<int> onOpenConfirm;
  final VoidCallback onOpenAdmin;

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildHeader(p),
        const SizedBox(height: 10),
        _buildSubTabs(p),
        const SizedBox(height: 10),
        _buildActivePanel(p),
      ],
    );
  }

  Widget _buildHeader(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Comunidade & Histórico',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        InkWell(
          onTap: widget.onOpenAdmin,
          child: Text(
            'Gerenciar no Web',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: p.cyan,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubTabs(SrPalette p) {
    const labels = ['Tempo Real', 'Pts Crônicos', 'Histórico'];
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(4),
      radius: 12,
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = _subTab == i;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _subTab = i),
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

  Widget _buildActivePanel(SrPalette p) {
    return switch (_subTab) {
      0 => _buildFeedPanel(p),
      1 => _buildChronicPanel(p),
      _ => _buildHistoryPanel(p),
    };
  }

  Widget _buildFeedPanel(SrPalette p) {
    final occs = filterByCity(widget.occurrences, widget.selectedCity);
    if (occs.isEmpty) {
      return _emptyBox(p, 'Nenhuma ocorrência nesta cidade.');
    }
    return Column(
      children: occs
          .map((o) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SrOccurrenceCard(
                  palette: p,
                  item: o,
                  onTap: () => widget.onOpenConfirm(asDouble(o['id']).toInt()),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildChronicPanel(SrPalette p) {
    final spots = filterByCity(widget.chronicSpots, widget.selectedCity);
    if (spots.isEmpty) {
      return _emptyBox(p, 'Nenhum local crônico cadastrado para este filtro.');
    }
    return Column(
      children: spots
          .map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SrChronicSpotCard(palette: p, spot: s),
              ))
          .toList(),
    );
  }

  Widget _buildHistoryPanel(SrPalette p) {
    final hist = filterByCity(widget.history, widget.selectedCity);
    if (hist.isEmpty) {
      return _emptyBox(p, 'Sem registros históricos para este filtro.');
    }
    return Column(
      children: hist
          .map((h) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _historyCard(p, h),
              ))
          .toList(),
    );
  }

  Widget _historyCard(SrPalette p, Map<String, dynamic> h) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  h['localNome'] as String? ?? 'Local',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                h['cidade'] as String? ?? '',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: p.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            h['descricao'] as String? ?? '',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 8),
          _historyMetrics(p, h),
        ],
      ),
    );
  }

  Widget _historyMetrics(SrPalette p, Map<String, dynamic> h) {
    return Row(
      children: [
        Expanded(child: _histCell(p, '${h['quantidadeTotal'] ?? 0}', 'Total', p.text)),
        const SizedBox(width: 6),
        Expanded(
          child: _histCell(
            p,
            '${h['quantidadeConfirmadas'] ?? 0}',
            'Confirmadas',
            p.safe,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _histCell(
            p,
            '${h['quantidadeContestadas'] ?? 0}',
            'Contestadas',
            p.danger,
          ),
        ),
      ],
    );
  }

  Widget _histCell(SrPalette p, String value, String label, Color color) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(vertical: 6),
      radius: 8,
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(label, style: TextStyle(fontSize: 10, color: p.muted)),
        ],
      ),
    );
  }

  Widget _emptyBox(SrPalette p, String text) {
    return SrCard(
      palette: p,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: p.muted),
      ),
    );
  }
}
