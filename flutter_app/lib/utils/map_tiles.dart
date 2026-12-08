import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../theme/app_theme.dart';

/// Token público Mapbox injetado via `--dart-define=MAPBOX_ACCESS_TOKEN=...`.
const String mapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

/// Indica se um token Mapbox válido foi configurado em tempo de compilação.
const bool mapboxConfigured =
    mapboxToken != '' && mapboxToken != 'PUT_YOUR_MAPBOX_ACCESS_TOKEN_HERE';

/// Retorna a camada de mapa (Mapbox quando configurado, ou OpenStreetMap).
TileLayer buildSafeRouteTileLayer(SrPalette palette) {
  if (mapboxConfigured) {
    final style =
        palette.brightness == Brightness.dark ? 'dark-v11' : 'streets-v12';
    return TileLayer(
      urlTemplate:
          'https://api.mapbox.com/styles/v1/mapbox/$style/tiles/256/{z}/{x}/{y}?access_token=$mapboxToken',
      userAgentPackageName: 'com.saferoute.app',
    );
  }
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.saferoute.app',
  );
}
