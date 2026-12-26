import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/services/server_error_message.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/word_audio/word_audio_service.dart';
import '../../../../core/utils/random_uuid.dart';
import '../../../language_profile/presentation/language_profile_provider.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../data/arena_gateway.dart';
import '../../domain/arena_models.dart';

final arenaGatewayProvider =
    Provider<ArenaGateway>((_) => SupabaseArenaGateway());

/// The language and level picked last; starts with what the player studies.
final arenaSetupProvider = StateProvider<ArenaSetup>((ref) {
  // Only the two values: a reloaded profile must not undo the player's choice.
  final (
    language,
    proficiency
  ) = ref.watch(languageProfileProvider.select((state) =>
      (state.profile?.learningLanguageCode, state.profile?.proficiencyLevel)));
  return ArenaSetup(
    language: arenaLanguages.contains(language) ? language! : 'en',
    level: ArenaLevel.forProficiency(proficiency),
  );
});

// Not disposed with the question: it is only read, never watched, so it would
// be disposed at once and cancel the word it was asked for.
final arenaTtsProvider =
    Provider<WordSpeaker>((ref) => ref.watch(wordAudioProvider));

final arenaChangesProvider = StreamProvider.autoDispose<void>((ref) {
  if (ref.watch(shopOwnerProvider) == null) return const Stream.empty();
  return ref.watch(arenaGatewayProvider).changes();
});

/// Leaves a match for the lobby. The lobby can still hold its list from before
/// the match, so it has to be loaded again.
void backToArenaLobby(BuildContext context, WidgetRef ref) {
  ref.invalidate(arenaMatchesProvider);
  context.go('/solo-arena');
}

/// The match that is already open: the player is in it, or was invited to it.
String? arenaMatchToFinish(Object error) => error is PostgrestException &&
        error.message == 'match_already_open' &&
        const ['your_turn', 'invite_received'].contains(error.details)
    ? error.hint
    : null;

final arenaMatchesProvider =
    AsyncNotifierProvider.autoDispose<ArenaLobbyController, List<ArenaMatch>>(
        ArenaLobbyController.new);

class ArenaLobbyController extends AutoDisposeAsyncNotifier<List<ArenaMatch>> {
  final _pendingOperations = <String, String>{};
  bool _disposed = false;

  @override
  Future<List<ArenaMatch>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    if (ref.watch(shopOwnerProvider) == null) {
      throw StateError('Authentication required');
    }
    ref.listen(arenaChangesProvider, (_, next) {
      if (next.hasValue) unawaited(refresh());
    });
    return ref.watch(arenaGatewayProvider).matches();
  }

  Future<void> refresh() async {
    final next = await AsyncValue.guard(ref.read(arenaGatewayProvider).matches);
    if (_disposed) return;
    if (next.hasValue || !state.hasValue) state = next;
  }

  Future<ArenaMatch> challenge({
    String? friendId,
    int bet = 0,
    ArenaGame game = ArenaGame.quiz,
    ArenaSetup setup = const ArenaSetup(),
  }) async {
    final key =
        '$friendId:$bet:${game.name}:${setup.language}:${setup.level.name}';
    final operationId = _pendingOperations.putIfAbsent(key, createRandomUuidV4);
    try {
      final match = await ref.read(arenaGatewayProvider).create(
            operationId: operationId,
            friendId: friendId,
            bet: bet,
            game: game,
            setup: setup,
          );
      _pendingOperations.remove(key);
      _afterChange(coins: bet > 0);
      return match;
    } catch (error) {
      if (isServerRejection(error)) {
        _pendingOperations.remove(key);
        // The list may not show yet what stands in the way.
        if (!_disposed) unawaited(refresh());
      }
      rethrow;
    }
  }

  Future<ArenaMatch> respond(ArenaMatch match, {required bool accept}) async {
    final next =
        await ref.read(arenaGatewayProvider).respond(match.id, accept: accept);
    _afterChange(coins: match.bet > 0);
    return next;
  }

  Future<void> leave(ArenaMatch match) async {
    await ref.read(arenaGatewayProvider).leave(match.id);
    _afterChange(coins: match.bet > 0);
  }

  void _afterChange({required bool coins}) {
    if (_disposed) return;
    unawaited(refresh());
    if (coins) unawaited(ref.read(shopProvider.notifier).refresh());
  }
}

final arenaMatchProvider =
    FutureProvider.autoDispose.family<ArenaMatch, String>((ref, matchId) async {
  if (ref.watch(shopOwnerProvider) == null) {
    throw StateError('Authentication required');
  }
  ref.listen(arenaChangesProvider, (_, next) {
    // While two friends play, their match has its own controller.
    final match = ref.state.valueOrNull;
    if (next.hasValue && (match == null || match.isPractice || match.isOver)) {
      ref.invalidateSelf();
    }
  });
  return ref.watch(arenaGatewayProvider).match(matchId);
});

class ArenaBattleState {
  const ArenaBattleState({
    this.turn,
    this.verdict,
    this.pendingChoice,
    this.score = 0,
    this.busy = true,
    this.shieldSaved = false,
    this.finished = false,
    this.error,
    this.serial = 0,
  });

  final ArenaTurn? turn;
  final ArenaVerdict? verdict;
  final int? pendingChoice;
  final int score;
  final bool busy;
  final bool shieldSaved;
  final bool finished;
  final Object? error;

  /// Changes whenever the visible clock has to restart from the server value.
  final int serial;

  bool get acceptsInput =>
      turn != null && !busy && verdict == null && error == null;
}

final arenaBattleProvider = StateNotifierProvider.autoDispose
    .family<ArenaBattleController, ArenaBattleState, String>(
  (ref, matchId) => ArenaBattleController(
    ref.watch(arenaGatewayProvider),
    matchId,
  )..start(),
);

class ArenaBattleController extends StateNotifier<ArenaBattleState> {
  ArenaBattleController(
    this._gateway,
    this.matchId, {
    this.feedbackDuration = const Duration(milliseconds: 1300),
  }) : super(const ArenaBattleState());

  final ArenaGateway _gateway;
  final String matchId;
  final Duration feedbackDuration;

  /// The unanswered request is replayed as-is; the server grades it only once.
  Future<void> Function()? _retry;

  Future<void> start() => _load();

  Future<void> retry() async {
    final action = _retry;
    if (action != null && !state.busy) await action();
  }

  Future<void> _load() => _guard(_load, () async {
        final turn = await _gateway.nextTurn(matchId);
        if (!mounted) return;
        state = turn == null
            ? ArenaBattleState(score: state.score, busy: false, finished: true)
            : _turnState(turn);
      });

  Future<void> answer(int? choice) async {
    final turn = state.turn;
    if (turn == null || !state.acceptsInput) return;
    if (choice != null && turn.removed.contains(choice)) return;
    await _submit(turn, choice);
  }

  Future<void> answerText(String text) async {
    final turn = state.turn;
    if (turn == null || !state.acceptsInput) return;
    await _submit(turn, null, text);
  }

  Future<void> _submit(ArenaTurn turn, int? choice, [String? text]) => _guard(
        () => _submit(turn, choice, text),
        choice: choice,
        () async {
          final verdict =
              await _gateway.answer(matchId, turn.position, choice, text: text);
          if (!mounted) return;
          final again = verdict.retryTurn;
          if (again != null) {
            state = _turnState(again, shieldSaved: true);
            return;
          }
          state = ArenaBattleState(
            turn: turn,
            verdict: verdict,
            pendingChoice: choice,
            score: verdict.score,
            busy: false,
            serial: state.serial,
          );
          // Reading the real meaning takes a little longer.
          await Future<void>.delayed(
              feedbackDuration * (verdict.meaning == null ? 1 : 1.5));
          if (!mounted) return;
          if (verdict.finished) {
            state = ArenaBattleState(
              score: verdict.score,
              busy: false,
              finished: true,
            );
          } else {
            await _load();
          }
        },
      );

  Future<Object?> useSkill(String skill) async {
    final turn = state.turn;
    if (turn == null || !state.acceptsInput || !turn.canUse(skill)) return null;
    state = _copyBusy(turn);
    try {
      final next = await _gateway.useSkill(matchId, turn.position, skill);
      if (mounted) state = _turnState(next);
      return null;
    } catch (error) {
      // The server clock kept running, so ask it for the current turn.
      if (mounted) await _load();
      return error;
    }
  }

  ArenaBattleState _turnState(ArenaTurn turn, {bool shieldSaved = false}) =>
      ArenaBattleState(
        turn: turn,
        score: turn.score,
        busy: false,
        shieldSaved: shieldSaved,
        serial: state.serial + 1,
      );

  ArenaBattleState _copyBusy(ArenaTurn? turn, [int? choice]) =>
      ArenaBattleState(
        turn: turn,
        pendingChoice: choice,
        score: state.score,
        serial: state.serial,
      );

  Future<void> _guard(
    Future<void> Function() retry,
    Future<void> Function() action, {
    int? choice,
  }) async {
    final turn = state.verdict == null ? state.turn : null;
    // A graded question stays on screen until the next one arrives.
    if (state.verdict == null) state = _copyBusy(turn, choice);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _retry = retry;
      state = ArenaBattleState(
        turn: turn,
        pendingChoice: choice,
        score: state.score,
        busy: false,
        error: error,
        serial: state.serial,
      );
    }
  }
}
