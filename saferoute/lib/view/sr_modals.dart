import 'package:flutter/material.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import 'widgets.dart';

/// Modal de Clima e Alertas de Chuva (Open-Meteo).
Future<void> showSrWeatherModal({
  required BuildContext context,
  required AppController controller,
  required SrPalette palette,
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
              _header(ctx, palette, 'Clima & Alerta de Chuvas', 'Monitoramento em tempo real via API Open-Meteo'),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionTitle(palette, 'SISTEMA DE ALERTAS DE CHUVA'),
                      const SizedBox(height: 6),
                      _alertBox(palette, controller.weather),
                      const SizedBox(height: 12),
                      _sectionTitle(palette, 'PREVISÃO NAS 4 CIDADES (OPEN-METEO)'),
                      const SizedBox(height: 6),
                      ..._cityWeatherCards(palette, controller),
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

Widget _alertBox(SrPalette p, WeatherSnapshot? w) {
  if (w != null && w.rainAlert) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Risco de Chuva Forte', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.danger)),
          const SizedBox(height: 4),
          Text(
            'Chuva ${w.precipitationMm.toStringAsFixed(1)} mm • Probabilidade ${w.precipitationProbability}%. Evite vias crônicas.',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
  return Text(
    'Nenhum alerta extraordinário de Defesa Civil ativo no momento.',
    style: TextStyle(fontSize: 12, color: p.muted),
  );
}

List<Widget> _cityWeatherCards(SrPalette p, AppController c) {
  final map = c.cityWeathers;
  if (map.isEmpty) {
    return [Text('Aguardando dados regionais de clima.', style: TextStyle(fontSize: 12, color: p.muted))];
  }
  return map.entries.map((e) {
    final w = e.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SrCardAlt(
        palette: p,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(w.rainAlert ? Icons.thunderstorm : Icons.cloud, color: w.rainAlert ? p.danger : p.cyan),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(
                    '${w.description} • Chuva: ${w.precipitationMm.toStringAsFixed(1)}mm (${w.precipitationProbability}%)',
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${w.temperatureC.toStringAsFixed(0)}°C', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('Umid. ${w.humidity}%', style: TextStyle(fontSize: 10, color: p.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }).toList();
}

/// Modal rápido de Acessibilidade PCD.
Future<void> showSrA11yModal({
  required BuildContext context,
  required AppController controller,
  required SrPalette palette,
  required VoidCallback onSpeakSummary,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SrCard(
          palette: palette,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(ctx, palette, 'Acessibilidade Rápida', null, icon: Icons.accessibility_new),
              const SizedBox(height: 12),
              _themeRow(ctx, palette, controller),
              const SizedBox(height: 8),
              _fontRow(ctx, palette, controller),
              const SizedBox(height: 12),
              SrPrimaryButton(
                palette: palette,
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
    ),
  );
}

Widget _themeRow(BuildContext ctx, SrPalette p, AppController c) {
  const opts = [
    (SrThemeMode.light, 'Claro'),
    (SrThemeMode.dark, 'Noturno'),
    (SrThemeMode.contrast, 'Alto Contraste'),
  ];
  return Row(
    children: opts.map((o) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: _pill(p, o.$2, c.themeMode == o.$1, () {
          c.setThemeMode(o.$1);
          Navigator.pop(ctx);
        }),
      ),
    )).toList(),
  );
}

Widget _fontRow(BuildContext ctx, SrPalette p, AppController c) {
  const opts = [
    (SrFontScale.normal, 'A Padrão'),
    (SrFontScale.lg, 'A+ Grande'),
    (SrFontScale.xl, 'A++ Extra'),
  ];
  return Row(
    children: opts.map((o) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: _pill(p, o.$2, c.fontScale == o.$1, () {
          c.setFontScale(o.$1);
          Navigator.pop(ctx);
        }),
      ),
    )).toList(),
  );
}

Widget _pill(SrPalette p, String label, bool active, VoidCallback onTap) {
  return InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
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

Widget _header(BuildContext ctx, SrPalette p, String title, String? sub, {IconData? icon}) {
  return Row(
    children: [
      if (icon != null) ...[Icon(icon, color: p.cyan, size: 22), const SizedBox(width: 6)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (sub != null) Text(sub, style: TextStyle(fontSize: 11, color: p.muted)),
          ],
        ),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => Navigator.pop(ctx),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: p.cardAlt, shape: BoxShape.circle, border: Border.all(color: p.border)),
          child: const Icon(Icons.close, size: 18),
        ),
      ),
    ],
  );
}

Widget _sectionTitle(SrPalette p, String text) {
  return Text(
    text,
    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.muted),
  );
}
