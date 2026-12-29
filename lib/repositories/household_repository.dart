import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';
import '../l10n/strings.dart';

class HouseholdItem {
  const HouseholdItem({
    required this.id,
    required this.name,
    required this.productionDate,
    required this.expiryDate,
    required this.quantity,
    this.barcode,
  });

  final String id;
  final String name;
  final String productionDate;
  final String expiryDate;
  final int quantity;
  final String? barcode;
}

class HouseholdRepository {
  HouseholdRepository(this.uid);

  final String uid;
  final SupabaseClient _client = Supabase.instance.client;

  Stream<String?> watchMembership() => _client
      .from('household_memberships')
      .stream(primaryKey: ['user_id'])
      .eq('user_id', uid)
      .map(
        (rows) => rows.isEmpty ? null : rows.first['household_id'] as String?,
      );

  Future<String?> getInviteCode(String householdId) async {
    final response = await _client
        .from('households')
        .select('invite_code')
        .eq('id', householdId)
        .maybeSingle();
    return response == null ? null : response['invite_code'] as String?;
  }

  Future<void> createHousehold() async {
    final existing = await _client
        .from('household_memberships')
        .select('household_id')
        .eq('user_id', uid)
        .maybeSingle();
    if (existing != null) return;

    final household = await _client
        .from('households')
        .insert({'created_by': uid})
        .select('id')
        .single();
    await _client.from('household_memberships').upsert({
      'household_id': household['id'],
      'user_id': uid,
    }, onConflict: 'user_id');
  }

  Future<void> join(String code) async {
    final normalizedCode = code
        .trim()
        .replaceAll('-', '')
        .replaceAll(' ', '')
        .toUpperCase();
    if (normalizedCode.length != 8) {
      throw Exception('رمز دعوة البيت يجب أن يتكون من 8 أحرف.');
    }
    final household = await _client
        .from('households')
        .select('id')
        .eq('invite_code', normalizedCode)
        .maybeSingle();
    if (household == null) throw Exception('رمز البيت غير صالح.');
    await _client.from('household_memberships').upsert({
      'household_id': household['id'],
      'user_id': uid,
    }, onConflict: 'user_id');
  }

  Future<void> leave() async {
    await _client.from('household_memberships').delete().eq('user_id', uid);
  }

  Stream<List<HouseholdItem>> watchItems(String code) => _client
      .from('household_items')
      .stream(primaryKey: ['id'])
      .eq('household_id', code)
      .map(
        (rows) =>
            rows
                .map(
                  (data) => HouseholdItem(
                    id: data['id'] as String,
                    name: data['name'] as String,
                    productionDate:
                        data['production_date'] as String? ??
                        data['expiry_date'] as String,
                    expiryDate: data['expiry_date'] as String,
                    quantity: (data['quantity'] as num).toInt(),
                    barcode: data['barcode'] as String?,
                  ),
                )
                .toList()
              ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate)),
      );

  Future<void> saveItem(
    String code, {
    String? id,
    required String name,
    required String productionDate,
    required String expiryDate,
    required int quantity,
    String? barcode,
  }) async {
    final data = {
      'household_id': code,
      'name': name,
      'production_date': productionDate,
      'expiry_date': expiryDate,
      'quantity': quantity,
      if (barcode != null) 'barcode': barcode,
    };
    if (id == null) {
      await _client.from('household_items').insert(data);
    } else {
      await _client.from('household_items').update(data).eq('id', id);
    }
  }

  Future<void> deleteItem(String code, String id) async {
    await _client.from('household_items').delete().eq('id', id);
  }

  Future<int> consumeItem(String itemId, int quantity) async {
    try {
      final remaining = await _client.rpc(
        'consume_household_item',
        params: {'p_item_id': itemId, 'p_quantity': quantity},
      );
      if (remaining is! int) throw AppException(S.unexpectedError);
      return remaining;
    } on PostgrestException catch (error) {
      if (error.message.contains('ITEM_NOT_FOUND')) {
        throw AppException(S.noResults);
      }
      if (error.message.contains('INSUFFICIENT_STOCK')) {
        throw AppException(S.insufficientStock);
      }
      rethrow;
    }
  }
}
