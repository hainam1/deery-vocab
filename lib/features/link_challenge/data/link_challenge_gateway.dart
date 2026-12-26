import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../../solo_arena/domain/arena_models.dart';
import '../domain/link_challenge.dart';

/// Questions, the clock and the score are decided by these RPCs.
abstract interface class LinkChallengeGateway {
  Future<LinkChallenge> create({ArenaSetup setup = const ArenaSetup()});
  Future<List<LinkChallenge>> mine();
  Future<LinkChallenge> open(String code, {String? attemptId});
  Future<ChallengeGame> start(String code);
  Future<ChallengeVerdict> answer(String attemptId, int position, int choice);
  Future<LinkChallenge> finish(String attemptId);
  Future<LinkChallenge> claim(String attemptId);
  Future<void> befriend(String userId);
}

class SupabaseLinkChallengeGateway implements LinkChallengeGateway {
  SupabaseLinkChallengeGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  @override
  Future<LinkChallenge> create({
    ArenaSetup setup = const ArenaSetup(),
  }) async =>
      LinkChallenge.fromJson(
        await _client.rpc('create_challenge_link', params: {
          'p_language': setup.language,
          'p_level': setup.level.name,
        }),
      );

  @override
  Future<List<LinkChallenge>> mine() async {
    final rows = await _client.rpc('list_challenge_links');
    if (rows is! List) throw const FormatException('Invalid challenge list');
    return rows.map(LinkChallenge.fromJson).toList(growable: false);
  }

  @override
  Future<LinkChallenge> open(String code, {String? attemptId}) async =>
      LinkChallenge.fromJson(
        await _client.rpc('open_challenge_link', params: {
          'p_code': code,
          'p_attempt_id': attemptId,
        }),
      );

  @override
  Future<ChallengeGame> start(String code) async => ChallengeGame.fromJson(
        await _client.rpc('start_challenge_attempt', params: {'p_code': code}),
      );

  @override
  Future<ChallengeVerdict> answer(
    String attemptId,
    int position,
    int choice,
  ) async =>
      ChallengeVerdict.fromJson(
        await _client.rpc('answer_challenge_question', params: {
          'p_attempt_id': attemptId,
          'p_position': position,
          'p_choice': choice,
        }),
      );

  @override
  Future<LinkChallenge> finish(String attemptId) async =>
      LinkChallenge.fromJson(
        await _client.rpc('finish_challenge_attempt',
            params: {'p_attempt_id': attemptId}),
      );

  @override
  Future<LinkChallenge> claim(String attemptId) async => LinkChallenge.fromJson(
        await _client.rpc('claim_challenge_attempt',
            params: {'p_attempt_id': attemptId}),
      );

  @override
  Future<void> befriend(String userId) =>
      _client.rpc('send_friend_request', params: {'p_target_user_id': userId});
}
