import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/sr_components.dart';

/// Tela 1: Login, Cadastro, Acesso Anônimo (RN01) e atalhos de acessibilidade.
class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.palette,
    required this.loading,
    required this.error,
    required this.onLogin,
    required this.onRegister,
    required this.onAnonymous,
    required this.onOpenA11y,
    required this.onOpenAdmin,
  });

  final SrPalette palette;
  final bool loading;
  final String? error;
  final Future<void> Function(String email, String password) onLogin;
  final Future<void> Function(Map<String, dynamic> payload) onRegister;
  final VoidCallback onAnonymous;
  final VoidCallback onOpenA11y;
  final VoidCallback onOpenAdmin;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _loginForm = GlobalKey<FormState>();
  final _regForm = GlobalKey<FormState>();
  final _email = TextEditingController(text: 'motorista@saferoute.com.br');
  final _password = TextEditingController(text: '123456');
  final _regName = TextEditingController();
  final _regEmail = TextEditingController();
  final _regPassword = TextEditingController();

  bool _isRegister = false;
  bool _hidePass = true;
  String _regCargo = 'motorista';
  String _regCity = 'Americana - SP';
  bool _regPcd = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _regName.dispose();
    _regEmail.dispose();
    _regPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroHeader(p),
          const SizedBox(height: 16),
          SrCard(
            palette: p,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTabSwitcher(p),
                if (widget.error != null) ...[
                  const SizedBox(height: 12),
                  _buildErrorBanner(p, widget.error!),
                ],
                const SizedBox(height: 16),
                _isRegister ? _buildRegisterForm(p) : _buildLoginForm(p),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _buildAnonymousCard(p),
          const SizedBox(height: 10),
          _buildFooterLinks(p),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(SrPalette p) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const SrBrandMark(size: 64, iconSize: 34, radius: 16),
        const SizedBox(height: 12),
        const Text(
          'SafeRoute',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          'VIAS SEGURAS & DEFESA CIVIL',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: p.cyan,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Monitoramento colaborativo de alagamentos, enchentes, chuvas e rotas seguras em Americana, SBO, Nova Odessa e Sumaré.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: p.muted),
        ),
      ],
    );
  }

  Widget _buildTabSwitcher(SrPalette p) {
    return SrCardAlt(
      palette: p,
      padding: const EdgeInsets.all(4),
      radius: 12,
      child: Row(
        children: [
          _tabItem(p, 'Entrar', !_isRegister, () {
            setState(() => _isRegister = false);
          }),
          const SizedBox(width: 6),
          _tabItem(p, 'Cadastrar', _isRegister, () {
            setState(() => _isRegister = true);
          }),
        ],
      ),
    );
  }

  Widget _tabItem(
    SrPalette p,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? p.onPrimary : p.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(SrPalette p, String msg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: 0.4)),
      ),
      child: Text(
        msg,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: p.danger,
        ),
      ),
    );
  }

  Widget _buildLoginForm(SrPalette p) {
    return Form(
      key: _loginForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel('E-mail'),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: _inputDeco(p, 'exemplo@saferoute.com.br', Icons.mail),
            validator: (v) =>
                (v == null || !v.contains('@')) ? 'Informe um e-mail válido' : null,
          ),
          const SizedBox(height: 12),
          _fieldLabel('Senha'),
          _buildPasswordField(p),
          const SizedBox(height: 14),
          SrPrimaryButton(
            palette: p,
            label: widget.loading ? 'Entrando...' : 'Entrar no SafeRoute',
            trailingIcon: Icons.arrow_forward,
            onPressed: widget.loading ? null : _submitLogin,
          ),
          const SizedBox(height: 8),
          _buildDemoButton(p),
        ],
      ),
    );
  }

  Widget _buildPasswordField(SrPalette p) {
    return TextFormField(
      controller: _password,
      obscureText: _hidePass,
      decoration: _inputDeco(p, 'Sua senha de acesso', Icons.lock).copyWith(
        suffixIcon: IconButton(
          onPressed: () => setState(() => _hidePass = !_hidePass),
          icon: Icon(
            _hidePass ? Icons.visibility : Icons.visibility_off,
            size: 18,
            color: p.muted,
          ),
        ),
      ),
      validator: (v) =>
          (v == null || v.length < 4) ? 'Mínimo de 4 caracteres' : null,
    );
  }

  Widget _buildDemoButton(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: widget.loading
          ? null
          : () => widget.onLogin('motorista@saferoute.com.br', '123456'),
      child: SrCardAlt(
        palette: p,
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bolt, size: 16, color: p.cyan),
            const SizedBox(width: 6),
            const Flexible(
              child: Text(
                'Entrar Rápido (Motorista Demo • Americana)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegisterForm(SrPalette p) {
    return Form(
      key: _regForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel('Nome completo'),
          TextFormField(
            controller: _regName,
            decoration: const InputDecoration(hintText: 'Seu nome'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Informe seu nome' : null,
          ),
          const SizedBox(height: 10),
          _fieldLabel('E-mail'),
          TextFormField(
            controller: _regEmail,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'seu@email.com'),
            validator: (v) =>
                (v == null || !v.contains('@')) ? 'E-mail inválido' : null,
          ),
          const SizedBox(height: 10),
          _buildRegisterRow(p),
          const SizedBox(height: 10),
          _fieldLabel('Cidade / Região principal'),
          _cityDropdown(),
          const SizedBox(height: 10),
          _buildPcdCheckbox(p),
          const SizedBox(height: 12),
          SrPrimaryButton(
            palette: p,
            label: widget.loading ? 'Criando conta...' : 'Criar Conta Gratuita',
            trailingIcon: Icons.person_add,
            onPressed: widget.loading ? null : _submitRegister,
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterRow(SrPalette p) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel('Senha'),
              TextFormField(
                controller: _regPassword,
                obscureText: true,
                decoration: const InputDecoration(hintText: 'Mín. 4 dígitos'),
                validator: (v) =>
                    (v == null || v.length < 4) ? 'Mín. 4 dígitos' : null,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel('Perfil'),
              DropdownButtonFormField<String>(
                initialValue: _regCargo,
                items: const [
                  DropdownMenuItem(value: 'motorista', child: Text('Motorista')),
                  DropdownMenuItem(
                    value: 'motociclista',
                    child: Text('Motociclista'),
                  ),
                ],
                onChanged: (v) => setState(() => _regCargo = v ?? 'motorista'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cityDropdown() {
    const cities = [
      'Americana - SP',
      "Santa Bárbara d'Oeste - SP",
      'Nova Odessa - SP',
      'Sumaré - SP',
    ];
    return DropdownButtonFormField<String>(
      initialValue: _regCity,
      items: cities
          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
          .toList(),
      onChanged: (v) => setState(() => _regCity = v ?? cities.first),
    );
  }

  Widget _buildPcdCheckbox(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _regPcd = !_regPcd),
      child: SrCardAlt(
        palette: p,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Checkbox(
              value: _regPcd,
              activeColor: p.cyan,
              onChanged: (v) => setState(() => _regPcd = v ?? false),
            ),
            const Expanded(
              child: Text(
                'Ativar modo de Acessibilidade PCD (rotas acessíveis e leitura por voz)',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnonymousCard(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: widget.onAnonymous,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.dangerBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.danger.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.verified_user, size: 22, color: p.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Acesso Rápido Anônimo (Emergência)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.danger,
                    ),
                  ),
                  Text(
                    'Consultar mapa, chuvas e rotas sem login (RN01)',
                    style: TextStyle(fontSize: 11, color: p.danger),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: p.danger),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterLinks(SrPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton.icon(
          onPressed: widget.onOpenA11y,
          icon: Icon(Icons.accessibility_new, size: 16, color: p.muted),
          label: Text(
            'Acessibilidade PCD',
            style: TextStyle(
              fontSize: 12,
              color: p.muted,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: widget.onOpenAdmin,
          icon: Icon(Icons.dashboard, size: 16, color: p.muted),
          label: Text(
            'Painel Web Admin',
            style: TextStyle(
              fontSize: 12,
              color: p.muted,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  InputDecoration _inputDeco(SrPalette p, String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 18, color: p.muted),
    );
  }

  void _submitLogin() {
    if (_loginForm.currentState!.validate()) {
      widget.onLogin(_email.text.trim(), _password.text);
    }
  }

  void _submitRegister() {
    if (_regForm.currentState!.validate()) {
      widget.onRegister({
        'nome': _regName.text.trim(),
        'email': _regEmail.text.trim(),
        'senha': _regPassword.text,
        'cargo': _regCargo,
        'endereco': _regCity,
        'acessibilidadePcd': _regPcd,
      });
    }
  }
}
