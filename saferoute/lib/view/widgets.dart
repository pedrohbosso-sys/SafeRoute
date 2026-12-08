import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../controller/app_controller.dart';
import '../model/ocorrencia.dart';
import '../theme/sr_theme.dart';

/// Exibe mensagem rápida em SnackBar.
void message(BuildContext context, String value) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
}

/// Rótulo legível para o tipo de ocorrência.
String typeLabel(String type) => switch (type) {
      'alagamento' => 'Alagamento',
      'enchente' => 'Enchente',
      'obras' || 'obra' => 'Obras na Pista',
      'interdicao' => 'Interdição',
      _ => 'Outro Risco',
    };

/// Cor de destaque por tipo de ocorrência.
Color typeColor(String type) => switch (type) {
      'alagamento' => const Color(0xFFE63946),
      'enchente' => const Color(0xFF2563EB),
      'obras' || 'obra' => const Color(0xFFD97706),
      'interdicao' => const Color(0xFF9333EA),
      _ => const Color(0xFF64748B),
    };

/// Ícone correspondente ao tipo de ocorrência.
IconData typeIcon(String type) => switch (type) {
      'alagamento' => Icons.water,
      'enchente' => Icons.flood,
      'obras' || 'obra' => Icons.construction,
      'interdicao' => Icons.block,
      _ => Icons.warning_amber,
    };

/// Rótulo legível para gravidade numérica do modelo.
String gravityLabel(int gravidade) => switch (gravidade) {
      3 => 'Grave / Intransitável',
      2 => 'Nível Médio (meia roda)',
      _ => "Lâmina d'água (< 10cm)",
    };

/// Formata tempo relativo em português.
String formatTimeAgo(DateTime dt) {
  final mins = DateTime.now().difference(dt.toLocal()).inMinutes.clamp(1, 99999);
  if (mins < 60) return 'há $mins min';
  final h = mins ~/ 60;
  if (h < 24) return 'há ${h}h';
  return 'há ${h ~/ 24}d';
}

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

/// Ícone de marca SafeRoute com gradiente `#0A5C6B -> #00B4D8`.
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
          BoxShadow(color: Color(0x330A5C6B), blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: Icon(Icons.water_drop, color: Colors.white, size: iconSize),
    );
  }
}

/// Botão primário `.sr-btn-primary` com altura acessível mínima de 44px.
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
      color: onPressed == null ? palette.primary.withValues(alpha: 0.45) : palette.primary,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: padding,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: palette.onPrimary),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.onPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 6),
                Icon(trailingIcon, size: 18, color: palette.onPrimary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pill pequena de status/categoria.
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
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: textColor),
          ),
        ],
      ),
    );
  }
}

/// Camada de tiles usando Mapbox (quando configurado) ou OpenStreetMap.
TileLayer buildMapTileLayer(SrPalette palette) {
  if (mapboxConfigured) {
    final style = palette.brightness == Brightness.dark ? 'dark-v11' : 'streets-v12';
    return TileLayer(
      urlTemplate:
          'https://api.mapbox.com/styles/v1/mapbox/$style/tiles/256/{z}/{x}/{y}?access_token=$mapboxToken',
      userAgentPackageName: 'com.saferoute.saferoute',
    );
  }
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.saferoute.saferoute',
  );
}

/// Mapa interativo unificado para as telas Mapa e Rotas.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.controller,
    required this.palette,
    this.onIncident,
    this.mapController,
    this.showRouteLinesOnly = false,
  });

  final AppController controller;
  final SrPalette palette;
  final ValueChanged<Ocorrencia>? onIncident;
  final MapController? mapController;
  final bool showRouteLinesOnly;

  @override
  Widget build(BuildContext context) {
    final (center, zoom) = controller.currentCityCamera();
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(initialCenter: center, initialZoom: zoom),
      children: [
        if (controller.mapLayerVisible) buildMapTileLayer(palette),
        CircleLayer(circles: _buildCircles()),
        if (controller.routesLayerVisible && controller.routes.isNotEmpty)
          PolylineLayer(polylines: _buildPolylines()),
        MarkerLayer(markers: _buildMarkers()),
      ],
    );
  }

  List<CircleMarker> _buildCircles() {
    final list = <CircleMarker>[];
    if (controller.hotspotsLayerVisible) {
      for (final h in controller.floodHotspots) {
        list.add(CircleMarker(
          point: h.location,
          radius: 140,
          useRadiusInMeter: true,
          color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
          borderColor: const Color(0xFFF59E0B),
          borderStrokeWidth: 2,
        ));
      }
    }
    if (!showRouteLinesOnly && controller.rainLayerVisible && controller.weather?.rainAlert == true) {
      for (final entry in rptCityCenters.values) {
        list.add(CircleMarker(
          point: entry,
          radius: 1400,
          useRadiusInMeter: true,
          color: const Color(0xFF00B4D8).withValues(alpha: 0.14),
          borderColor: const Color(0xFF00B4D8),
          borderStrokeWidth: 1,
        ));
      }
    }
    return list;
  }

  List<Polyline> _buildPolylines() {
    return controller.routes.asMap().entries.map((entry) {
      final selected = entry.key == controller.selectedRoute;
      final r = entry.value;
      final color = r.safe ? const Color(0xFF10B981) : const Color(0xFFEF4444);
      return Polyline(
        points: r.points,
        strokeWidth: selected ? 6 : 3.5,
        color: color.withValues(alpha: selected ? 0.95 : 0.45),
      );
    }).toList();
  }

  List<Marker> _buildMarkers() {
    return [
      Marker(
        point: controller.position,
        width: 18,
        height: 18,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF00B4D8),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
        ),
      ),
      if (controller.destination != null)
        Marker(
          point: controller.destination!,
          width: 34,
          height: 34,
          child: const Icon(Icons.location_on, color: Color(0xFF10B981), size: 34),
        ),
      if (controller.hotspotsLayerVisible)
        ...controller.floodHotspots.map((h) => _pin(h.location, const Color(0xFFD97706), Icons.flood, null)),
      ...controller.incidents
          .where((i) => i.local != null)
          .map((i) => _pin(
                LatLng(i.local!.latitude, i.local!.longitude),
                typeColor(i.tipo),
                typeIcon(i.tipo),
                () => onIncident?.call(i),
              )),
    ];
  }

  Marker _pin(LatLng pt, Color color, IconData icon, VoidCallback? onTap) {
    return Marker(
      point: pt,
      width: 34,
      height: 34,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
      ),
    );
  }
}

/// Barra de controles de camadas idêntica à do mobile web.
class MapLayerControls extends StatelessWidget {
  const MapLayerControls({
    super.key,
    required this.controller,
    required this.palette,
  });

  final AppController controller;
  final SrPalette palette;

  @override
  Widget build(BuildContext context) {
    return SrCard(
      palette: palette,
      padding: const EdgeInsets.all(8),
      radius: 12,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _check('Ocorrências', controller.mapLayerVisible, const Color(0xFFE63946), controller.toggleMapLayer),
            const SizedBox(width: 6),
            _check('Pts Crônicos', controller.hotspotsLayerVisible, const Color(0xFFF59E0B), controller.toggleHotspotsLayer),
            const SizedBox(width: 6),
            _check('Radar Chuva', controller.rainLayerVisible, const Color(0xFF00B4D8), controller.toggleRainLayer),
            const SizedBox(width: 6),
            _check('Rotas', controller.routesLayerVisible, const Color(0xFF10B981), controller.toggleRoutesLayer),
          ],
        ),
      ),
    );
  }

  Widget _check(String label, bool active, Color accent, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: SrCardAlt(
        palette: palette,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        radius: 8,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.check_box : Icons.check_box_outline_blank,
              size: 16,
              color: active ? accent : palette.muted,
            ),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// Cartão de ocorrência para listas do mapa e comunidade.
class SrOccurrenceTile extends StatelessWidget {
  const SrOccurrenceTile({
    super.key,
    required this.palette,
    required this.item,
    required this.onTap,
  });

  final SrPalette palette;
  final Ocorrencia item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = typeColor(item.tipo);
    final score = (55 + item.confirmadas * 4 - item.contestadas * 15).clamp(10, 100);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SrCard(
        palette: palette,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topRow(color),
            const SizedBox(height: 8),
            Text(
              item.local?.endereco ?? 'Local não informado',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            Text(
              'Confiabilidade $score%',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.cyan),
            ),
            const SizedBox(height: 6),
            Text(
              item.descricao.isEmpty ? 'Sem detalhes informados.' : item.descricao,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: palette.muted),
            ),
            const SizedBox(height: 8),
            _footerRow(),
          ],
        ),
      ),
    );
  }

  Widget _topRow(Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: SrBadge(
            label: '${typeLabel(item.tipo)} • ${gravityLabel(item.gravidade)}',
            bgColor: color.withValues(alpha: 0.14),
            textColor: color,
          ),
        ),
        const SizedBox(width: 8),
        Text(formatTimeAgo(item.dataOcorrencia), style: TextStyle(fontSize: 11, color: palette.muted)),
      ],
    );
  }

  Widget _footerRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(Icons.thumb_up, size: 14, color: palette.safe),
            const SizedBox(width: 4),
            Text('${item.confirmadas} confirmações', style: TextStyle(fontSize: 11, color: palette.muted)),
          ],
        ),
        Text(
          'Confirmar / Desvio →',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: palette.cyan),
        ),
      ],
    );
  }
}
