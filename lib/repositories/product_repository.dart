import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/app_exception.dart';
import '../core/constants.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../services/product_validator.dart';

/// Product batches. Every query is filtered by `supplierId` or `storeId`.
class ProductRepository {
  ProductRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(Collections.productBatches);

  List<ProductBatch> _toBatches(QuerySnapshot<Map<String, dynamic>> snap) =>
      snap.docs.map((d) => ProductBatch.fromMap(d.data())).toList();

  /// Batches registered by one supplier (sorted client-side so that no
  /// composite index is required).
  Stream<List<ProductBatch>> watchForSupplier(String supplierId) => _col
      .where('supplierId', isEqualTo: supplierId)
      .snapshots()
      .map(_toBatches);

  /// ALL batches of a store, from every connected supplier.
  Stream<List<ProductBatch>> watchForStore(
    String storeId, {
    void Function(List<ProductBatch>)? onServerBatches,
  }) => _col
      .where('storeId', isEqualTo: storeId)
      .snapshots(includeMetadataChanges: onServerBatches != null)
      .map((snapshot) {
        final batches = _toBatches(snapshot);
        if (!snapshot.metadata.isFromCache &&
            !snapshot.metadata.hasPendingWrites) {
          onServerBatches?.call(batches);
        }
        return batches;
      });

  void _validate(ProductInput i) {
    final error =
        ProductValidator.name(i.productName) ??
        ProductValidator.dates(i.productionDate, i.expiryDate) ??
        (i.quantity > 0 ? null : S.quantityMustBePositive);
    if (error != null) throw AppException(error);
  }

  String newBatchId() => _col.doc().id;

  /// Always creates a NEW document – batches are never merged.
  Future<void> add({
    required AppUser supplier,
    required SupplierStoreLink store,
    required ProductInput input,
    String? batchId,
  }) async {
    _validate(input);
    if (store.supplierId != supplier.uid || !store.isActive) {
      throw AppException(S.notConnectedToStore);
    }
    final ref = _col.doc(batchId);
    await ref.set({
      'batchId': ref.id,
      'productName': input.productName.trim(),
      'productionDate': input.productionDate,
      'expiryDate': input.expiryDate,
      'quantity': input.quantity,
      'supplierId': supplier.uid,
      'supplierName': supplier.fullName,
      'storeId': store.storeId,
      'storeName': store.storeName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update({
    required ProductBatch batch,
    required SupplierStoreLink store,
    required ProductInput input,
    String? imagePath,
    bool clearImage = false,
  }) async {
    _validate(input);
    if (store.supplierId != batch.supplierId || !store.isActive) {
      throw AppException(S.notConnectedToStore);
    }
    final data = <String, dynamic>{
      'productName': input.productName.trim(),
      'productionDate': input.productionDate,
      'expiryDate': input.expiryDate,
      'quantity': input.quantity,
      'storeId': store.storeId,
      'storeName': store.storeName,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (imagePath != null || clearImage) {
      data['imageUrl'] = FieldValue.delete();
      data['imagePath'] = imagePath ?? FieldValue.delete();
    }
    await _col.doc(batch.batchId).update(data);
  }

  Future<void> attachImage(String batchId, String imagePath) =>
      _col.doc(batchId).update({'imagePath': imagePath});

  Future<void> beginDelete(String batchId) =>
      _col.doc(batchId).update({'deleting': true});

  Future<void> delete(String batchId) => _col.doc(batchId).delete();
}
