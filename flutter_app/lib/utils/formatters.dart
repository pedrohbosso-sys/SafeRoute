import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Lista oficial de municípios atendidos na RPT.
const List<String> srCities = [
  'Americana',
  "Santa Bárbara d'Oeste",
  'Nova Odessa',
  'Sumaré',
];

/// Metadados visuais de cada tipo de ocorrência.
class TypeMeta {
  const TypeMeta(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

/// Retorna metadados visuais do tipo de ocorrência.
TypeMeta typeMetaOf(String? type) => switch (type) {
      'alagamento' =>
        const TypeMeta('Alagamento', Color(0xFFE63946), Icons.water),
      'enchente' =>
        const TypeMeta('Enchente', Color(0xFF2563EB), Icons.flood),
      'obra' =>
        const TypeMeta('Obras na Pista', Color(0xFFD97706), Icons.construction),
      'interdicao' =>
        const TypeMeta('Interdição', Color(0xFF9333EA), Icons.block),
      _ => const TypeMeta('Outro Risco', Color(0xFF64748B), Icons.warning),
    };

/// Rótulo legível da gravidade da ocorrência.
String gravityLabel(String? g) => switch (g) {
      'lamina' => "Lâmina d'água (< 10cm)",
      'medio' => 'Nível Médio (meia roda)',
      'grave' => 'Grave / Intransitável',
      _ => g ?? 'Moderada',
    };

/// Ícone meteorológico correspondente ao nome enviado pela API.
IconData weatherIconOf(String? name) => switch (name) {
      'wb_sunny' => Icons.wb_sunny,
      'partly_cloudy_day' => Icons.cloud_queue,
      'foggy' => Icons.foggy,
      'rainy' => Icons.grain,
      'thunderstorm' => Icons.thunderstorm,
      _ => Icons.cloud,
    };

/// Formata tempo relativo em pt-BR (ex: "há 12 min").
String formatTimeAgo(String? iso) {
  final parsed = DateTime.tryParse(iso ?? '');
  if (parsed == null) return 'agora';
  final diffMin = DateTime.now().difference(parsed).inMinutes.clamp(1, 99999);
  if (diffMin < 60) return 'há $diffMin min';
  final hours = diffMin ~/ 60;
  if (hours < 24) return 'há ${hours}h';
  return 'há ${hours ~/ 24}d';
}

/// Extrai iniciais do nome para o avatar do cabeçalho.
String initialsFromName(String? name) {
  if (name == null || name.trim().isEmpty) return 'SR';
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.take(2).map((p) => p[0]).join().toUpperCase();
}

/// Retorna centro e zoom do mapa para a cidade selecionada.
(LatLng, double) cityCameraOf(String city) => switch (city) {
      'Americana' => (const LatLng(-22.7391, -47.3314), 14.0),
      "Santa Bárbara d'Oeste" => (const LatLng(-22.7539, -47.4147), 14.0),
      'Nova Odessa' => (const LatLng(-22.7794, -47.2952), 14.0),
      'Sumaré' => (const LatLng(-22.8219, -47.2669), 14.0),
      _ => (const LatLng(-22.772, -47.335), 12.0),
    };

/// Filtra uma lista de mapas pela cidade selecionada.
List<Map<String, dynamic>> filterByCity(
  List<Map<String, dynamic>> values,
  String city,
) {
  if (city == 'Todas') return values;
  return values.where((v) => v['cidade'] == city).toList();
}

/// Converte valor dinâmico em double com fallback seguro.
double asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? fallback;
}

/// Converte lista dinâmica em lista tipada de mapas.
List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is! List) return [];
  return value.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}
