import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../domain/arena_models.dart';

/// Questions, timing, grading and coins are all decided by these RPCs.
abstract interface class ArenaGateway {
  Future<List<ArenaMatch>> matches();
  Future<ArenaMatch> match(String matchId);
  Future<ArenaMatch> create({
    required String operationId,
    String? friendId,
    int bet = 0,
  });
  Future<ArenaMatch> respond(String matchId, {required bool accept});
  Future<ArenaMatch> cancel(String matchId);

  /// Null when every question is answered.
  Future<ArenaTurn?> nextTurn(String matchId);
  Future<ArenaTurn> useSkill(String matchId, int position, String skill);
  Future<ArenaVerdict> answer(String matchId, int position, int? choice);

  /// Fires when any match this user can see changes, and after reconnecting.
  Stream<void> changes();
}

class SupabaseArenaGateway implements ArenaGateway {
  SupabaseArenaGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  @override
  Future<List<ArenaMatch>> matches() async {
    final rows = await _client.rpc('list_arena_matches');
    if (rows is! List) throw const FormatException('Invalid arena list');
    return rows.map(ArenaMatch.fromJson).toList(growable: false);
  }

  @override
  Future<ArenaMatch> match(String matchId) async => ArenaMatch.fromJson(
        await _client.rpc('get_arena_match', params: {'p_match_id': matchId}),
      );

  @override
  Future<ArenaMatch> create({
    required String operationId,
    String? friendId,
    int bet = 0,
  }) async =>
      ArenaMatch.fromJson(
        await _client.rpc('create_arena_match', params: {
          'p_operation_id': operationId,
          'p_guest_id': friendId,
          'p_bet': bet,
        }),
      );

  @override
  Future<ArenaMatch> respond(String matchId, {required bool accept}) async =>
      ArenaMatch.fromJson(
        await _client.rpc('respond_arena_match', params: {
          'p_match_id': matchId,
          'p_accept': accept,
        }),
      );

  @override
  Future<ArenaMatch> cancel(String matchId) async => ArenaMatch.fromJson(
        await _client
            .rpc('cancel_arena_match', params: {'p_match_id': matchId}),
      );

  @override
  Future<ArenaTurn?> nextTurn(String matchId) async {
    final row = await _client
        .rpc('next_arena_question', params: {'p_match_id': matchId});
    return row == null ? null : ArenaTurn.fromJson(row);
  }

  @override
  Future<ArenaTurn> useSkill(
    String matchId,
    int position,
    String skill,
  ) async =>
      ArenaTurn.fromJson(
        await _client.rpc('use_arena_skill', params: {
          'p_match_id': matchId,
          'p_position': position,
          'p_skill': skill,
        }),
      );

  @override
  Future<ArenaVerdict> answer(
    String matchId,
    int position,
    int? choice,
  ) async =>
      ArenaVerdict.fromJson(
        await _client.rpc('answer_arena_question', params: {
          'p_match_id': matchId,
          'p_position': position,
          'p_choice': choice,
        }),
      );

  @override
  Stream<void> changes() {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('arena-${identityHashCode(controller)}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'solo_arena_matches',
              callback: (_) => controller.add(null),
            )
            .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed &&
              !controller.isClosed) {
            controller.add(null);
          }
        });
      },
      onCancel: () async {
        final active = channel;
        if (active != null) await _client.removeChannel(active);
      },
    );
    return controller.stream;
  }
}
