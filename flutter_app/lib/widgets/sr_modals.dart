import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'sr_components.dart';

/// Exibe o modal de clima e alertas de chuva (API Open-Meteo).
Future<void> showSrWeatherModal({
  required BuildContext context,
  required SrPalette palette,
  required List<Map<String, dynamic>> cities,
  required List<Map<String, dynamic>> rainAlerts,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
        child: SrCard(
          palette: palette,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _modalHeader(
                ctx,
                palette,
                'Clima & Alerta de Chuvas',
                'Monitoramento em tempo real via API Open-Meteo',
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionLabel(palette, 'SISTEMA DE ALERTAS DE CHUVA'),
                      const SizedBox(height: 6),
                      ..._buildAlertsSection(palette, rainAlerts),
                      const SizedBox(height: 12),
                      _sectionLabel(
                        palette,
                        'PREVISÃO NAS 4 CIDADES (OPEN-METEO)',
                      ),
                      const SizedBox(height: 6),
                      ...cities.map((c) => _cityWeatherRow(palette, c)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

List<Widget> _buildAlertsSection(
  SrPalette palette,
  List<Map<String, dynamic>> alerts,
) {
  if (alerts.isEmpty) {
    return [
      Text(
        'Nenhum alerta extraordinário de Defesa Civil ativo no momento.',
        style: TextStyle(fontSize: 12, color: palette.muted),
      ),
    ];
  }
  return alerts.map((a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a['titulo'] as String? ?? 'Alerta de Chuva',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: palette.danger,
            ),
          ),
          Text(
            a['cidade'] as String? ?? '',
            style: TextStyle(fontSize: 11, color: palette.muted),
          ),
          const SizedBox(height: 4),
          Text(a['mensagem'] as String? ?? '', style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }).toList();
}

Widget _cityWeatherRow(SrPalette palette, Map<String, dynamic> c) {
  final hasAlert = c['alertaChuva'] == true;
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SrCardAlt(
      palette: palette,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(
            weatherIconOf(c['icone'] as String?),
            size: 24,
            color: hasAlert ? palette.danger : palette.cyan,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c['cidade'] as String? ?? '',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                Text(
                  '${c['condicao'] ?? ''} • Chuva: ${c['precipitacaoMm'] ?? 0}mm (${c['probabilidadeChuva'] ?? 0}%)',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${c['temperatura'] ?? '--'}°C',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Text(
                'Umid. ${c['umidade'] ?? '--'}%',
                style: TextStyle(fontSize: 10, color: palette.muted),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Exibe o modal rápido de acessibilidade PCD.
Future<void> showSrA11yModal({
  required BuildContext context,
  required SrPalette palette,
  required A11ySettings settings,
  required ValueChanged<A11ySettings> onChanged,
  required VoidCallback onSpeakSummary,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final activePalette = SrPalette.of(settings.theme);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SrCard(
              palette: activePalette,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _modalHeader(
                    ctx,
                    activePalette,
                    'Acessibilidade Rápida',
                    null,
                    leadingIcon: Icons.accessibility_new,
                  ),
                  const SizedBox(height: 12),
                  _themeSelectorRow(activePalette, settings, (next) {
                    onChanged(next);
                    Navigator.pop(ctx);
                  }),
                  const SizedBox(height: 8),
                  _fontSelectorRow(activePalette, settings, (next) {
                    onChanged(next);
                    Navigator.pop(ctx);
                  }),
                  const SizedBox(height: 12),
                  SrPrimaryButton(
                    palette: activePalette,
                    icon: Icons.volume_up,
                    label: 'Ler Alertas em Voz Alta',
                    onPressed: () {
                      Navigator.pop(ctx);
                      onSpeakSummary();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _themeSelectorRow(
  SrPalette palette,
  A11ySettings settings,
  ValueChanged<A11ySettings> onSelect,
) {
  const options = [
    (AppThemeMode.light, 'Claro'),
    (AppThemeMode.dark, 'Noturno'),
    (AppThemeMode.contrast, 'Alto Contraste'),
  ];
  return Row(
    children: options.map((opt) {
      final active = settings.theme == opt.$1;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: _optionPill(
            palette,
            opt.$2,
            active,
            () => onSelect(settings.copyWith(theme: opt.$1)),
          ),
        ),
      );
    }).toList(),
  );
}

Widget _fontSelectorRow(
  SrPalette palette,
  A11ySettings settings,
  ValueChanged<A11ySettings> onSelect,
) {
  const options = [
    (AppFontScale.normal, 'A Padrão'),
    (AppFontScale.lg, 'A+ Grande'),
    (AppFontScale.xl, 'A++ Extra'),
  ];
  return Row(
    children: options.map((opt) {
      final active = settings.font == opt.$1;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: _optionPill(
            palette,
            opt.$2,
            active,
            () => onSelect(settings.copyWith(font: opt.$1)),
          ),
        ),
      );
    }).toList(),
  );
}

Widget _optionPill(
  SrPalette palette,
  String label,
  bool active,
  VoidCallback onTap,
) {
  return InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: active ? palette.primary : palette.cardAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? palette.primary : palette.border),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: active ? palette.onPrimary : palette.text,
        ),
      ),
    ),
  );
}

Widget _modalHeader(
  BuildContext ctx,
  SrPalette palette,
  String title,
  String? subtitle, {
  IconData? leadingIcon,
}) {
  return Row(
    children: [
      if (leadingIcon != null) ...[
        Icon(leadingIcon, color: palette.cyan, size: 22),
        const SizedBox(width: 6),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            if (subtitle != null)
              Text(subtitle, style: TextStyle(fontSize: 11, color: palette.muted)),
          ],
        ),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => Navigator.pop(ctx),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.cardAlt,
            shape: BoxShape.circle,
            border: Border.all(color: palette.border),
          ),
          child: const Icon(Icons.close, size: 18),
        ),
      ),
    ],
  );
}

Widget _sectionLabel(SrPalette palette, String text) {
  return Text(
    text,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.5,
      color: palette.muted,
    ),
  );
}
