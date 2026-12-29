import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import 'auth_repository.dart';

class StoreRepository {
  StoreRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<StoreProfile?> watchStore(String storeId) => _client
      .from('stores')
      .stream(primaryKey: ['store_id'])
      .eq('store_id', storeId)
      .map((rows) => rows.isEmpty ? null : StoreProfile.fromMap(rows.first));

  Stream<List<SupplierStoreLink>> watchLinksForStore(String storeId) => _client
      .from('supplier_stores')
      .stream(primaryKey: ['link_id'])
      .eq('store_id', storeId)
      .map(_toLinks);

  Stream<List<SupplierStoreLink>> watchLinksForSupplier(String supplierId) =>
      _client
          .from('supplier_stores')
          .stream(primaryKey: ['link_id'])
          .eq('supplier_id', supplierId)
          .map(_toLinks);

  List<SupplierStoreLink> _toLinks(List<Map<String, dynamic>> rows) {
    final links = rows
        .map(
          (row) => SupplierStoreLink.fromMap({
            'supplierId': row['supplier_id'],
            'supplierName': row['supplier_name'],
            'supplierEmail': row['supplier_email'],
            'storeId': row['store_id'],
            'storeName': row['store_name'],
            'status': row['status'],
            'linkedAt': row['linked_at'],
          }),
        )
        .toList();
    links.sort((a, b) => a.storeName.compareTo(b.storeName));
    return links;
  }

  Future<void> regenerateInviteCode(StoreProfile store) async {
    String code = '';
    for (var i = 0; i < 5; i++) {
      final candidate = InviteCode.generate();
      final existing = await _client
          .from('stores')
          .select('store_id')
          .eq('invitation_code', candidate)
          .maybeSingle();
      if (existing == null) {
        code = candidate;
        break;
      }
    }
    if (code.isEmpty) throw AppException(S.unexpectedError);
    await _client
        .from('stores')
        .update({'invitation_code': code})
        .eq('store_id', store.storeId);

    await _client.from('store_invites').delete().eq('store_id', store.storeId);
    await _client.from('store_invites').insert({
      'code': code,
      'store_id': store.storeId,
      'store_name': store.storeName,
      'active': true,
    });
  }

  Future<SupplierStoreLink> connectToStore({
    required AppUser supplier,
    required String rawCode,
  }) async {
    final code = InviteCode.normalize(rawCode);
    if (code.length != InviteCode.length) throw AppException(S.invalidCode);

    final invite = await _client
        .from('store_invites')
        .select()
        .eq('code', code)
        .eq('active', true)
        .maybeSingle();
    if (invite == null) throw AppException(S.invalidCode);

    final existing = await _client
        .from('supplier_stores')
        .select('link_id')
        .eq('supplier_id', supplier.uid)
        .eq('store_id', invite['store_id'])
        .maybeSingle();
    if (existing != null) throw AppException(S.alreadyConnected);

    await _client.from('supplier_stores').insert({
      'link_id': '${supplier.uid}_${invite['store_id']}',
      'supplier_id': supplier.uid,
      'supplier_name': supplier.supplierName.isEmpty
          ? supplier.fullName
          : supplier.supplierName,
      'supplier_email': supplier.email,
      'store_id': invite['store_id'],
      'store_name': invite['store_name'],
      'invite_code': code,
      'status': 'active',
    });
    return SupplierStoreLink(
      supplierId: supplier.uid,
      supplierName: supplier.supplierName.isEmpty
          ? supplier.fullName
          : supplier.supplierName,
      supplierEmail: supplier.email,
      storeId: invite['store_id'] as String,
      storeName: invite['store_name'] as String,
      status: 'active',
    );
  }
}
