import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/server_error_message.dart';
import '../../../../core/utils/random_uuid.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/shop_gateway.dart';
import '../../domain/shop_models.dart';

final shopGatewayProvider = Provider<ShopGateway>((_) => SupabaseShopGateway());

final shopOwnerProvider = Provider<String?>(
  (ref) => ref.watch(
    authProvider.select((session) => session.asData?.value?.user.id),
  ),
);

final shopProvider =
    AsyncNotifierProvider<ShopController, ShopState>(ShopController.new);

final coinHistoryProvider = FutureProvider.autoDispose<List<CoinEvent>>((ref) {
  final owner = ref.watch(shopOwnerProvider);
  if (owner == null) throw StateError('Authentication required');
  ref.watch(shopProvider.select((shop) => shop.valueOrNull?.balance));
  return ref.watch(shopGatewayProvider).history(owner);
});

/// The equipped look, always drawable even before the server answers.
final petLoadoutProvider = Provider<Map<String, String>>(
  (ref) => ref.watch(
    shopProvider.select((shop) => shop.valueOrNull?.loadout ?? defaultLoadout),
  ),
);

class ShopController extends AsyncNotifier<ShopState> {
  /// Reused after a lost response so one tap can never charge twice.
  final _pendingOperations = <String, String>{};

  @override
  Future<ShopState> build() async {
    final owner = ref.watch(shopOwnerProvider);
    _pendingOperations.clear();
    if (owner == null) throw StateError('Authentication required');
    return ref.watch(shopGatewayProvider).load(owner);
  }

  Future<void> refresh() async {
    final owner = ref.read(shopOwnerProvider);
    if (owner == null) return;
    final next =
        await AsyncValue.guard(() => ref.read(shopGatewayProvider).load(owner));
    if (ref.read(shopOwnerProvider) != owner) return;
    // Keep the last confirmed shop on screen when a refresh fails.
    if (next.hasValue || !state.hasValue) state = next;
  }

  Future<void> purchase(ShopItem item, {int quantity = 1}) async {
    final owner = _requireOwner();
    final key = '${item.id}:$quantity:${item.price}';
    final operationId = _pendingOperations.putIfAbsent(key, createRandomUuidV4);
    try {
      final next = await ref.read(shopGatewayProvider).purchase(
            owner,
            item,
            operationId: operationId,
            quantity: quantity,
          );
      _pendingOperations.remove(key);
      _publish(owner, next);
    } catch (error) {
      if (isServerRejection(error)) {
        _pendingOperations.remove(key);
        await refresh();
      }
      rethrow;
    }
  }

  Future<void> equip(ShopItem item, {required bool equipped}) async {
    final owner = _requireOwner();
    _publish(
      owner,
      await ref.read(shopGatewayProvider).equip(owner, item, equipped),
    );
  }

  String _requireOwner() =>
      ref.read(shopOwnerProvider) ??
      (throw StateError('Authentication required'));

  void _publish(String owner, ShopState next) {
    if (ref.read(shopOwnerProvider) == owner) state = AsyncData(next);
  }
}
