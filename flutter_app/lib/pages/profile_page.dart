import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/sr_components.dart';

/// Tela de Perfil do motorista e configurações completas de Acessibilidade PCD.
class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.palette,
    required this.user,
    required this.a11y,
    required this.onA11yChanged,
    required this.onSpeakSummary,
    required this.onOpenAdmin,
    required this.onGoAuth,
    required this.onLogout,
  });

  final SrPalette palette;
  final Map<String, dynamic>? user;
  final A11ySettings a11y;
  final ValueChanged<A11ySettings> onA11yChanged;
  final VoidCallback onSpeakSummary;
  final VoidCallback onOpenAdmin;
  final VoidCallback onGoAuth;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          'Perfil & Acessibilidade',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        _buildUserCard(p),
        const SizedBox(height: 12),
        _buildA11yPanel(p),
        const SizedBox(height: 12),
        _buildAdminShortcut(p),
        const SizedBox(height: 10),
        _buildLogoutButton(p),
      ],
    );
  }

  Widget _buildUserCard(SrPalette p) {
    if (user == null) {
      return SrCard(
        palette: p,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Visitante (Modo Anônimo)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Entre para reportar e validar ocorrências',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 90,
              child: SrPrimaryButton(
                palette: p,
                label: 'Entrar',
                onPressed: onGoAuth,
              ),
            ),
          ],
        ),
      );
    }
    return SrCard(
      palette: p,
      child: Row(
        children: [
          _userAvatar(initialsFromName(user!['nome'] as String?)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user!['nome'] as String? ?? '',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                Text(
                  user!['email'] as String? ?? '',
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
                Text(
                  '${(user!['cargo'] as String? ?? 'motorista').toUpperCase()} • ${user!['pontos'] ?? 0} pts',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: p.cyan,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _userAvatar(String initials) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFF0A5C6B), Color(0xFF00B4D8)],
        ),
      ),
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildA11yPanel(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _a11yHeader(p),
          const SizedBox(height: 12),
          _label('Tema Visual & Contraste'),
          _themeRow(p),
          const SizedBox(height: 10),
          _label('Tamanho da Fonte'),
          _fontRow(p),
          const SizedBox(height: 10),
          _switchTile(
            p,
            'Leitura Automática por Voz (TTS)',
            'Lê em voz alta alertas de chuva, desvios e confirmações',
            a11y.tts,
            (v) => onA11yChanged(a11y.copyWith(tts: v)),
          ),
          const SizedBox(height: 8),
          _switchTile(
            p,
            'Modo Rota Acessível (PCD) Padrão',
            "Prioriza rotas sem obras, lâmina d'água ou bloqueios",
            a11y.pcdRoute,
            (v) => onA11yChanged(a11y.copyWith(pcdRoute: v)),
          ),
          const SizedBox(height: 8),
          _switchTile(
            p,
            'Reduzir Animações',
            'Desativa efeitos pulsantes e transições',
            a11y.reducedMotion,
            (v) => onA11yChanged(a11y.copyWith(reducedMotion: v)),
          ),
          const SizedBox(height: 12),
          SrPrimaryButton(
            palette: p,
            icon: Icons.record_voice_over,
            label: 'Ouvir Resumo de Alertas da Região',
            onPressed: onSpeakSummary,
          ),
        ],
      ),
    );
  }

  Widget _a11yHeader(SrPalette p) {
    return Row(
      children: [
        Icon(Icons.accessibility_new, size: 22, color: p.cyan),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Acessibilidade para Pessoas com Deficiência (PCD)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              Text(
                'Personalize contraste, leitura de tela e tamanho de texto.',
                style: TextStyle(fontSize: 11, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _themeRow(SrPalette p) {
    const items = [
      (AppThemeMode.light, 'Claro'),
      (AppThemeMode.dark, 'Noturno'),
      (AppThemeMode.contrast, 'Alto Contraste'),
    ];
    return Row(
      children: items.map((e) {
        final active = a11y.theme == e.$1;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _choiceBox(
              p,
              e.$2,
              active,
              () => onA11yChanged(a11y.copyWith(theme: e.$1)),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _fontRow(SrPalette p) {
    const items = [
      (AppFontScale.normal, 'A Padrão'),
      (AppFontScale.lg, 'A+ Grande'),
      (AppFontScale.xl, 'A++ Extra'),
    ];
    return Row(
      children: items.map((e) {
        final active = a11y.font == e.$1;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _choiceBox(
              p,
              e.$2,
              active,
              () => onA11yChanged(a11y.copyWith(font: e.$1)),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _choiceBox(
    SrPalette p,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? p.primary : p.cardAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? p.primary : p.border),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: active ? p.onPrimary : p.text,
          ),
        ),
      ),
    );
  }

  Widget _switchTile(
    SrPalette p,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Text(subtitle, style: TextStyle(fontSize: 10, color: p.muted)),
              ],
            ),
          ),
          Switch(value: value, activeThumbColor: p.cyan, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildAdminShortcut(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onOpenAdmin,
      child: SrCard(
        palette: p,
        radius: 12,
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.admin_panel_settings, size: 18, color: p.cyan),
            const SizedBox(width: 8),
            const Text(
              'Abrir Painel Web Administrativo (Locais Crônicos)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onLogout,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: p.dangerBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout, size: 18, color: p.danger),
            const SizedBox(width: 6),
            Text(
              'Sair / Trocar Conta',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: p.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}
