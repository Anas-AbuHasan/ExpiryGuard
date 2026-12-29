import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../services/expiry_service.dart';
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

  Future<ProductBatch> add({
    required AppUser supplier,
    required SupplierStoreLink store,
    required ProductInput input,
    String? batchId,
  }) async {
    _validate(input);
    if (store.supplierId != supplier.uid || !store.isActive) {
      throw AppException(S.notConnectedToStore);
    }
    final savedBatchId = await _client.rpc(
      'add_product_batch',
      params: {
        'p_batch_id': batchId ?? newBatchId(),
        'p_product_name': input.productName.trim(),
        'p_production_date': input.productionDate,
        'p_expiry_date': input.expiryDate,
        'p_quantity': input.quantity,
        'p_barcode': input.barcode,
        'p_store_id': store.storeId,
      },
    );
    if (savedBatchId is! String || savedBatchId.isEmpty) {
      throw AppException(S.unexpectedError);
    }
    final row = await _client
        .from('product_batches')
        .select()
        .eq('batch_id', savedBatchId)
        .single();
    return ProductBatch.fromMap(row);
  }

  Future<String?> findProductNameByBarcode({
    required String storeId,
    required String barcode,
  }) async {
    final normalizedBarcode = barcode.trim();
    if (normalizedBarcode.isEmpty) return null;
    final row = await _client
        .from('product_batches')
        .select('product_name')
        .eq('store_id', storeId)
        .eq('barcode', normalizedBarcode)
        .gt('quantity', 0)
        .gte('expiry_date', IsoDate.format(ExpiryService.businessToday()))
        .order('expiry_date')
        .limit(1)
        .maybeSingle();
    return row?['product_name'] as String?;
  }

  Future<void> consumeStoreCart(List<Map<String, Object>> items) async {
    try {
      await _client.rpc('consume_store_cart', params: {'p_items': items});
    } on PostgrestException catch (error) {
      if (error.message.contains('BARCODE_NOT_FOUND')) {
        throw AppException(S.barcodeNotFound);
      }
      if (error.message.contains('INSUFFICIENT_STOCK')) {
        throw AppException(S.insufficientStock);
      }
      if (error.message.contains('INVALID_CASHIER_CART')) {
        throw AppException(S.invalidCashierCart);
      }
      rethrow;
    }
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
      'barcode': input.barcode,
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

  Future<void> attachImage(String batchId, String imagePath) => _client
      .from('product_batches')
      .update({'image_url': imagePath})
      .eq('batch_id', batchId);

  Future<void> beginDelete(String batchId) => _client
      .from('product_batches')
      .update({'deleting': true})
      .eq('batch_id', batchId);

  Future<void> delete(String batchId) =>
      _client.from('product_batches').delete().eq('batch_id', batchId);
}
