import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import 'duo_pet_models.dart';

/// Every answer is the whole state after the change.
abstract interface class DuoPetGateway {
  Future<DuoState> load();
  Future<DuoState> invite(String friendId, String name);
  Future<DuoState> respond(String duoId, {required bool accept});
  Future<DuoState> hit();
  Future<DuoState> collectGold();
  Future<DuoState> nudge();
  Future<DuoState> claim(int days);
  Future<DuoState> end();
}

class SupabaseDuoPetGateway implements DuoPetGateway {
  SupabaseDuoPetGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  Future<DuoState> _call(String name, [Map<String, dynamic>? params]) async =>
      DuoState.fromJson(await _client.rpc(name, params: params));

  @override
  Future<DuoState> load() => _call('get_duo_pet');

  @override
  Future<DuoState> invite(String friendId, String name) =>
      _call('invite_duo_pet', {
        'p_friend_id': friendId,
        'p_name': name,
      });

  @override
  Future<DuoState> respond(String duoId, {required bool accept}) =>
      _call('respond_duo_invite', {'p_duo_id': duoId, 'p_accept': accept});

  @override
  Future<DuoState> hit() => _call('hit_duo_egg');

  @override
  Future<DuoState> collectGold() => _call('collect_duo_gold');

  @override
  Future<DuoState> nudge() => _call('nudge_duo_partner');

  @override
  Future<DuoState> claim(int days) =>
      _call('claim_duo_reward', {'p_days': days});

  @override
  Future<DuoState> end() => _call('end_duo_pet');
}

final duoPetGatewayProvider =
    Provider<DuoPetGateway>((_) => SupabaseDuoPetGateway());

final duoPetProvider =
    AsyncNotifierProvider.autoDispose<DuoPetController, DuoState>(
        DuoPetController.new);

class DuoPetController extends AutoDisposeAsyncNotifier<DuoState> {
  DuoPetGateway get _gateway => ref.read(duoPetGatewayProvider);

  @override
  Future<DuoState> build() async {
    if (ref.watch(shopOwnerProvider) == null) {
      throw StateError('Authentication required');
    }
    return ref.watch(duoPetGatewayProvider).load();
  }

  Future<void> _apply(Future<DuoState> change) async =>
      state = AsyncData(await change);

  Future<void> invite(String friendId, String name) =>
      _apply(_gateway.invite(friendId, name));

  Future<void> hit() => _apply(_gateway.hit());

  Future<void> collectGold() async {
    await _apply(_gateway.collectGold());
    unawaited(ref.read(shopProvider.notifier).refresh());
  }

  Future<void> respond(String duoId, {required bool accept}) =>
      _apply(_gateway.respond(duoId, accept: accept));

  Future<void> nudge() => _apply(_gateway.nudge());

  Future<void> claim(int days) async {
    await _apply(_gateway.claim(days));
    unawaited(ref.read(shopProvider.notifier).refresh());
  }

  Future<void> end() => _apply(_gateway.end());
}
