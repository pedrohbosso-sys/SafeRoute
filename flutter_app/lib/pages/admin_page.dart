import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/sr_components.dart';

/// Painel Web Administrativo integrado para gestão de locais crônicos e moderação.
class AdminPage extends StatefulWidget {
  const AdminPage({
    super.key,
    required this.palette,
    required this.spots,
    required this.occurrences,
    required this.city,
    required this.loading,
    required this.onCityChanged,
    required this.onSaveSpot,
    required this.onDeleteSpot,
    required this.onModerate,
    required this.onRefresh,
    required this.onBackToMobile,
    required this.onShowToast,
  });

  final SrPalette palette;
  final List<Map<String, dynamic>> spots;
  final List<Map<String, dynamic>> occurrences;
  final String city;
  final bool loading;
  final ValueChanged<String> onCityChanged;
  final Future<void> Function(Map<String, dynamic>, {int? id}) onSaveSpot;
  final Future<void> Function(int id) onDeleteSpot;
  final Future<void> Function(int id, String status) onModerate;
  final Future<void> Function() onRefresh;
  final VoidCallback onBackToMobile;
  final ValueChanged<String> onShowToast;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _form = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _freqCtrl = TextEditingController(text: '1');
  final _latCtrl = TextEditingController(text: '-22.7391');
  final _lngCtrl = TextEditingController(text: '-47.3314');
  final _radiusCtrl = TextEditingController(text: '140');
  final _causeCtrl = TextEditingController();

  String _formCity = srCities.first;
  String _risk = 'alto';
  int? _editingId;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _districtCtrl.dispose();
    _freqCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _radiusCtrl.dispose();
    _causeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ranked = [...filterByCity(widget.spots, widget.city)]
      ..sort((a, b) =>
          asDouble(b['frequenciaAnual']).compareTo(asDouble(a['frequenciaAnual'])));
    return Scaffold(
      backgroundColor: p.bg,
      appBar: _buildAppBar(p),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildKpiRow(p),
              const SizedBox(height: 16),
              _buildSpotForm(p),
              const SizedBox(height: 16),
              _buildSpotsList(p, ranked),
              const SizedBox(height: 16),
              _buildModerationSection(p),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(SrPalette p) {
    return AppBar(
      backgroundColor: p.card,
      title: const Row(
        children: [
          SrBrandMark(size: 32, iconSize: 18, radius: 10),
          SizedBox(width: 10),
          Text(
            'SafeRoute Web Admin',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed: widget.loading ? null : widget.onRefresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Atualizar',
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextButton.icon(
            onPressed: widget.onBackToMobile,
            icon: Icon(Icons.smartphone, size: 18, color: p.cyan),
            label: Text(
              'App Mobile',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.cyan),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKpiRow(SrPalette p) {
    final activeOccs = widget.occurrences
        .where((o) => o['status'] == 'ativo' || o['status'] == 'confirmado')
        .length;
    return Row(
      children: [
        Expanded(child: _kpiCard(p, 'Locais Crônicos', '${widget.spots.length}', p.warn)),
        const SizedBox(width: 10),
        Expanded(child: _kpiCard(p, 'Ocorrências Ativas', '$activeOccs', p.danger)),
        const SizedBox(width: 10),
        Expanded(child: _kpiCard(p, 'Cidades RPT', '4', p.cyan)),
      ],
    );
  }

  Widget _kpiCard(SrPalette p, String label, String value, Color color) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpotForm(SrPalette p) {
    return SrCard(
      palette: p,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _editingId == null
                  ? 'Cadastrar local crônico de alagamento'
                  : 'Editar local monitorado',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            _cityAndRiskRow(),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nome da via / trecho'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 10),
            _freqAndCoordsRow(),
            const SizedBox(height: 10),
            TextFormField(
              controller: _causeCtrl,
              decoration: const InputDecoration(labelText: 'Causa / detalhes'),
            ),
            const SizedBox(height: 12),
            SrPrimaryButton(
              palette: p,
              icon: Icons.publish,
              label: _saving
                  ? 'Salvando...'
                  : _editingId == null
                      ? 'Salvar local'
                      : 'Atualizar local',
              onPressed: _saving ? null : _submitSpot,
            ),
            if (_editingId != null)
              TextButton(onPressed: _resetForm, child: const Text('Cancelar edição')),
          ],
        ),
      ),
    );
  }

  Widget _cityAndRiskRow() {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _formCity,
            decoration: const InputDecoration(labelText: 'Município'),
            items: srCities
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _formCity = v ?? srCities.first),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _risk,
            decoration: const InputDecoration(labelText: 'Nível de risco'),
            items: const [
              DropdownMenuItem(value: 'critico', child: Text('Crítico')),
              DropdownMenuItem(value: 'alto', child: Text('Alto')),
              DropdownMenuItem(value: 'moderado', child: Text('Moderado')),
            ],
            onChanged: (v) => setState(() => _risk = v ?? 'alto'),
          ),
        ),
      ],
    );
  }

  Widget _freqAndCoordsRow() {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _freqCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Freq./ano'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            controller: _latCtrl,
            decoration: const InputDecoration(labelText: 'Latitude'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            controller: _lngCtrl,
            decoration: const InputDecoration(labelText: 'Longitude'),
          ),
        ),
      ],
    );
  }

  Widget _buildSpotsList(SrPalette p, List<Map<String, dynamic>> ranked) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Locais Crônicos Cadastrados',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: widget.city,
            decoration: const InputDecoration(labelText: 'Filtrar cidade'),
            items: ['Todas', ...srCities]
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => widget.onCityChanged(v ?? 'Todas'),
          ),
          const SizedBox(height: 10),
          ...ranked.map((s) => _adminSpotTile(p, s)),
        ],
      ),
    );
  }

  Widget _adminSpotTile(SrPalette p, Map<String, dynamic> spot) {
    final id = asDouble(spot['id']).toInt();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SrCardAlt(
        palette: p,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spot['nomeTrecho'] as String? ?? '',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${spot['cidade']} • ${spot['frequenciaAnual'] ?? 0}x/ano',
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _editSpot(spot),
              icon: const Icon(Icons.edit_outlined, size: 19),
            ),
            IconButton(
              onPressed: () => widget.onDeleteSpot(id),
              icon: Icon(Icons.delete_outline, size: 19, color: p.danger),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModerationSection(SrPalette p) {
    return SrCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Moderação de Ocorrências',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ...widget.occurrences.take(8).map((o) => _modTile(p, o)),
        ],
      ),
    );
  }

  Widget _modTile(SrPalette p, Map<String, dynamic> item) {
    final id = asDouble(item['id']).toInt();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SrCardAlt(
        palette: p,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['endereco'] as String? ?? '',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${item['cidade']} • ${item['tipo']} • ${item['status']}',
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => widget.onModerate(id, 'confirmado'),
              icon: Icon(Icons.check, color: p.safe, size: 19),
            ),
            IconButton(
              onPressed: () => widget.onModerate(id, 'liberado'),
              icon: Icon(Icons.done_all, color: p.cyan, size: 19),
            ),
            IconButton(
              onPressed: () => widget.onModerate(id, 'removido'),
              icon: Icon(Icons.delete_outline, color: p.danger, size: 19),
            ),
          ],
        ),
      ),
    );
  }

  void _editSpot(Map<String, dynamic> spot) {
    setState(() {
      _editingId = asDouble(spot['id']).toInt();
      _formCity = spot['cidade'] as String? ?? srCities.first;
      _risk = spot['riscoNivel'] as String? ?? 'alto';
      _nameCtrl.text = spot['nomeTrecho'] as String? ?? '';
      _districtCtrl.text = spot['bairro'] as String? ?? '';
      _freqCtrl.text = '${spot['frequenciaAnual'] ?? 1}';
      _latCtrl.text = '${spot['latitude'] ?? -22.7391}';
      _lngCtrl.text = '${spot['longitude'] ?? -47.3314}';
      _radiusCtrl.text = '${spot['raioMetros'] ?? 140}';
      _causeCtrl.text = spot['causaPrincipal'] as String? ?? '';
    });
  }

  void _resetForm() {
    _nameCtrl.clear();
    _districtCtrl.clear();
    _freqCtrl.text = '1';
    _causeCtrl.clear();
    setState(() => _editingId = null);
  }

  Future<void> _submitSpot() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSaveSpot({
        'cidade': _formCity,
        'nomeTrecho': _nameCtrl.text.trim(),
        'bairro': _districtCtrl.text.trim(),
        'riscoNivel': _risk,
        'frequenciaAnual': int.tryParse(_freqCtrl.text) ?? 1,
        'latitude': double.tryParse(_latCtrl.text.replaceAll(',', '.')) ?? -22.7391,
        'longitude': double.tryParse(_lngCtrl.text.replaceAll(',', '.')) ?? -47.3314,
        'raioMetros': int.tryParse(_radiusCtrl.text) ?? 140,
        'causaPrincipal': _causeCtrl.text.trim(),
        'fonteNoticia': 'Cadastro Painel Web / Defesa Civil',
      }, id: _editingId);
      _resetForm();
      widget.onShowToast('Local salvo e sincronizado com o SafeRoute.');
    } catch (err) {
      widget.onShowToast(err.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
