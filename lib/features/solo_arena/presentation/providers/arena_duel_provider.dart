import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/server_error_message.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../data/arena_gateway.dart';
import '../../domain/arena_models.dart';
import 'arena_provider.dart';

/// A match between two friends who play at the same time. The server owns the
/// clock; this only follows it.
class ArenaDuelState {
  const ArenaDuelState({
    this.live,
    this.battle = const ArenaBattleState(),
    this.result,
    this.offline = false,
    this.error,
  });

  final ArenaLive? live;

  /// The question on screen, the same as in practice.
  final ArenaBattleState battle;

  /// The match once it is over and the last answer had its moment on screen.
  final ArenaMatch? result;

  /// The last request did not get through; it is being repeated.
  final bool offline;

  /// The server refused, so repeating is of no use.
  final Object? error;

  ArenaDuelState copyWith({
    ArenaLive? live,
    ArenaBattleState? battle,
    ArenaMatch? result,
    bool? offline,
    Object? error,
  }) =>
      ArenaDuelState(
        live: live ?? this.live,
        battle: battle ?? this.battle,
        result: result ?? this.result,
        offline: offline ?? this.offline,
        error: error ?? this.error,
      );
}

final arenaDuelProvider = StateNotifierProvider.autoDispose
    .family<ArenaDuelController, ArenaDuelState, String>((ref, matchId) {
  final controller =
      ArenaDuelController(ref.watch(arenaGatewayProvider), matchId);
  ref.listen(arenaChangesProvider, (_, next) {
    if (next.hasValue) unawaited(controller.sync());
  });
  return controller..sync();
});

class ArenaDuelController extends StateNotifier<ArenaDuelState> {
  ArenaDuelController(
    this._gateway,
    this.matchId, {
    this.pollEvery = const Duration(seconds: 2),
    this.retryEvery = const Duration(seconds: 1),
    this.lastAnswerHold = const Duration(seconds: 2),
  }) : super(const ArenaDuelState());

  final ArenaGateway _gateway;
  final String matchId;

  /// Also how the server knows that this player is still there.
  final Duration pollEvery;
  final Duration retryEvery;
  final Duration lastAnswerHold;

  Timer? _timer;
  bool _syncing = false;
  bool _syncAgain = false;
  bool _ending = false;

  @override
  void dispose() {
    _timer?.cancel();
    final live = state.live;
    // Nobody waits in the room any more, so there is nothing to accept.
    if (!_ending &&
        live != null &&
        live.phase == ArenaPhase.waiting &&
        live.match.isHost) {
      unawaited(_gateway.leave(matchId).then((_) {}, onError: (_) {}));
    }
    super.dispose();
  }

  Future<void> sync() async {
    if (!mounted || _ending || state.error != null) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    _timer?.cancel();
    var next = pollEvery;
    try {
      final live = await _gateway.live(matchId);
      if (!mounted || _ending) return;
      _show(live);
      final startsIn = live.startsIn;
      if (startsIn != null) {
        // Just after the start: before it the server shows no question.
        final start = startsIn + const Duration(milliseconds: 40);
        if (start < next) next = start;
      }
    } catch (error) {
      if (!mounted) return;
      if (isServerRejection(error)) {
        state = state.copyWith(error: error);
        return;
      }
      state = state.copyWith(offline: true);
      next = retryEvery;
    } finally {
      _syncing = false;
    }
    if (_ending) return;
    if (_syncAgain) {
      _syncAgain = false;
      next = Duration.zero;
    }
    _timer = Timer(next, sync);
  }

  void _show(ArenaLive live) {
    final battle = state.battle;
    final shown = battle.turn;
    final position = live.position ?? 0;
    // Asked before the round moved on.
    if (shown != null && !_isOver(live) && position < shown.position) return;

    final next = switch (live.phase) {
      ArenaPhase.question when position != shown?.position => ArenaBattleState(
          turn: live.turn,
          score: live.turn!.score,
          busy: false,
          serial: battle.serial + 1,
        ),
      // The answer is on its way, or its result is on screen.
      ArenaPhase.question => battle,
      ArenaPhase.answered ||
      ArenaPhase.reveal
          when shown != null && (battle.verdict != null || battle.busy) =>
        battle,
      // The time ran out before an answer arrived, or it came from another
      // device: there is nothing to show until the next question.
      ArenaPhase.answered || ArenaPhase.reveal => ArenaBattleState(
          score: live.match.myScore, busy: false, serial: battle.serial),
      ArenaPhase.over => battle,
      _ => const ArenaBattleState(),
    };
    state = ArenaDuelState(live: live, battle: next);
    if (_isOver(live)) _end(live.match);
  }

  static bool _isOver(ArenaLive live) => live.phase == ArenaPhase.over;

  /// The last answer stays for a moment, like all the others did.
  void _end(ArenaMatch match) {
    _ending = true;
    _timer?.cancel();
    void show() {
      if (mounted) state = state.copyWith(result: match);
    }

    if (match.endReason == 'finished' &&
        (state.battle.verdict != null || state.battle.busy)) {
      _timer = Timer(lastAnswerHold, show);
    } else {
      show();
    }
  }

  Future<void> answer(int? choice) async {
    final turn = state.battle.turn;
    if (turn == null || !state.battle.acceptsInput) return;
    if (choice != null && turn.removed.contains(choice)) return;
    await _submit(turn, choice, null);
  }

  Future<void> answerText(String text) async {
    final turn = state.battle.turn;
    if (turn == null || !state.battle.acceptsInput) return;
    await _submit(turn, null, text);
  }

  Future<void> _submit(ArenaTurn turn, int? choice, String? text) async {
    _setBattle(ArenaBattleState(
      turn: turn,
      pendingChoice: choice,
      score: state.battle.score,
      serial: state.battle.serial,
    ));
    // The clock goes on, so a lost answer is sent again without asking. The
    // server grades it only once.
    while (_isOn(turn)) {
      try {
        final verdict =
            await _gateway.answer(matchId, turn.position, choice, text: text);
        if (!_isOn(turn)) return;
        final again = verdict.retryTurn;
        _setBattle(again != null
            ? _turn(again, shieldSaved: true)
            : ArenaBattleState(
                turn: turn,
                verdict: verdict,
                pendingChoice: choice,
                score: verdict.score,
                busy: false,
                serial: state.battle.serial,
              ));
        if (again == null) unawaited(sync());
        return;
      } catch (error) {
        if (!_isOn(turn)) return;
        if (isServerRejection(error)) {
          // Too late: the round is closed.
          _setBattle(ArenaBattleState(
            score: state.battle.score,
            busy: false,
            serial: state.battle.serial,
          ));
          unawaited(sync());
          return;
        }
        state = state.copyWith(offline: true);
        await Future<void>.delayed(retryEvery);
      }
    }
  }

  Future<Object?> useSkill(String skill) async {
    final turn = state.battle.turn;
    if (turn == null || !state.battle.acceptsInput || !turn.canUse(skill)) {
      return null;
    }
    final serial = state.battle.serial;
    _setBattle(ArenaBattleState(
        turn: turn, score: state.battle.score, serial: serial));
    try {
      final next = await _gateway.useSkill(matchId, turn.position, skill);
      if (_isOn(turn)) _setBattle(_turn(next));
      return null;
    } catch (error) {
      if (_isOn(turn)) {
        // Without the question the next look at the match brings it back with
        // the time that is really left.
        _setBattle(ArenaBattleState(score: turn.score, serial: serial));
        unawaited(sync());
      }
      return error;
    }
  }

  Future<void> respond({required bool accept}) async {
    await _gateway.respond(matchId, accept: accept);
    await sync();
  }

  /// Ends the match for both.
  Future<void> leave() async {
    await _gateway.leave(matchId);
    if (!mounted) return;
    _ending = true;
    _timer?.cancel();
  }

  bool _isOn(ArenaTurn turn) =>
      mounted &&
      state.battle.turn?.position == turn.position &&
      state.battle.verdict == null;

  ArenaBattleState _turn(ArenaTurn turn, {bool shieldSaved = false}) =>
      ArenaBattleState(
        turn: turn,
        score: turn.score,
        busy: false,
        shieldSaved: shieldSaved,
        serial: state.battle.serial + 1,
      );

  void _setBattle(ArenaBattleState battle) =>
      state = state.copyWith(battle: battle, offline: false);
}

final arenaInvitesProvider =
    NotifierProvider<ArenaInvitesController, List<ArenaInvite>>(
        ArenaInvitesController.new);

/// Invitations that wait for an answer. They live for three minutes and are
/// shown over whatever page is open, not in the list of notifications.
class ArenaInvitesController extends Notifier<List<ArenaInvite>> {
  Timer? _expiry;
  int _request = 0;

  @override
  List<ArenaInvite> build() {
    ref.onDispose(() {
      _expiry?.cancel();
      _request++;
    });
    _expiry?.cancel();
    _request++;
    if (ref.watch(shopOwnerProvider) == null) return const [];
    ref.listen(arenaChangesProvider, (_, next) {
      if (next.hasValue) unawaited(refresh());
    });
    unawaited(Future.microtask(refresh));
    return const [];
  }

  Future<void> refresh() async {
    if (ref.read(shopOwnerProvider) == null) return;
    final request = ++_request;
    try {
      final invites = await ref.read(arenaGatewayProvider).invites();
      if (request == _request) _set(invites);
    } catch (_) {
      // The next change, or opening the app again, asks once more.
    }
  }

  void _set(List<ArenaInvite> invites) {
    state = invites;
    _expiry?.cancel();
    if (invites.isEmpty) return;
    final first = invites
        .map((invite) => invite.expiresIn)
        .reduce((a, b) => a < b ? a : b);
    _expiry = Timer(first + const Duration(milliseconds: 200), refresh);
  }

  void _remove(String matchId) {
    // An answer that is still on its way would bring it back.
    _request++;
    _set([
      for (final invite in state)
        if (invite.match.id != matchId) invite,
    ]);
  }

  Future<void> respond(ArenaInvite invite, {required bool accept}) async {
    try {
      await ref
          .read(arenaGatewayProvider)
          .respond(invite.match.id, accept: accept);
      _remove(invite.match.id);
      if (invite.match.bet > 0) {
        unawaited(ref.read(shopProvider.notifier).refresh());
      }
    } catch (error) {
      // Taken back or too late: there is nothing left to answer.
      if (isServerRejection(error)) unawaited(refresh());
      rethrow;
    }
  }
}
