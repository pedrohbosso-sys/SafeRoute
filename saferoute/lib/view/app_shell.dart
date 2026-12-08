import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import 'actions_view.dart';
import 'community_view.dart';
import 'info_view.dart';
import 'map_view.dart';
import 'routes_view.dart';
import 'sr_modals.dart';
import 'widgets.dart';

/// Shell principal autenticado / anônimo com cabeçalho e barra de 5 abas.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.controller,
    required this.palette,
    required this.onLogout,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final c = widget.controller;
    return Column(
      children: [
        _buildHeader(p, c),
        Expanded(child: _buildBody(p, c)),
        _buildBottomNav(p),
      ],
    );
  }

  Widget _buildHeader(SrPalette p, AppController c) {
    final w = c.weather;
    final pillText = w == null ? '--°C' : '${w.temperatureC.toStringAsFixed(0)}°C • ${w.precipitationProbability}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          const SrBrandMark(size: 32, iconSize: 18, radius: 10),
          const SizedBox(width: 8),
          Expanded(child: _headerTitles(p, c, pillText)),
          _circleBtn(p, Icons.accessibility_new, p.cyan, () => _openA11y(p, c)),
          const SizedBox(width: 6),
          _weatherBtn(p, c),
          const SizedBox(width: 6),
          _avatarBtn(c),
        ],
      ),
    );
  }

  Widget _headerTitles(SrPalette p, AppController c, String pillText) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('SafeRoute', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(width: 6),
            _weatherPill(p, pillText),
          ],
        ),
        Text(
          c.selectedCity == 'Todas' ? 'Americana • SBO • N. Odessa • Sumaré' : '${c.selectedCity} - SP',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: p.muted),
        ),
      ],
    );
  }

  Widget _weatherPill(SrPalette p, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: p.cyan.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.cyan.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud, size: 12, color: p.cyan),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.cyan)),
        ],
      ),
    );
  }

  Widget _circleBtn(SrPalette p, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: p.cardAlt, shape: BoxShape.circle, border: Border.all(color: p.border)),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }

  Widget _weatherBtn(SrPalette p, AppController c) {
    return Stack(
      children: [
        _circleBtn(p, Icons.thunderstorm, p.text, () => showSrWeatherModal(context: context, controller: c, palette: p)),
        if (c.weather?.rainAlert == true)
          Positioned(
            top: 4,
            right: 4,
            child: Container(width: 9, height: 9, decoration: BoxDecoration(color: p.danger, shape: BoxShape.circle)),
          ),
      ],
    );
  }

  Widget _avatarBtn(AppController c) {
    final initials = c.authenticated ? (c.userName?.isNotEmpty == true ? c.userName![0].toUpperCase() : 'SR') : 'AN';
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _index = 4),
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: Color(0xFF0A5C6B), shape: BoxShape.circle),
        child: Text(initials, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
      ),
    );
  }

  Widget _buildBody(SrPalette p, AppController c) {
    return IndexedStack(
      index: _index,
      children: [
        MapView(
          controller: c,
          palette: p,
          onReport: () => setState(() => _index = 2),
          onRoutes: () => setState(() => _index = 1),
          onCommunity: () => setState(() => _index = 3),
        ),
        RoutesView(controller: c, palette: p),
        ActionsView(
          controller: c,
          palette: p,
          onDone: () => setState(() => _index = 0),
          onGoLogin: widget.onLogout,
        ),
        CommunityView(
          controller: c,
          palette: p,
          onRoute: () => setState(() => _index = 1),
        ),
        InfoView(
          controller: c,
          palette: p,
          onGoLogin: widget.onLogout,
          onLogout: widget.onLogout,
        ),
      ],
    );
  }

  Widget _buildBottomNav(SrPalette p) {
    const items = [
      (Icons.map, 'Mapa'),
      (Icons.alt_route, 'Rotas'),
      (Icons.add_circle, 'Reportar'),
      (Icons.groups, 'Comunidade'),
      (Icons.person, 'Perfil/PCD'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.border))),
      child: Row(
        children: List.generate(items.length, (i) {
          final active = i == _index;
          final color = active ? p.cyan : p.muted;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _index = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(items[i].$1, size: 22, color: color),
                    const SizedBox(height: 2),
                    Text(
                      items[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: color),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  void _openA11y(SrPalette p, AppController c) {
    showSrA11yModal(
      context: context,
      controller: c,
      palette: p,
      onSpeakSummary: () => message(context, '${c.incidents.length} ocorrências ativas na região.'),
    );
  }
}
