import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/utils/auth_error_message.dart';

void main() {
  test('explains that an existing email should use the login form', () {
    final message = authErrorMessage(
      FirebaseAuthException(code: 'email-already-in-use'),
      registering: true,
    );

    expect(message, contains('já está cadastrado'));
    expect(message, contains('Entre na sua conta'));
  });

  test('does not expose raw Firebase codes for unknown errors', () {
    final message = authErrorMessage(
      FirebaseAuthException(code: 'some-new-firebase-code'),
      registering: false,
    );

    expect(message, 'Não foi possível entrar. Tente novamente.');
    expect(message, isNot(contains('some-new-firebase-code')));
  });
}
