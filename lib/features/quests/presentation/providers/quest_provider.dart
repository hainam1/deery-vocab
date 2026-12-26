import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/server_error_message.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../data/quest_gateway.dart';
import '../../domain/quest_models.dart';

final questGatewayProvider =
    Provider<QuestGateway>((_) => SupabaseQuestGateway());

final questProvider =
    AsyncNotifierProvider<QuestController, QuestBoard>(QuestController.new);

class QuestController extends AsyncNotifier<QuestBoard> {
  @override
  Future<QuestBoard> build() async {
    final owner = ref.watch(shopOwnerProvider);
    if (owner == null) throw StateError('Authentication required');
    return ref.watch(questGatewayProvider).load(owner);
  }

  Future<void> refresh() async {
    final owner = ref.read(shopOwnerProvider);
    if (owner == null) return;
    final next = await AsyncValue.guard(
        () => ref.read(questGatewayProvider).load(owner));
    if (ref.read(shopOwnerProvider) != owner) return;
    // Keep the last confirmed board on screen when a refresh fails.
    if (next.hasValue || !state.hasValue) state = next;
  }

  Future<void> claim(Quest quest) async {
    final owner = ref.read(shopOwnerProvider);
    if (owner == null) throw StateError('Authentication required');
    try {
      final next = await ref.read(questGatewayProvider).claim(owner, quest);
      if (ref.read(shopOwnerProvider) != owner) return;
      state = AsyncData(next);
      // The reward changed the wallet or the wardrobe.
      unawaited(ref.read(shopProvider.notifier).refresh());
    } catch (error) {
      if (isServerRejection(error)) await refresh();
      rethrow;
    }
  }
}
