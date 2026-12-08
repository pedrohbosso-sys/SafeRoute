import 'package:cloud_firestore/cloud_firestore.dart';

import 'local.dart';

class Ocorrencia {
  const Ocorrencia({
    required this.id,
    required this.usuarioId,
    required this.localId,
    required this.tipo,
    required this.descricao,
    required this.dataOcorrencia,
    required this.validade,
    required this.status,
    this.gravidade = 1,
    this.fotoUrl,
    this.confirmadas = 0,
    this.contestadas = 0,
    this.votosPorUsuario = const {},
    this.local,
    this.createdAt,
  });

  final String id;
  final String usuarioId;
  final String localId;
  final String tipo;
  final String descricao;
  final DateTime dataOcorrencia;
  final DateTime validade;
  final String status;
  final int gravidade;
  final String? fotoUrl;
  final int confirmadas;
  final int contestadas;
  final Map<String, bool> votosPorUsuario;
  final Local? local;
  final DateTime? createdAt;

  bool get ativa => status == 'ativa' && validade.isAfter(DateTime.now());

  bool? votoDoUsuario(String? id) => id == null ? null : votosPorUsuario[id];

  factory Ocorrencia.fromJson(Map<String, dynamic> json) {
    final localData = json['local'];
    final confirmations = json['confirmacoes'] ?? json['confirmacao'] ?? [];
    final confirmationValues = confirmations is Map
        ? confirmations.values
        : (confirmations as List).map((value) => (value as Map)['confirmada']);
    final votesByUser = <String, bool>{};
    if (confirmations is Map) {
      for (final entry in confirmations.entries) {
        if (entry.key is String && entry.value is bool) {
          votesByUser[entry.key as String] = entry.value as bool;
        }
      }
    }
    return Ocorrencia(
      id: json['id'].toString(),
      usuarioId: json['usuario_id'] as String,
      localId:
          (json['local_id'] ?? (localData is Map ? localData['id'] : null))
              ?.toString() ??
          '',
      tipo: json['tipo'] as String,
      descricao: json['descricao'] as String? ?? '',
      dataOcorrencia: _parseDate(json['data_ocorrencia'])!,
      validade: _parseDate(json['validade'])!,
      status: json['status'] as String,
      gravidade: json['gravidade'] as int? ?? 1,
      fotoUrl: json['foto_url'] as String?,
      confirmadas: confirmationValues.where((value) => value == true).length,
      contestadas: confirmationValues.where((value) => value == false).length,
      votosPorUsuario: votesByUser,
      local: localData is Map
          ? Local.fromJson(Map<String, dynamic>.from(localData))
          : null,
      createdAt: _parseDate(json['created_at']),
    );
  }
}

DateTime? _parseDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.tryParse(value?.toString() ?? '');
}
