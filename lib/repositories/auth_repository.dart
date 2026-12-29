import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class InviteCode {
  InviteCode._();
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const length = 8;
  static final _random = Random.secure();

  static String generate() => List.generate(
    length,
    (_) => _alphabet[_random.nextInt(_alphabet.length)],
  ).join();

  static String normalize(String input) =>
      input.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

  static String pretty(String code) => code.length == length
      ? '${code.substring(0, 4)}-${code.substring(4)}'
      : code;
}

class AuthRepository {
  AuthRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<User?> authStateChanges() =>
      _client.auth.onAuthStateChange.map((event) => event.session?.user);

  Stream<AppUser?> watchProfile(String uid) async* {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    yield response == null ? null : AppUser.fromMap(response);
  }

  Future<void> signIn(String email, String password) =>
      _client.auth.signInWithPassword(email: email.trim(), password: password);

  Future<void> signOut() => _client.auth.signOut();

  Future<void> sendPasswordReset(String email) =>
      _client.auth.resetPasswordForEmail(email.trim());

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? supplierName,
    String? storeName,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'role': role,
        'supplier_name': (supplierName ?? '').trim(),
        'store_name': (storeName ?? '').trim(),
      },
    );
    final user = response.user;
    if (user == null) throw const AuthException('تعذّر إنشاء الحساب.');
    return response.session == null;
  }

  Future<void> updateProfile({
    required AppUser user,
    required String fullName,
    String? supplierName,
    String? storeName,
  }) async {
    await _client.rpc(
      'update_my_profile',
      params: {
        'p_full_name': fullName.trim(),
        'p_supplier_name': supplierName?.trim(),
        'p_store_name': storeName?.trim(),
      },
    );
  }
}
