import 'package:cloud_firestore/cloud_firestore.dart';

class Local {
  const Local({
    required this.id,
    required this.endereco,
    required this.latitude,
    required this.longitude,
    this.createdAt,
  });

  final String id;
  final String endereco;
  final double latitude;
  final double longitude;
  final DateTime? createdAt;

  factory Local.fromJson(Map<String, dynamic> json) => Local(
    id: json['id']?.toString() ?? '',
    endereco: json['endereco'] as String? ?? '',
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    createdAt: _parseDate(json['created_at']),
  );
}

DateTime? _parseDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.tryParse(value?.toString() ?? '');
}
