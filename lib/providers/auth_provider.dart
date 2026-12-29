import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';
import '../models/models.dart';
import '../repositories/auth_repository.dart';

enum AuthStatus { loading, signedOut, signedIn, profileMissing }

/// Holds the signed-in user + role. The router in `app.dart` reacts to it.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repo) {
    _authSub = _repo.authStateChanges().listen(
      _onAuthChanged,
      onError: (_) => _set(AuthStatus.signedOut, null),
    );
  }

  final AuthRepository _repo;
  StreamSubscription? _authSub;
  StreamSubscription? _profileSub;
  bool _registering = false;

  AuthStatus _status = AuthStatus.loading;
  AppUser? _user;
  String? _profileError;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  String? get profileError => _profileError;

  void _set(AuthStatus s, AppUser? u) {
    _status = s;
    _user = u;
    notifyListeners();
  }

  void _onAuthChanged(User? supabaseUser) {
    _profileSub?.cancel();
    _profileSub = null;
    _profileError = null;
    if (supabaseUser == null) {
      _set(AuthStatus.signedOut, null);
      return;
    }
    _set(AuthStatus.loading, null);
    _profileSub = _repo
        .watchProfile(supabaseUser.id)
        .listen(
          (profile) {
            if (profile != null) {
              if (!profile.isActive) {
                _profileError = 'disabled';
                _repo.signOut();
                return;
              }
              _set(AuthStatus.signedIn, profile);
            } else if (!_registering) {
              _set(AuthStatus.profileMissing, null);
            }
          },
          onError: (Object e) {
            _profileError = errorText(e);
            _set(AuthStatus.profileMissing, null);
          },
        );
  }

  Future<void> signIn(String email, String password) =>
      _repo.signIn(email, password);

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? supplierName,
    String? storeName,
  }) async {
    _registering = true;
    try {
      return await _repo.register(
        fullName: fullName,
        email: email,
        password: password,
        role: role,
        supplierName: supplierName,
        storeName: storeName,
      );
    } finally {
      _registering = false;
    }
  }

  Future<void> updateProfile({
    required String fullName,
    String? supplierName,
    String? storeName,
  }) async {
    final user = _user;
    if (user == null) throw const AuthException('يرجى تسجيل الدخول مجدداً.');
    await _repo.updateProfile(
      user: user,
      fullName: fullName,
      supplierName: supplierName,
      storeName: storeName,
    );
    _set(
      AuthStatus.signedIn,
      user.copyWith(
        fullName: fullName.trim(),
        supplierName: supplierName?.trim(),
      ),
    );
  }

  Future<void> sendPasswordReset(String email) =>
      _repo.sendPasswordReset(email);

  Future<void> signOut() => _repo.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
