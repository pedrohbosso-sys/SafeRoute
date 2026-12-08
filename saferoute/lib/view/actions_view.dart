import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import 'widgets.dart';

/// Tela 4: Reporte colaborativo de ocorrências (RF11, RF12, RN01, RN02).
class ActionsView extends StatefulWidget {
  const ActionsView({
    super.key,
    required this.controller,
    required this.palette,
    required this.onDone,
    required this.onGoLogin,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onDone;
  final VoidCallback onGoLogin;

  @override
  State<ActionsView> createState() => _ActionsViewState();
}

class _ActionsViewState extends State<ActionsView> {
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _miniMapCtrl = MapController();

  String _type = 'alagamento';
  int _severity = 2;
  String _city = rptCities.first;
  int _validityHours = 4;
  LatLng? _adjustedPoint;
  Uint8List? _photoBytes;
  bool _saving = false;

  @override
  void dispose() {
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final c = widget.controller;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _topBar(p),
        const SizedBox(height: 12),
        if (!c.authenticated) _authGate(p) else _formContent(p, c),
      ],
    );
  }

  Widget _topBar(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Reportar Ocorrência', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        InkWell(
          onTap: widget.onDone,
          child: Text('Voltar ao Mapa', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.cyan)),
        ),
      ],
    );
  }

  Widget _authGate(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(Icons.lock_person, size: 42, color: p.warn),
          const SizedBox(height: 10),
          const Text('Login necessário para publicar (RN01)', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Para garantir a confiabilidade dos alertas em Americana, SBO, Nova Odessa e Sumaré, apenas usuários autenticados podem registrar ocorrências.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 14),
          SrPrimaryButton(palette: p, label: 'Fazer Login ou Cadastro', onPressed: widget.onGoLogin),
        ],
      ),
    );
  }

  Widget _formContent(SrPalette p, AppController c) {
    final pt = _adjustedPoint ?? c.position;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _gpsCard(p, pt),
        const SizedBox(height: 14),
        _typeHeader(p),
        const SizedBox(height: 6),
        _typeGrid(p),
        const SizedBox(height: 14),
        const Text('Nível da Água / Gravidade', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        _severityList(p),
        const SizedBox(height: 14),
        _locationCard(p, pt),
        const SizedBox(height: 12),
        const Text('Descrição da Situação', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(controller: _descCtrl, maxLines: 2, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(hintText: 'Ex: Bueiro transbordando na faixa da direita...')),
        const SizedBox(height: 12),
        _photoBox(p),
        const SizedBox(height: 14),
        SrPrimaryButton(
          palette: p,
          icon: Icons.send,
          label: _saving ? 'Enviando...' : 'Enviar Registro de Ocorrência',
          onPressed: _saving ? null : _submit,
        ),
      ],
    );
  }

  Widget _gpsCard(SrPalette p, LatLng pt) {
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
                const Text('Transmissão em tempo real', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                Text('Lat ${pt.latitude.toStringAsFixed(5)}, Lng ${pt.longitude.toStringAsFixed(5)}', style: TextStyle(fontSize: 11, color: p.muted)),
              ],
            ),
          ),
          SrBadge(label: 'ATIVO', bgColor: p.safeBg, textColor: p.safe),
        ],
      ),
    );
  }

  Widget _typeHeader(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Tipo de Incidente', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        Text('Obrigatório', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.danger)),
      ],
    );
  }

  Widget _typeGrid(SrPalette p) {
    const items = [
      ('alagamento', 'Alagamento', 'Lâmina ou retenção na via', Icons.water, Color(0xFF00B4D8)),
      ('enchente', 'Enchente', 'Transbordamento de córrego', Icons.flood, Color(0xFF3B82F6)),
      ('obras', 'Obras na Pista', 'Desvios ou manutenção', Icons.construction, Color(0xFFF59E0B)),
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
              border: Border.all(color: active ? p.cyan : p.border, width: active ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(e.$4, size: 22, color: e.$5),
                const SizedBox(height: 4),
                Text(e.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                Text(e.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: p.muted)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _severityList(SrPalette p) {
    const items = [
      (1, "Lâmina d'água (< 10cm)", 'Transitável com cautela'),
      (2, 'Nível Médio (meia roda)', 'Risco Moderado • Desvio recomendado'),
      (3, 'Grave / Intransitável', 'Bloqueio total da via'),
    ];
    return Column(
      children: items.map((g) {
        final active = _severity == g.$1;
        final accent = g.$1 == 3 ? p.danger : p.cyan;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _severity = g.$1),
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
                        Text(g.$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: g.$1 == 3 ? p.danger : p.text)),
                        Text(g.$3, style: TextStyle(fontSize: 10, color: p.muted)),
                      ],
                    ),
                  ),
                  Icon(active ? Icons.radio_button_checked : Icons.radio_button_off, size: 18, color: active ? accent : p.muted),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _locationCard(SrPalette p, LatLng pt) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Local da Ocorrência (Toque no mapa para ajustar)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _miniMap(p, pt),
          const SizedBox(height: 10),
          _cityAndValidityRow(),
          const SizedBox(height: 8),
          TextField(
            controller: _addressCtrl,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(hintText: 'Ex: Av. Bandeirantes, altura 1200', labelText: 'Rua / Avenida / Referência'),
          ),
        ],
      ),
    );
  }

  Widget _miniMap(SrPalette p, LatLng pt) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 144,
        child: FlutterMap(
          mapController: _miniMapCtrl,
          options: MapOptions(initialCenter: pt, initialZoom: 14, onTap: (_, tap) => setState(() => _adjustedPoint = tap)),
          children: [
            buildMapTileLayer(p),
            MarkerLayer(markers: [Marker(point: pt, width: 34, height: 34, child: Icon(Icons.location_on, color: p.danger, size: 32))]),
          ],
        ),
      ),
    );
  }

  Widget _cityAndValidityRow() {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _city,
            decoration: const InputDecoration(labelText: 'Cidade'),
            items: rptCities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (v) {
              if (v == null) return;
              final center = rptCityCenters[v]!;
              setState(() {
                _city = v;
                _adjustedPoint = center;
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

  Widget _photoBox(SrPalette p) {
    return SrCard(
      palette: p,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          if (_photoBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(_photoBytes!, height: 130, width: double.infinity, fit: BoxFit.cover),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(onPressed: () => _pickPhoto(ImageSource.camera), icon: Icon(Icons.photo_camera, color: p.cyan), label: const Text('Câmera')),
              TextButton.icon(onPressed: () => _pickPhoto(ImageSource.gallery), icon: Icon(Icons.photo_library_outlined, color: p.cyan), label: const Text('Galeria')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final photo = await ImagePicker().pickImage(source: source, imageQuality: 75, maxWidth: 1600);
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      if (mounted) setState(() => _photoBytes = bytes);
    } catch (e) {
      if (mounted) message(context, 'Não foi possível adicionar a foto: $e');
    }
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      final ok = await widget.controller.report(
        type: _type,
        description: _descCtrl.text.trim(),
        point: _adjustedPoint ?? widget.controller.position,
        severity: _severity,
        addressLabel: _addressCtrl.text.trim().isEmpty ? _city : '${_addressCtrl.text.trim()} ($_city)',
        validityHours: _validityHours,
        photoBytes: _photoBytes,
      );
      if (!mounted) return;
      _descCtrl.clear();
      _addressCtrl.clear();
      _photoBytes = null;
      message(context, ok ? 'Ocorrência registrada!' : 'Ocorrência registrada sem foto.');
      widget.onDone();
    } catch (e) {
      if (mounted) message(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
