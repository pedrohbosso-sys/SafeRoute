import 'package:firebase_auth/firebase_auth.dart';

String authErrorMessage(Object error, {required bool registering}) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' =>
        'Este e-mail já está cadastrado. Entre na sua conta ou use outro e-mail.',
      'invalid-email' => 'O formato do e-mail é inválido.',
      'weak-password' => 'A senha é muito fraca. Use pelo menos 6 caracteres.',
      'operation-not-allowed' =>
        'O cadastro por e-mail está desativado. Ative E-mail/senha nas configurações do Firebase Authentication.',
      'too-many-requests' =>
        'Muitas tentativas. Aguarde um pouco e tente novamente.',
      'network-request-failed' =>
        'Falha de conexão. Verifique sua internet e tente novamente.',
      'user-not-found' =>
        'Não encontramos uma conta com este e-mail. Confira o endereço ou cadastre-se.',
      'wrong-password' || 'invalid-credential' =>
        'E-mail ou senha incorretos. Confira seus dados ou recupere sua senha.',
      'user-disabled' =>
        'Esta conta foi desativada. Entre em contato com o suporte.',
      _ =>
        registering
            ? 'Não foi possível criar sua conta. Tente novamente.'
            : 'Não foi possível entrar. Tente novamente.',
    };
  }

  if (error is StateError) {
    return error.message;
  }

  return registering
      ? 'Não foi possível criar sua conta. Tente novamente.'
      : 'Não foi possível entrar. Tente novamente.';
}
