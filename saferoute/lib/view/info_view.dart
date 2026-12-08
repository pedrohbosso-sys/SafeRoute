import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import 'widgets.dart';

/// Tela de Perfil e Acessibilidade PCD completa.
class InfoView extends StatelessWidget {
  const InfoView({
    super.key,
    required this.controller,
    required this.palette,
    required this.onGoLogin,
    required this.onLogout,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onGoLogin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final c = controller;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text('Perfil & Acessibilidade', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        _userCard(p, c),
        const SizedBox(height: 12),
        _a11yPanel(context, p, c),
        const SizedBox(height: 12),
        _logoutBtn(p),
      ],
    );
  }

  Widget _userCard(SrPalette p, AppController c) {
    if (!c.authenticated) {
      return SrCard(
        palette: p,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Visitante (Modo Anônimo)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  Text('Entre para reportar e validar ocorrências', style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ),
            ),
            SizedBox(width: 90, child: SrPrimaryButton(palette: p, label: 'Entrar', onPressed: onGoLogin)),
          ],
        ),
      );
    }
    final name = (c.userName?.isNotEmpty == true) ? c.userName! : 'Motorista SafeRoute';
    return SrCard(
      palette: p,
      child: Row(
        children: [
          _avatar(name[0].toUpperCase()),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                Text(c.userEmail ?? '', style: TextStyle(fontSize: 12, color: p.muted)),
                Text('MOTORISTA AUTENTICADO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.cyan)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(String initial) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [Color(0xFF0A5C6B), Color(0xFF00B4D8)]),
      ),
      child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
    );
  }

  Widget _a11yPanel(BuildContext context, SrPalette p, AppController c) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _a11yHeader(p),
          const SizedBox(height: 12),
          const Text('Tema Visual & Contraste', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          _themeRow(p, c),
          const SizedBox(height: 10),
          const Text('Tamanho da Fonte', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          _fontRow(p, c),
          const SizedBox(height: 10),
          _switchTile(p, 'Leitura Automática por Voz (TTS)', 'Lê em voz alta alertas de chuva e desvios', c.ttsEnabled, c.setTtsEnabled),
          const SizedBox(height: 8),
          _switchTile(p, 'Modo Rota Acessível (PCD) Padrão', 'Prioriza rotas sem obras ou bloqueios', c.pcdRouteDefault, c.setPcdRouteDefault),
          const SizedBox(height: 8),
          _switchTile(p, 'Reduzir Animações', 'Desativa efeitos pulsantes e transições', c.reducedMotion, c.setReducedMotion),
          const SizedBox(height: 12),
          SrPrimaryButton(
            palette: p,
            icon: Icons.record_voice_over,
            label: 'Ouvir Resumo de Alertas da Região',
            onPressed: () => message(context, '${c.incidents.length} ocorrências ativas na região.'),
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
              const Text('Acessibilidade para Pessoas com Deficiência (PCD)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              Text('Personalize contraste, leitura de tela e tamanho de texto.', style: TextStyle(fontSize: 11, color: p.muted)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _themeRow(SrPalette p, AppController c) {
    const items = [
      (SrThemeMode.light, 'Claro'),
      (SrThemeMode.dark, 'Noturno'),
      (SrThemeMode.contrast, 'Alto Contraste'),
    ];
    return Row(
      children: items
          .map((e) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _choiceBox(p, e.$2, c.themeMode == e.$1, () => c.setThemeMode(e.$1)),
                ),
              ))
          .toList(),
    );
  }

  Widget _fontRow(SrPalette p, AppController c) {
    const items = [
      (SrFontScale.normal, 'A Padrão'),
      (SrFontScale.lg, 'A+ Grande'),
      (SrFontScale.xl, 'A++ Extra'),
    ];
    return Row(
      children: items
          .map((e) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _choiceBox(p, e.$2, c.fontScale == e.$1, () => c.setFontScale(e.$1)),
                ),
              ))
          .toList(),
    );
  }

  Widget _choiceBox(SrPalette p, String label, bool active, VoidCallback onTap) {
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
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? p.onPrimary : p.text),
        ),
      ),
    );
  }

  Widget _switchTile(SrPalette p, String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                Text(sub, style: TextStyle(fontSize: 10, color: p.muted)),
              ],
            ),
          ),
          Switch(value: value, activeThumbColor: p.cyan, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _logoutBtn(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onLogout,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout, size: 18, color: p.danger),
            const SizedBox(width: 6),
            Text('Sair / Trocar Conta', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.danger)),
          ],
        ),
      ),
    );
  }
}
