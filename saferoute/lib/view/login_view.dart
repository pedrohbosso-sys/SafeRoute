import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../controller/app_controller.dart';
import '../theme/sr_theme.dart';
import '../utils/auth_error_message.dart';
import 'sr_modals.dart';
import 'widgets.dart';

/// Tela 1: Login, Cadastro e Acesso Rápido Anônimo (RN01).
class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    required this.controller,
    required this.palette,
    required this.onEnter,
  });

  final AppController controller;
  final SrPalette palette;
  final VoidCallback onEnter;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController(text: 'motorista@saferoute.com.br');
  final _password = TextEditingController(text: '123456');
  bool _register = false;
  bool _hidden = true;
  bool _loading = false;
  bool _showLoginAction = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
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
          _buildHero(p),
          const SizedBox(height: 16),
          SrCard(
            palette: p,
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTabSwitcher(p),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    _buildErrorBanner(p, _error!),
                  ],
                  const SizedBox(height: 16),
                  ..._buildFormFields(p),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _buildAnonymousButton(p),
          const SizedBox(height: 8),
          _buildA11yLink(p),
        ],
      ),
    );
  }

  Widget _buildHero(SrPalette p) {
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
          _tabBtn(
            p,
            'Entrar',
            !_register,
            () => setState(() {
              _register = false;
              _error = null;
              _showLoginAction = false;
            }),
          ),
          const SizedBox(width: 6),
          _tabBtn(
            p,
            'Cadastrar',
            _register,
            () => setState(() {
              _register = true;
              _error = null;
              _showLoginAction = false;
            }),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(SrPalette p, String label, bool active, VoidCallback onTap) {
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

  Widget _buildErrorBanner(SrPalette p, String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.danger,
            ),
          ),
          if (_showLoginAction)
            TextButton(
              onPressed: () => setState(() {
                _register = false;
                _error = null;
                _showLoginAction = false;
              }),
              style: TextButton.styleFrom(
                foregroundColor: p.danger,
                padding: const EdgeInsets.only(top: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                alignment: Alignment.centerLeft,
              ),
              child: const Text('Ir para Entrar'),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildFormFields(SrPalette p) {
    return [
      if (_register) ...[
        _label('Nome completo'),
        TextFormField(
          controller: _name,
          decoration: const InputDecoration(
            hintText: 'Seu nome',
            prefixIcon: Icon(Icons.person_outline, size: 18),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Informe seu nome' : null,
        ),
        const SizedBox(height: 12),
      ],
      _label('E-mail'),
      TextFormField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          hintText: 'exemplo@saferoute.com.br',
          prefixIcon: Icon(Icons.mail_outline, size: 18),
        ),
        validator: (v) =>
            (v == null || !v.contains('@')) ? 'Informe um e-mail válido' : null,
      ),
      const SizedBox(height: 12),
      _label('Senha'),
      _passwordField(p),
      if (!_register) _forgotButton(),
      const SizedBox(height: 12),
      SrPrimaryButton(
        palette: p,
        label: _loading
            ? 'Aguarde...'
            : (_register ? 'Criar Conta Gratuita' : 'Entrar no SafeRoute'),
        trailingIcon: _register ? Icons.person_add : Icons.arrow_forward,
        onPressed: _loading ? null : _submit,
      ),
    ];
  }

  Widget _passwordField(SrPalette p) {
    return TextFormField(
      controller: _password,
      obscureText: _hidden,
      decoration: InputDecoration(
        hintText: 'Sua senha de acesso',
        prefixIcon: const Icon(Icons.lock_outline, size: 18),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: Icon(
            _hidden ? Icons.visibility : Icons.visibility_off,
            size: 18,
            color: p.muted,
          ),
        ),
      ),
      validator: (v) =>
          (v == null || v.length < 6) ? 'Use pelo menos 6 caracteres' : null,
    );
  }

  Widget _forgotButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: _resetPassword,
        child: const Text('Esqueceu a senha?', style: TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _buildAnonymousButton(SrPalette p) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: widget.onEnter,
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

  Widget _buildA11yLink(SrPalette p) {
    return Center(
      child: TextButton.icon(
        onPressed: () => showSrA11yModal(
          context: context,
          controller: widget.controller,
          palette: p,
          onSpeakSummary: () =>
              message(context, 'Acesse o mapa para ouvir o resumo de alertas.'),
        ),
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
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  Future<void> _resetPassword() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Informe seu e-mail primeiro.');
      return;
    }
    try {
      await widget.controller.resetPassword(_email.text.trim());
      if (mounted) {
        message(context, 'Verifique seu e-mail para recuperar a senha.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = authErrorMessage(e, registering: false));
      }
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_register) {
        final warning = await widget.controller.signUp(
          _name.text.trim(),
          _email.text.trim(),
          _password.text,
        );
        if (!mounted) return;
        if (warning != null) message(context, warning);
        if (widget.controller.authenticated) {
          widget.onEnter();
        } else {
          message(context, 'Conta criada. Confirme seu e-mail para entrar.');
        }
      } else {
        await widget.controller.signIn(_email.text.trim(), _password.text);
        if (mounted) widget.onEnter();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorMessage(e, registering: _register);
          _showLoginAction =
              e is FirebaseAuthException && e.code == 'email-already-in-use';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
