import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/sr_components.dart';

/// Tela 5: Confirmar ocorrência, liberar via, denunciar (RF20) e calcular desvio.
class ConfirmPage extends StatefulWidget {
  const ConfirmPage({
    super.key,
    required this.palette,
    required this.occurrence,
    this.currentUserId,
    required this.onBack,
    required this.onAction,
    required this.onCalcDetour,
    required this.onSpeak,
  });

  final SrPalette palette;
  final Map<String, dynamic> occurrence;
  final String? currentUserId;
  final VoidCallback onBack;
  final Future<void> Function(String action, {String descricao}) onAction;
  final VoidCallback onCalcDetour;
  final VoidCallback onSpeak;

  @override
  State<ConfirmPage> createState() => _ConfirmPageState();
}

class _ConfirmPageState extends State<ConfirmPage> {
  final _noteCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final occ = widget.occurrence;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildTopBar(p),
        const SizedBox(height: 12),
        _buildDetailCard(p, occ),
        const SizedBox(height: 12),
        _buildValidationCard(p, occ),
        const SizedBox(height: 12),
        _buildValidationsFeed(p, occ),
        const SizedBox(height: 12),
        _buildDetourButton(p),
      ],
    );
  }

  Widget _buildTopBar(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextButton.icon(
          onPressed: widget.onBack,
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
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: widget.onSpeak,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.card,
              shape: BoxShape.circle,
              border: Border.all(color: p.border),
            ),
            child: Icon(Icons.volume_up, size: 18, color: p.cyan),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailCard(SrPalette p, Map<String, dynamic> occ) {
    final meta = typeMetaOf(occ['tipo'] as String?);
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
                    '${meta.label} • ${gravityLabel(occ['gravidade'] as String?)}',
                bgColor: meta.color.withValues(alpha: 0.14),
                textColor: meta.color,
                icon: meta.icon,
              ),
              Text(
                formatTimeAgo(occ['dataOcorrencia'] as String?),
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            occ['endereco'] as String? ?? '',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          Text(
            '${occ['cidade'] ?? ''} • Reportado por ${occ['reporterName'] ?? 'Motorista'}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.cyan,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            occ['descricao'] as String? ?? '',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          _buildMetricsBar(p, occ),
        ],
      ),
    );
  }

  Widget _buildMetricsBar(SrPalette p, Map<String, dynamic> occ) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Confiabilidade: ${occ['confiabilidade'] ?? 80}%',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          Text(
            'Expira em: ${occ['validadeRestanteMin'] ?? 0} min',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          Text(
            'Status: ${(occ['status'] as String? ?? 'ATIVO').toUpperCase()}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildValidationCard(SrPalette p, Map<String, dynamic> occ) {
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
          _buildVoteButtons(p, occ),
          if (occ['minhaAvaliacao'] != null ||
              (widget.currentUserId != null &&
                  occ['usuarioId']?.toString() == widget.currentUserId))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                occ['minhaAvaliacao'] == 'confirmar'
                    ? 'Você já confirmou esta ocorrência.'
                    : occ['minhaAvaliacao'] == 'liberar'
                        ? 'Você já sinalizou que esta ocorrência não existe mais.'
                        : 'Você não pode avaliar sua própria ocorrência.',
                style: TextStyle(fontSize: 11, color: p.danger),
              ),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _sending ? null : () => _run('denunciar'),
            icon: Icon(Icons.flag, size: 16, color: p.danger),
            label: Text(
              'Denunciar informação incorreta (RF20)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoteButtons(SrPalette p, Map<String, dynamic> occ) {
    final canVote = occ['minhaAvaliacao'] == null &&
        !(widget.currentUserId != null &&
            occ['usuarioId']?.toString() == widget.currentUserId);
    return Row(
      children: [
        Expanded(
          child: _voteBox(
            bg: const Color(0xFF0A5C6B),
            fg: Colors.white,
            icon: Icons.thumb_up,
            iconColor: Colors.white,
            title: 'Sim, confirmar',
            sub: '(${occ['confirmacoes'] ?? 0} votos)',
            onTap: () => _run('confirmar'),
            enabled: canVote,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _voteBox(
            bg: p.cardAlt,
            fg: p.text,
            border: p.border,
            icon: Icons.check_circle,
            iconColor: p.safe,
            title: 'Não existe mais',
            sub: 'Via liberada (${occ['liberacoes'] ?? 0})',
            onTap: () => _run('liberar'),
            enabled: canVote,
          ),
        ),
      ],
    );
  }

  Widget _voteBox({
    required Color bg,
    required Color fg,
    Color? border,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String sub,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _sending || !enabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: fg),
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

  Widget _buildValidationsFeed(SrPalette p, Map<String, dynamic> occ) {
    final list = asMapList(occ['validacoes']);
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'VALIDAÇÕES RECENTES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: p.muted,
                ),
              ),
              Text(
                'Rede Ativa',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: p.safe,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Text(
              'Nenhuma validação adicional ainda.',
              style: TextStyle(fontSize: 12, color: p.muted),
            )
          else
            ...list.map((v) => _validationTile(p, v)),
          const SizedBox(height: 8),
          _buildUpdateComposer(p),
        ],
      ),
    );
  }

  Widget _validationTile(SrPalette p, Map<String, dynamic> v) {
    final tipo = v['tipo'] as String?;
    final color = switch (tipo) {
      'oficial' => p.cyan,
      'liberacao' => p.safe,
      'denuncia' => p.danger,
      _ => p.warn,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SrCardAlt(
        palette: p,
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_user, size: 17, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${v['autor'] ?? ''} • ${formatTimeAgo(v['tempo'] as String?)}',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    v['texto'] as String? ?? '',
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateComposer(SrPalette p) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _noteCtrl,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              hintText: 'Adicionar atualização rápida...',
            ),
          ),
        ),
        const SizedBox(width: 8),
        SrPrimaryButton(
          palette: p,
          label: 'Enviar',
          onPressed: _sending
              ? null
              : () {
                  final text = _noteCtrl.text.trim();
                  if (text.isEmpty) return;
                  _noteCtrl.clear();
                  _run('atualizar', descricao: text);
                },
        ),
      ],
    );
  }

  Widget _buildDetourButton(SrPalette p) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: p.cyan, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: widget.onCalcDetour,
      icon: Icon(Icons.alt_route, color: p.cyan),
      label: Text(
        'Calcular Desvio Seguro',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan),
      ),
    );
  }

  Future<void> _run(String action, {String descricao = ''}) async {
    setState(() => _sending = true);
    try {
      await widget.onAction(action, descricao: descricao);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
