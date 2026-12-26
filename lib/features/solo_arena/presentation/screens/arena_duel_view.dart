import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_duel_provider.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_board.dart';
import '../widgets/arena_match_details.dart';
import '../widgets/arena_question.dart';
import '../widgets/arena_stage.dart';
import '../widgets/seconds_left.dart';
import 'arena_battle_view.dart' show confirmLeavingArena;

/// A match between two friends at the same time: the room to wait in, then the
/// same question for both on the same clock.
class ArenaDuelView extends ConsumerStatefulWidget {
  const ArenaDuelView({super.key, required this.match});

  final ArenaMatch match;

  @override
  ConsumerState<ArenaDuelView> createState() => _ArenaDuelViewState();
}

class _ArenaDuelViewState extends ConsumerState<ArenaDuelView> {
  late final AppLifecycleListener _lifecycle;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Timers stand still in the background, the match does not.
    _lifecycle = AppLifecycleListener(onResume: () => _controller.sync());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  ArenaDuelController get _controller =>
      ref.read(arenaDuelProvider(widget.match.id).notifier);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(content: Text(serverErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() => _run(() async {
        await _controller.leave();
        if (mounted) backToArenaLobby(context, ref);
      });

  Future<void> _tryLeave(ArenaLive? live) async {
    final name = widget.match.opponentName;
    final leave = switch (live?.phase) {
      // Nothing to lose: back to the lobby, the invitation stays or goes with
      // the page.
      null || ArenaPhase.over => null,
      ArenaPhase.waiting => widget.match.isHost ? true : null,
      _ when (live?.position ?? 0) > 1 => await confirmLeavingArena(
          context, tr('Trận đấu sẽ kết thúc ngay và {0} thắng.', [name])),
      _ => await confirmLeavingArena(context,
          tr('Trận đấu sẽ bị hủy và {0} không đấu tiếp được.', [name])),
    };
    if (!mounted || leave == false) return;
    if (leave == null) {
      backToArenaLobby(context, ref);
    } else {
      await _leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = arenaDuelProvider(widget.match.id);
    ref.listen(provider, (previous, next) {
      final verdict = next.battle.verdict;
      if (verdict != null && previous?.battle.verdict == null) {
        verdict.isCorrect
            ? HapticFeedback.lightImpact()
            : HapticFeedback.heavyImpact();
      }
    });
    final duel = ref.watch(provider);
    final live = duel.live;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _tryLeave(live);
      },
      child: duel.error != null
          ? InkMessage(
              icon: Icons.sports_esports_outlined,
              title: tr('Chưa mở được trận đấu'),
              detail: serverErrorMessage(duel.error!),
              action: TextButton(
                onPressed: () => backToArenaLobby(context, ref),
                child: Text(tr('Về sảnh đấu')),
              ),
            )
          : switch (live?.phase) {
              null => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      if (duel.offline) ...[
                        const SizedBox(height: 14),
                        _Status(tr('Mất kết nối, đang thử lại…')),
                      ],
                    ],
                  ),
                ),
              ArenaPhase.waiting ||
              ArenaPhase.lobby ||
              ArenaPhase.countdown =>
                _room(duel, live!),
              _ => _match(duel, live!),
            },
    );
  }

  Widget _room(ArenaDuelState duel, ArenaLive live) {
    final match = live.match;
    final name = match.opponentName;
    final invited = live.phase == ArenaPhase.waiting && !match.isHost;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppBackButton(onPressed: () => _tryLeave(live)),
        ),
        ArenaStage(
          height: 220,
          myLoadout: ref.watch(petLoadoutProvider),
          opponentLoadout: match.opponentLoadout,
          opponentName: name,
          opponentHere:
              live.phase != ArenaPhase.waiting && live.opponentHere || invited,
        ),
        const SizedBox(height: 20),
        Semantics(
          liveRegion: true,
          child: Text(
            switch (live.phase) {
              ArenaPhase.countdown => tr('Chuẩn bị!'),
              ArenaPhase.lobby => tr('Đang chờ {0} vào phòng…', [name]),
              _ => invited
                  ? tr('{0} mời bạn đấu', [name])
                  : tr('Đang chờ {0} nhận lời…', [name]),
            },
            key: const Key('arena-room-title'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (duel.offline)
          _Status(tr('Mất kết nối, đang thử lại…'))
        else if (live.startsIn case final startsIn?)
          SecondsLeft(
            key: const ValueKey('start'),
            duration: startsIn,
            builder: (_, seconds) => Text(
              '$seconds',
              key: const Key('arena-countdown'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 64,
                height: 1.1,
                fontWeight: FontWeight.w900,
              ),
            ),
          )
        else if (live.expiresIn case final expiresIn?)
          SecondsLeft(
            key: const ValueKey('invite'),
            duration: expiresIn,
            builder: (_, seconds) =>
                _Status(tr('Lời mời còn {0}', [clockLabel(seconds)])),
          )
        else
          _Status(tr('Trận đấu bắt đầu ngay khi đủ hai người.')),
        const SizedBox(height: 16),
        ArenaMatchDetails(match: match),
        const SizedBox(height: 24),
        if (invited) ...[
          StickerButton(
            key: const Key('arena-room-accept'),
            label: tr('Vào đấu'),
            minHeight: 56,
            fontSize: 18,
            expand: true,
            surfaceColor: AppColors.duoGreen,
            onPressed: _busy
                ? null
                : () => _run(() => _controller.respond(accept: true)),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _leave,
            child: Text(tr('Từ chối')),
          ),
        ] else if (live.phase == ArenaPhase.waiting)
          StickerButton(
            key: const Key('arena-room-cancel'),
            label: tr('Hủy lời mời'),
            minHeight: 50,
            fontSize: 16,
            expand: true,
            onPressed: _busy ? null : _leave,
          ),
      ],
    );
  }

  Widget _match(ArenaDuelState duel, ArenaLive live) {
    final battle = duel.battle;
    final turn = battle.turn;
    final match = live.match;
    final name = match.opponentName;
    // How the friend did is a secret until both have answered.
    final closed = turn == null
        ? live.phase == ArenaPhase.reveal
        : (live.position ?? 0) > turn.position;
    final waiting = live.phase == ArenaPhase.answered && !live.opponentAnswered;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: tr('Rời trận'),
              onPressed: () => _tryLeave(live),
              icon: const Icon(Icons.close_rounded, size: 28),
            ),
            Expanded(
              child: ArenaProgress(
                position: turn?.position ?? live.position ?? 0,
                total: match.questionCount,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ArenaStage(
          height: 146,
          myLoadout: ref.watch(petLoadoutProvider),
          opponentLoadout: match.opponentLoadout,
          opponentName: name,
          myScore: battle.score,
          opponentScore: live.opponentScore,
          opponentHere: live.opponentHere,
          myMood: switch (battle.verdict?.isCorrect) {
            null => PetMood.calm,
            true => PetMood.happy,
            false => PetMood.sad,
          },
          opponentMood: switch (closed ? live.opponentLastCorrect : null) {
            null => PetMood.calm,
            true => PetMood.happy,
            false => PetMood.sad,
          },
        ),
        const SizedBox(height: 8),
        // One line that is always there, so that nothing below moves.
        _Status(
          key: const Key('arena-duel-status'),
          duel.offline
              ? tr('Mất kết nối, đang thử lại…')
              : live.phase == ArenaPhase.over
                  ? tr('Đang xem kết quả…')
                  : !live.opponentHere
                      ? tr('{0} đang mất kết nối…', [name])
                      : waiting
                          ? tr('Đang chờ {0} trả lời…', [name])
                          : live.phase == ArenaPhase.question &&
                                  live.opponentAnswered
                              ? tr('{0} đã trả lời!', [name])
                              : closed
                                  ? tr('Câu tiếp theo sắp tới…')
                                  : '',
        ),
        const SizedBox(height: 8),
        if (turn == null)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ArenaBoard(
            battle: battle,
            turn: turn,
            onChoice: _controller.answer,
            onText: _controller.answerText,
            onSkill: _controller.useSkill,
          ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}
