import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Cartão padrão `.sr-card` do layout mobile web.
class SrCard extends StatelessWidget {
  const SrCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 16,
    this.borderColor,
    this.borderWidth = 1,
    this.leftAccentColor,
  });

  final SrPalette palette;
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? borderColor;
  final double borderWidth;
  final Color? leftAccentColor;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? palette.border,
          width: borderWidth,
        ),
      ),
      child: child,
    );
    if (leftAccentColor == null) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: leftAccentColor!, width: 4)),
        ),
        child: box,
      ),
    );
  }
}

/// Superfície secundária `.sr-card-alt`.
class SrCardAlt extends StatelessWidget {
  const SrCardAlt({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.radius = 12,
  });

  final SrPalette palette;
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.cardAlt,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.border),
      ),
      child: child,
    );
  }
}

/// Ícone de marca com gradiente `#0A5C6B -> #00B4D8`.
class SrBrandMark extends StatelessWidget {
  const SrBrandMark({
    super.key,
    this.size = 64,
    this.iconSize = 34,
    this.radius = 16,
  });

  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A5C6B), Color(0xFF00B4D8)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330A5C6B),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Icon(Icons.water_drop, color: Colors.white, size: iconSize),
    );
  }
}

/// Botão primário `.sr-btn-primary` com alvo mínimo acessível de 44px.
class SrPrimaryButton extends StatelessWidget {
  const SrPrimaryButton({
    super.key,
    required this.palette,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.radius = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final SrPalette palette;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onPressed == null
          ? palette.primary.withValues(alpha: 0.45)
          : palette.primary,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: padding,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: _buildChildren(),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildChildren() {
    final style = TextStyle(
      color: palette.onPrimary,
      fontSize: 13,
      fontWeight: FontWeight.w800,
    );
    return [
      if (icon != null) ...[
        Icon(icon, size: 18, color: palette.onPrimary),
        const SizedBox(width: 6),
      ],
      Flexible(child: Text(label, style: style, overflow: TextOverflow.ellipsis)),
      if (trailingIcon != null) ...[
        const SizedBox(width: 6),
        Icon(trailingIcon, size: 18, color: palette.onPrimary),
      ],
    ];
  }
}

/// Pill pequena de status/categoria usada nos cartões.
class SrBadge extends StatelessWidget {
  const SrBadge({
    super.key,
    required this.label,
    required this.bgColor,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color bgColor;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão de ocorrência idêntico ao `renderOccurrenceCardHtml` do mobile web.
class SrOccurrenceCard extends StatelessWidget {
  const SrOccurrenceCard({
    super.key,
    required this.palette,
    required this.item,
    required this.onTap,
  });

  final SrPalette palette;
  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = typeMetaOf(item['tipo'] as String?);
    final status = item['status'] as String? ?? 'ativo';
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SrCard(
        palette: palette,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopRow(status, meta),
            const SizedBox(height: 8),
            Text(
              item['endereco'] as String? ?? 'Local sem endereço',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              '${item['cidade'] ?? ''} • Confiabilidade ${item['confiabilidade'] ?? 80}%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: palette.cyan,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item['descricao'] as String? ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: palette.muted),
            ),
            const SizedBox(height: 8),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopRow(String status, TypeMeta meta) {
    final badge = switch (status) {
      'liberado' => SrBadge(
          label: 'Via Liberada',
          bgColor: palette.safeBg,
          textColor: palette.safe,
        ),
      'expirado' => SrBadge(
          label: 'Expirada',
          bgColor: palette.cardAlt,
          textColor: palette.muted,
        ),
      _ => SrBadge(
          label: '${meta.label} • ${gravityLabel(item['gravidade'] as String?)}',
          bgColor: meta.color.withValues(alpha: 0.14),
          textColor: meta.color,
        ),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: badge),
        const SizedBox(width: 8),
        Text(
          formatTimeAgo(item['dataOcorrencia'] as String?),
          style: TextStyle(fontSize: 11, color: palette.muted),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(Icons.thumb_up, size: 14, color: palette.safe),
            const SizedBox(width: 4),
            Text(
              '${item['confirmacoes'] ?? 0} confirmações',
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ],
        ),
        Text(
          'Confirmar / Desvio →',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: palette.cyan,
          ),
        ),
      ],
    );
  }
}

/// Cartão de ponto crônico idêntico ao painel Comunidade do mobile web.
class SrChronicSpotCard extends StatelessWidget {
  const SrChronicSpotCard({
    super.key,
    required this.palette,
    required this.spot,
  });

  final SrPalette palette;
  final Map<String, dynamic> spot;

  @override
  Widget build(BuildContext context) {
    final risk = (spot['riscoNivel'] as String? ?? 'alto').toUpperCase();
    return SrCard(
      palette: palette,
      leftAccentColor: palette.warn,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SrBadge(
                label: 'RISCO $risk • ${spot['frequenciaAnual'] ?? 0}x/ano',
                bgColor: palette.warnBg,
                textColor: palette.warn,
              ),
              Text(
                spot['cidade'] as String? ?? '',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: palette.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            spot['nomeTrecho'] as String? ?? 'Trecho monitorado',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            spot['causaPrincipal'] as String? ?? '',
            style: TextStyle(fontSize: 12, color: palette.muted),
          ),
          const SizedBox(height: 6),
          Text(
            'Fonte: ${spot['fonteNoticia'] ?? 'Defesa Civil'}',
            style: TextStyle(fontSize: 10, color: palette.muted),
          ),
        ],
      ),
    );
  }
}

/// Cabeçalho mobile superior com pílula de clima e ações rápidas.
class SrMobileHeader extends StatelessWidget {
  const SrMobileHeader({
    super.key,
    required this.palette,
    required this.cityInfo,
    required this.selectedCity,
    required this.hasRainAlert,
    required this.initials,
    required this.onOpenA11y,
    required this.onOpenWeather,
    required this.onOpenProfile,
  });

  final SrPalette palette;
  final Map<String, dynamic>? cityInfo;
  final String selectedCity;
  final bool hasRainAlert;
  final String initials;
  final VoidCallback onOpenA11y;
  final VoidCallback onOpenWeather;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          const SrBrandMark(size: 32, iconSize: 18, radius: 10),
          const SizedBox(width: 8),
          Expanded(child: _buildTitleColumn()),
          _iconCircle(Icons.accessibility_new, palette.cyan, onOpenA11y),
          const SizedBox(width: 6),
          _weatherButton(),
          const SizedBox(width: 6),
          _avatarButton(),
        ],
      ),
    );
  }

  Widget _buildTitleColumn() {
    final temp = cityInfo?['temperatura'] ?? '--';
    final prob = cityInfo?['probabilidadeChuva'] ?? '--';
    final icon = weatherIconOf(cityInfo?['icone'] as String?);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'SafeRoute',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 6),
            _weatherPill(icon, '$temp°C • $prob%'),
          ],
        ),
        Text(
          selectedCity == 'Todas'
              ? 'Americana • SBO • N. Odessa • Sumaré'
              : '$selectedCity - SP',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: palette.muted),
        ),
      ],
    );
  }

  Widget _weatherPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.cyan.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cyan.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: palette.cyan),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: palette.cyan,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconCircle(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: palette.cardAlt,
          shape: BoxShape.circle,
          border: Border.all(color: palette.border),
        ),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }

  Widget _weatherButton() {
    return Stack(
      children: [
        _iconCircle(Icons.thunderstorm, palette.text, onOpenWeather),
        if (hasRainAlert)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: palette.danger,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _avatarButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onOpenProfile,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFF0A5C6B),
          shape: BoxShape.circle,
        ),
        child: Text(
          initials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Barra inferior com as 5 abas principais do app mobile web.
class SrBottomNav extends StatelessWidget {
  const SrBottomNav({
    super.key,
    required this.palette,
    required this.activeIndex,
    required this.onSelect,
  });

  final SrPalette palette;
  final int activeIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.map, 'Mapa'),
      (Icons.alt_route, 'Rotas'),
      (Icons.add_circle, 'Reportar'),
      (Icons.groups, 'Comunidade'),
      (Icons.person, 'Perfil/PCD'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: List.generate(items.length, (idx) {
          final selected = idx == activeIndex;
          final color = selected ? palette.cyan : palette.muted;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelect(idx),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(items[idx].$1, size: 22, color: color),
                    const SizedBox(height: 2),
                    Text(
                      items[idx].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: color,
                      ),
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
}

/// Barra superior exibida no desktop acima da moldura mobile (`440px`).
class SrDesktopUtilityBar extends StatelessWidget {
  const SrDesktopUtilityBar({
    super.key,
    required this.onOpenAdmin,
  });

  final VoidCallback onOpenAdmin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 440,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildStatusLabel(),
            _buildAdminButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusLabel() {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF34D399),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'SafeRoute Mobile',
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Text(
          ' • RPT',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildAdminButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onOpenAdmin,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0x3300B4D8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x4D22D3EE)),
        ),
        child: const Row(
          children: [
            Icon(Icons.admin_panel_settings, size: 15, color: Color(0xFF67E8F9)),
            SizedBox(width: 4),
            Text(
              'Painel Web',
              style: TextStyle(
                color: Color(0xFF67E8F9),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
