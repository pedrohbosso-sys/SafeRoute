import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/map_tiles.dart';
import '../widgets/sr_components.dart';

/// Tela 4: Reporte colaborativo de ocorrências (RF11, RF12, RN01, RN02).
class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.palette,
    required this.loggedIn,
    required this.onBackToMap,
    required this.onGoLogin,
    required this.onSubmitReport,
    required this.onShowToast,
  });

  final SrPalette palette;
  final bool loggedIn;
  final VoidCallback onBackToMap;
  final VoidCallback onGoLogin;
  final Future<void> Function(Map<String, dynamic> payload) onSubmitReport;
  final ValueChanged<String> onShowToast;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _form = GlobalKey<FormState>();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _miniMapCtrl = MapController();

  String _type = 'alagamento';
  String _gravity = 'medio';
  String _city = srCities.first;
  int _validityHours = 4;
  LatLng _coords = const LatLng(-22.7426, -47.3264);
  bool _sending = false;

  @override
  void dispose() {
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildTopBar(p),
        const SizedBox(height: 12),
        if (!widget.loggedIn) _buildAuthGate(p) else _buildForm(p),
      ],
    );
  }

  Widget _buildTopBar(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Reportar Ocorrência',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        InkWell(
          onTap: widget.onBackToMap,
          child: Text(
            'Voltar ao Mapa',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: p.cyan,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuthGate(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(Icons.lock_person, size: 42, color: p.warn),
          const SizedBox(height: 10),
          const Text(
            'Login necessário para publicar (RN01)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Para garantir a confiabilidade dos alertas em Americana, SBO, Nova Odessa e Sumaré, apenas usuários autenticados podem registrar ocorrências.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 14),
          SrPrimaryButton(
            palette: p,
            label: 'Fazer Login ou Cadastro',
            onPressed: widget.onGoLogin,
          ),
        ],
      ),
    );
  }

  Widget _buildForm(SrPalette p) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildGpsStatusCard(p),
          const SizedBox(height: 14),
          _buildTypeHeader(p),
          const SizedBox(height: 6),
          _buildTypeGrid(p),
          const SizedBox(height: 14),
          const Text(
            'Nível da Água / Gravidade',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          _buildGravityList(p),
          const SizedBox(height: 14),
          _buildLocationCard(p),
          const SizedBox(height: 12),
          const Text(
            'Descrição da Situação',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              hintText: 'Ex: Bueiro transbordando na faixa da direita...',
            ),
          ),
          const SizedBox(height: 14),
          SrPrimaryButton(
            palette: p,
            icon: Icons.send,
            label: _sending ? 'Enviando...' : 'Enviar Registro de Ocorrência',
            onPressed: _sending ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildGpsStatusCard(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(12),
      radius: 12,
      child: Row(
        children: [
          Icon(Icons.sensors, size: 20, color: p.cyan),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Transmissão em tempo real',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Lat ${_coords.latitude.toStringAsFixed(5)}, Lng ${_coords.longitude.toStringAsFixed(5)}',
                  style: TextStyle(fontSize: 11, color: p.muted),
                ),
              ],
            ),
          ),
          SrBadge(label: 'ATIVO', bgColor: p.safeBg, textColor: p.safe),
        ],
      ),
    );
  }

  Widget _buildTypeHeader(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Tipo de Incidente',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        Text(
          'Obrigatório',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: p.danger,
          ),
        ),
      ],
    );
  }

  Widget _buildTypeGrid(SrPalette p) {
    const items = [
      ('alagamento', 'Alagamento', 'Lâmina ou retenção na via', Icons.water, Color(0xFF00B4D8)),
      ('enchente', 'Enchente', 'Transbordamento de córrego', Icons.flood, Color(0xFF3B82F6)),
      ('obra', 'Obras na Pista', 'Desvios ou manutenção', Icons.construction, Color(0xFFF59E0B)),
      ('interdicao', 'Interdição / Bloqueio', 'Via fechada ou galho', Icons.block, Color(0xFFEF4444)),
    ];
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.55,
      children: items.map((e) {
        final active = _type == e.$1;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _type = e.$1),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: active ? p.cyan.withValues(alpha: 0.12) : p.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? p.cyan : p.border,
                width: active ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(e.$4, size: 22, color: e.$5),
                const SizedBox(height: 4),
                Text(
                  e.$2,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                Text(
                  e.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: p.muted),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGravityList(SrPalette p) {
    const items = [
      ('lamina', "Lâmina d'água (< 10cm)", 'Transitável com cautela'),
      ('medio', 'Nível Médio (meia roda)', 'Risco Moderado • Desvio recomendado'),
      ('grave', 'Grave / Intransitável', 'Bloqueio total da via'),
    ];
    return Column(
      children: items.map((g) {
        final active = _gravity == g.$1;
        final accent = g.$1 == 'grave' ? p.danger : p.cyan;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _gravity = g.$1),
            child: SrCard(
              palette: p,
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderColor: active ? accent : p.border,
              borderWidth: active ? 2 : 1,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: g.$1 == 'grave' ? p.danger : p.text,
                          ),
                        ),
                        Text(g.$3, style: TextStyle(fontSize: 10, color: p.muted)),
                      ],
                    ),
                  ),
                  Icon(
                    active ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 18,
                    color: active ? accent : p.muted,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLocationCard(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Local da Ocorrência (Toque no mapa para ajustar)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _buildMiniMap(p),
          const SizedBox(height: 10),
          _buildCityValidityRow(p),
          const SizedBox(height: 8),
          TextFormField(
            controller: _addressCtrl,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              hintText: 'Ex: Av. Bandeirantes, altura 1200',
              labelText: 'Rua / Avenida / Referência',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Informe o endereço' : null,
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMap(SrPalette p) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 144,
        child: FlutterMap(
          mapController: _miniMapCtrl,
          options: MapOptions(
            initialCenter: _coords,
            initialZoom: 14,
            onTap: (_, point) => setState(() => _coords = point),
          ),
          children: [
            buildSafeRouteTileLayer(p),
            MarkerLayer(
              markers: [
                Marker(
                  point: _coords,
                  width: 34,
                  height: 34,
                  child: Icon(Icons.location_on, color: p.danger, size: 32),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCityValidityRow(SrPalette p) {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _city,
            decoration: const InputDecoration(labelText: 'Cidade'),
            items: srCities
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              final (center, _) = cityCameraOf(v);
              setState(() {
                _city = v;
                _coords = center;
              });
              _miniMapCtrl.move(center, 14);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: _validityHours,
            decoration: const InputDecoration(labelText: 'Validade (RF18)'),
            items: const [
              DropdownMenuItem(value: 2, child: Text('Expira em 2h')),
              DropdownMenuItem(value: 4, child: Text('Expira em 4h')),
              DropdownMenuItem(value: 8, child: Text('Expira em 8h')),
              DropdownMenuItem(value: 12, child: Text('Expira em 12h')),
            ],
            onChanged: (v) => setState(() => _validityHours = v ?? 4),
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await widget.onSubmitReport({
        'tipo': _type,
        'gravidade': _gravity,
        'cidade': _city,
        'endereco': _addressCtrl.text.trim(),
        'latitude': _coords.latitude,
        'longitude': _coords.longitude,
        'descricao': _descCtrl.text.trim(),
        'validadeHoras': _validityHours,
      });
      _addressCtrl.clear();
      _descCtrl.clear();
    } catch (err) {
      widget.onShowToast(err.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
