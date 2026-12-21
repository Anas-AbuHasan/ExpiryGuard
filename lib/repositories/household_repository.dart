import 'package:cloud_firestore/cloud_firestore.dart';

class HouseholdItem {
  const HouseholdItem({
    required this.id,
    required this.name,
    required this.expiryDate,
    required this.quantity,
    this.barcode,
  });

  final String id;
  final String name;
  final String expiryDate;
  final int quantity;
  final String? barcode;
}

class HouseholdRepository {
  HouseholdRepository(this.uid);

  final String uid;
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _membership =>
      _db.collection('householdMemberships').doc(uid);

  CollectionReference<Map<String, dynamic>> _items(String code) =>
      _db.collection('households').doc(code).collection('items');

  Stream<String?> watchMembership() => _membership
      .snapshots(includeMetadataChanges: true)
      // The items query checks membership on the server. A local create/join
      // snapshot can arrive before that server-side membership exists.
      .where((doc) => !doc.metadata.hasPendingWrites)
      .map((doc) => doc.data()?['code'] as String?)
      .distinct();

  Future<void> createHousehold() {
    final household = _db.collection('households').doc();
    final batch = _db.batch();
    batch.set(household, {'createdBy': uid});
    batch.set(_membership, {'code': household.id});
    return batch.commit();
  }

  Future<void> join(String code) => _membership.set({'code': code});

  Future<void> leave() => _membership.delete();

  Stream<List<HouseholdItem>> watchItems(String code) => _items(code)
      .orderBy('expiryDate')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final data = doc.data();
          return HouseholdItem(
            id: doc.id,
            name: data['name'] as String,
            expiryDate: data['expiryDate'] as String,
            quantity: data['quantity'] as int,
            barcode: data['barcode'] as String?,
          );
        }).toList(),
      );

  Future<void> saveItem(
    String code, {
    String? id,
    required String name,
    required String expiryDate,
    required int quantity,
    String? barcode,
  }) {
    final data = {
      'name': name,
      'expiryDate': expiryDate,
      'quantity': quantity,
      if (barcode != null) 'barcode': barcode,
    };
    final item = _items(code).doc(id);
    return id == null ? item.set(data) : item.update(data);
  }

  Future<void> deleteItem(String code, String id) =>
      _items(code).doc(id).delete();
}
