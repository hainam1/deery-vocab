import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../domain/shop_models.dart';

/// Every write is an atomic server RPC; the client never edits coins or items.
abstract interface class ShopGateway {
  Future<ShopState> load(String ownerId);
  Future<ShopState> purchase(
    String ownerId,
    ShopItem item, {
    required String operationId,
    int quantity = 1,
  });
  Future<ShopState> equip(String ownerId, ShopItem item, bool equipped);
  Future<List<CoinEvent>> history(String ownerId);
}

class SupabaseShopGateway implements ShopGateway {
  SupabaseShopGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  @override
  Future<ShopState> load(String ownerId) async => ShopState.fromJson(
        await _client.rpc('get_shop_state'),
        ownerId: ownerId,
      );

  @override
  Future<ShopState> purchase(
    String ownerId,
    ShopItem item, {
    required String operationId,
    int quantity = 1,
  }) async =>
      ShopState.fromJson(
        await _client.rpc('purchase_shop_item', params: {
          'p_operation_id': operationId,
          'p_item_id': item.id,
          'p_expected_price': item.price,
          'p_quantity': quantity,
        }),
        ownerId: ownerId,
      );

  @override
  Future<ShopState> equip(String ownerId, ShopItem item, bool equipped) async =>
      ShopState.fromJson(
        await _client.rpc('equip_shop_item', params: {
          'p_item_id': item.id,
          'p_equipped': equipped,
        }),
        ownerId: ownerId,
      );

  @override
  Future<List<CoinEvent>> history(String ownerId) async {
    final rows = await _client
        .from('coin_ledger')
        .select('id, amount, balance_after, description, created_at')
        .eq('user_id', ownerId)
        .order('seq', ascending: false)
        .limit(50);
    return rows.map(CoinEvent.fromJson).toList(growable: false);
  }
}
