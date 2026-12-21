import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants.dart';
import '../models/models.dart';

/// Random, hard-to-guess store invitation codes.
class InviteCode {
  InviteCode._();

  // No 0/O/1/I so codes are easy to read and type.
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const length = 8;
  static final _random = Random.secure();

  static String generate() => List.generate(
    length,
    (_) => _alphabet[_random.nextInt(_alphabet.length)],
  ).join();

  /// Cleans user input: strips spaces/dashes and upper-cases.
  static String normalize(String input) =>
      input.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

  /// `ABCD-EFGH` for display only.
  static String pretty(String code) => code.length == length
      ? '${code.substring(0, 4)}-${code.substring(4)}'
      : code;
}

/// Authentication + creation of the profile documents.
class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Emits the profile; a "missing" result is only reported once the
  /// server confirmed it (not from an empty local cache).
  Stream<AppUser?> watchProfile(String uid) => _db
      .collection(Collections.users)
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .where(
        (s) =>
            !s.metadata.hasPendingWrites &&
            (s.exists || !s.metadata.isFromCache),
      )
      .map((s) {
        final data = s.data();
        return data == null ? null : AppUser.fromMap(data);
      });

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Creates the Auth account, then the profile documents in ONE batch:
  /// `users/{uid}`, and for stores also `stores/{uid}` + `storeInvites/{code}`.
  /// If the profile write fails the new Auth account is removed again so
  /// the user can simply retry.
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? storeName,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    try {
      final batch = _db.batch();
      batch.set(_db.collection(Collections.users).doc(user.uid), {
        'uid': user.uid,
        'fullName': fullName.trim(),
        'email': user.email,
        'role': role,
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': true,
      });

      if (role == Roles.store) {
        final name = (storeName ?? '').trim();
        // Rules reject a collision with an existing invite in this batch.
        final code = InviteCode.generate();
        // storeId == owner uid (one store per owner in the MVP).
        batch.set(_db.collection(Collections.stores).doc(user.uid), {
          'storeId': user.uid,
          'storeName': name,
          'ownerId': user.uid,
          'invitationCode': code,
          'createdAt': FieldValue.serverTimestamp(),
          'isActive': true,
        });
        batch.set(_db.collection(Collections.storeInvites).doc(code), {
          'storeId': user.uid,
          'storeName': name,
          'active': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      try {
        await user.delete();
      } catch (_) {
        await _auth.signOut();
      }
      rethrow;
    }
  }
}
