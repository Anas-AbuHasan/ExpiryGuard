import 'package:firebase_auth/firebase_auth.dart';

import '../l10n/strings.dart';

/// An error whose message is safe and meaningful to show to the user.
class AppException implements Exception {
  AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Converts any thrown object into a short Arabic message for the UI.
String errorText(Object error) {
  if (error is AppException) return error.message;
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'user-not-found':
        return S.errUserNotFound;
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return S.errWrongPassword;
      case 'invalid-email':
        return S.invalidEmail;
      case 'email-already-in-use':
        return S.errEmailInUse;
      case 'weak-password':
        return S.errWeakPassword;
      case 'network-request-failed':
        return S.errNetwork;
      case 'too-many-requests':
        return S.errTooMany;
      case 'user-disabled':
        return S.accountDisabled;
    }
    return S.unexpectedError;
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return S.errPermission;
      case 'unavailable':
      case 'network-request-failed':
        return S.errNetwork;
    }
  }
  return S.unexpectedError;
}
