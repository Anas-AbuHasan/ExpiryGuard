import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../services/product_validator.dart';

class ProductRepository {
  ProductRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<List<ProductBatch>> watchForSupplier(String supplierId) => _client
      .from('product_batches')
      .stream(primaryKey: ['batch_id'])
      .eq('supplier_id', supplierId)
      .map(_toBatches);

  Stream<List<ProductBatch>> watchForStore(
    String storeId, {
    void Function(List<ProductBatch>)? onServerBatches,
  }) => _client
      .from('product_batches')
      .stream(primaryKey: ['batch_id'])
      .eq('store_id', storeId)
      .map((rows) {
        final batches = _toBatches(rows);
        onServerBatches?.call(batches);
        return batches;
      });

  List<ProductBatch> _toBatches(List<Map<String, dynamic>> rows) =>
      rows.map((row) => ProductBatch.fromMap(row)).toList();

  void _validate(ProductInput i) {
    final error =
        ProductValidator.name(i.productName) ??
        ProductValidator.dates(i.productionDate, i.expiryDate) ??
        (i.quantity > 0 ? null : S.quantityMustBePositive);
    if (error != null) throw AppException(error);
  }

  String newBatchId() {
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$suffix';
  }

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
    await _client.from('product_batches').insert({
      if (batchId != null) 'batch_id': batchId,
      'product_name': input.productName.trim(),
      'production_date': input.productionDate,
      'expiry_date': input.expiryDate,
      'quantity': input.quantity,
      'supplier_id': supplier.uid,
      'supplier_name': supplier.fullName,
      'store_id': store.storeId,
      'store_name': store.storeName,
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
      'product_name': input.productName.trim(),
      'production_date': input.productionDate,
      'expiry_date': input.expiryDate,
      'quantity': input.quantity,
      'store_id': store.storeId,
      'store_name': store.storeName,
    };
    if (imagePath != null) data['image_url'] = imagePath;
    if (clearImage) data['image_url'] = null;
    await _client
        .from('product_batches')
        .update(data)
        .eq('batch_id', batch.batchId);
  }

  Future<void> attachImage(String batchId, String imagePath) =>
      _client
          .from('product_batches')
          .update({'image_url': imagePath})
          .eq('batch_id', batchId);

  Future<void> beginDelete(String batchId) =>
      _client
          .from('product_batches')
          .update({'deleting': true})
          .eq('batch_id', batchId);

  Future<void> delete(String batchId) =>
      _client.from('product_batches').delete().eq('batch_id', batchId);
}
