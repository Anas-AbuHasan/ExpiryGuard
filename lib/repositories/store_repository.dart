import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/app_exception.dart';
import '../core/constants.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import 'auth_repository.dart';

/// Stores, invitation codes and the supplier <-> store relationship.
class StoreRepository {
  StoreRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<StoreProfile?> watchStore(String storeId) =>
      _db.collection(Collections.stores).doc(storeId).snapshots().map((s) {
        final data = s.data();
        return data == null ? null : StoreProfile.fromMap(data);
      });

  /// Suppliers connected to a store.
  Stream<List<SupplierStoreLink>> watchLinksForStore(String storeId) => _db
      .collection(Collections.supplierStores)
      .where('storeId', isEqualTo: storeId)
      .snapshots()
      .map(_toLinks);

  /// Stores connected to a supplier.
  Stream<List<SupplierStoreLink>> watchLinksForSupplier(String supplierId) =>
      _db
          .collection(Collections.supplierStores)
          .where('supplierId', isEqualTo: supplierId)
          .snapshots()
          .map(_toLinks);

  List<SupplierStoreLink> _toLinks(QuerySnapshot<Map<String, dynamic>> snap) {
    final links = snap.docs
        .map((d) => SupplierStoreLink.fromMap(d.data()))
        .toList();
    links.sort((a, b) => a.storeName.compareTo(b.storeName));
    return links;
  }

  /// Replaces the store's invitation code with a new random one.
  /// Existing supplier connections are kept.
  Future<void> regenerateInviteCode(StoreProfile store) async {
    String code = '';
    for (var i = 0; i < 5; i++) {
      final candidate = InviteCode.generate();
      final existing = await _db
          .collection(Collections.storeInvites)
          .doc(candidate)
          .get();
      if (!existing.exists) {
        code = candidate;
        break;
      }
    }
    if (code.isEmpty) throw AppException(S.unexpectedError);

    final batch = _db.batch();
    batch.delete(
      _db.collection(Collections.storeInvites).doc(store.invitationCode),
    );
    batch.set(_db.collection(Collections.storeInvites).doc(code), {
      'storeId': store.storeId,
      'storeName': store.storeName,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection(Collections.stores).doc(store.storeId), {
      'invitationCode': code,
    });
    await batch.commit();
  }

  /// Connects [supplier] to the store that owns [rawCode].
  /// Throws [AppException] for invalid codes or duplicate connections.
  Future<SupplierStoreLink> connectToStore({
    required AppUser supplier,
    required String rawCode,
  }) async {
    final code = InviteCode.normalize(rawCode);
    if (code.length != InviteCode.length) throw AppException(S.invalidCode);

    final inviteSnap = await _db
        .collection(Collections.storeInvites)
        .doc(code)
        .get();
    final invite = inviteSnap.data();
    if (invite == null || invite['active'] != true) {
      throw AppException(S.invalidCode);
    }
    final storeId = invite['storeId'] as String;
    final storeName = invite['storeName'] as String;

    final linkRef = _db
        .collection(Collections.supplierStores)
        .doc(supplierStoreLinkId(supplier.uid, storeId));
    final existing = await linkRef.get();
    if (existing.exists) throw AppException(S.alreadyConnected);

    await linkRef.set({
      'supplierId': supplier.uid,
      'supplierName': supplier.fullName,
      'supplierEmail': supplier.email,
      'storeId': storeId,
      'storeName': storeName,
      'inviteCode': code,
      'status': 'active',
      'linkedAt': FieldValue.serverTimestamp(),
    });
    return SupplierStoreLink(
      supplierId: supplier.uid,
      supplierName: supplier.fullName,
      supplierEmail: supplier.email,
      storeId: storeId,
      storeName: storeName,
      status: 'active',
    );
  }
}
