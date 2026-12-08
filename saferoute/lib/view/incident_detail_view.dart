import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../model/ocorrencia.dart';
import '../theme/sr_theme.dart';
import 'widgets.dart';

/// Tela 5: Confirmar ocorrência, liberar via e calcular desvio seguro.
class IncidentDetailView extends StatefulWidget {
  const IncidentDetailView({
    super.key,
    required this.controller,
    required this.palette,
    required this.incident,
    required this.onRoute,
  });

  final AppController controller;
  final SrPalette palette;
  final Ocorrencia incident;
  final VoidCallback onRoute;

  @override
  State<IncidentDetailView> createState() => _IncidentDetailViewState();
}

class _IncidentDetailViewState extends State<IncidentDetailView> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final item = widget.controller.incidents.firstWhere(
      (v) => v.id == widget.incident.id,
      orElse: () => widget.incident,
    );
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                _topBar(p),
                const SizedBox(height: 12),
                _detailCard(p, item),
                const SizedBox(height: 12),
                _voteCard(p, item),
                const SizedBox(height: 12),
                _detourButton(p),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back, size: 18, color: p.cyan),
          label: Text(
            'Voltar',
            style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan),
          ),
        ),
        const Text(
          'Confirmar Ocorrência',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 48),
      ],
    );
  }

  Widget _detailCard(SrPalette p, Ocorrencia item) {
    final color = typeColor(item.tipo);
    final score = (55 + item.confirmadas * 4 - item.contestadas * 15).clamp(
      10,
      100,
    );
    final remMin = item.validade
        .difference(DateTime.now().toUtc())
        .inMinutes
        .clamp(0, 9999);
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SrBadge(
                label:
                    '${typeLabel(item.tipo)} • ${gravityLabel(item.gravidade)}',
                bgColor: color.withValues(alpha: 0.14),
                textColor: color,
                icon: typeIcon(item.tipo),
              ),
              Text(
                formatTimeAgo(item.dataOcorrencia),
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.local?.endereco ?? 'Local não informado',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          if (item.fotoUrl != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                item.fotoUrl!,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            item.descricao.isEmpty
                ? 'Nenhum detalhe informado.'
                : item.descricao,
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          SrCardAlt(
            palette: p,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Confiabilidade: $score%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Expira em: $remMin min',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Status: ${item.status.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _voteCard(SrPalette p, Ocorrencia item) {
    final currentVote = item.votoDoUsuario(widget.controller.userId);
    final isOwner = item.usuarioId == widget.controller.userId;
    final canVote =
        widget.controller.authenticated && !isOwner && currentVote == null;
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Essa ocorrência ainda continua ativa no local?',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Sua resposta atualiza a confiabilidade e orienta desvios em tempo real.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _voteBtn(
                  const Color(0xFF0A5C6B),
                  Colors.white,
                  Icons.thumb_up,
                  Colors.white,
                  'Sim, confirmar',
                  '(${item.confirmadas} votos)',
                  () => _vote(true),
                  enabled: canVote,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _voteBtn(
                  p.cardAlt,
                  p.text,
                  Icons.check_circle,
                  p.safe,
                  'Não existe mais',
                  'Contestar (${item.contestadas})',
                  () => _vote(false),
                  border: p.border,
                  enabled: canVote,
                ),
              ),
            ],
          ),
          if (!widget.controller.authenticated ||
              isOwner ||
              currentVote != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                !widget.controller.authenticated
                    ? 'Entre em sua conta para avaliar (RN01).'
                    : isOwner
                    ? 'Você não pode avaliar sua própria ocorrência.'
                    : currentVote!
                    ? 'Você já confirmou esta ocorrência.'
                    : 'Você já sinalizou que esta ocorrência não existe mais.',
                style: TextStyle(fontSize: 11, color: p.danger),
              ),
            ),
        ],
      ),
    );
  }

  Widget _voteBtn(
    Color bg,
    Color fg,
    IconData icon,
    Color ic,
    String title,
    String sub,
    VoidCallback onTap, {
    Color? border,
    bool enabled = true,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _saving || !enabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: ic),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            Text(
              sub,
              style: TextStyle(fontSize: 10, color: fg.withValues(alpha: 0.8)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detourButton(SrPalette p) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: p.cyan, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () {
        Navigator.pop(context);
        widget.onRoute();
      },
      icon: Icon(Icons.alt_route, color: p.cyan),
      label: Text(
        'Calcular Desvio Seguro',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan),
      ),
    );
  }

  Future<void> _vote(bool exists) async {
    setState(() => _saving = true);
    try {
      await widget.controller.confirm(widget.incident, exists);
      if (mounted) message(context, 'Sua avaliação foi registrada.');
    } catch (e) {
      if (mounted) {
        message(context, e is StateError ? e.message.toString() : e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
