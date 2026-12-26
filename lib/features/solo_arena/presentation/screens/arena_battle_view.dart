import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_board.dart';
import '../widgets/arena_match_details.dart';
import '../widgets/arena_question.dart';
import '../widgets/arena_stage.dart';
import '../../../../core/i18n/tr.dart';

/// Practice against the computer. Friends play in `ArenaDuelView`.
class ArenaBattleView extends ConsumerStatefulWidget {
  const ArenaBattleView({super.key, required this.match});

  final ArenaMatch match;

  @override
  ConsumerState<ArenaBattleView> createState() => _ArenaBattleViewState();
}

class _ArenaBattleViewState extends ConsumerState<ArenaBattleView> {
  bool _started = false;

  // Outlives this page, unlike its own ref.
  late final ProviderContainer _lobby;

  @override
  void initState() {
    super.initState();
    _lobby = ProviderScope.containerOf(context, listen: false);
    // Resuming a running match must not hide a clock that is still ticking.
    _started = widget.match.answered > 0;
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _started ? _confirmLeave(context) : _leave();
        },
        child: _content(context),
      );

  Widget _content(BuildContext context) {
    if (!_started) {
      return _ReadyView(
        match: widget.match,
        myLoadout: ref.watch(petLoadoutProvider),
        onStart: () => setState(() => _started = true),
        onBack: _leave,
      );
    }
    final provider = arenaBattleProvider(widget.match.id);
    ref.listen(provider, (previous, next) {
      final verdict = next.verdict;
      if (verdict != null && previous?.verdict == null) {
        verdict.isCorrect
            ? HapticFeedback.lightImpact()
            : HapticFeedback.heavyImpact();
      }
      if (next.finished && previous?.finished != true) {
        ref.invalidate(arenaMatchProvider(widget.match.id));
        ref.invalidate(arenaMatchesProvider);
        ref.read(shopProvider.notifier).refresh();
      }
    });
    final battle = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final turn = battle.turn;
    final verdict = battle.verdict;
    final mood = verdict == null
        ? PetMood.calm
        : verdict.isCorrect
            ? PetMood.happy
            : PetMood.sad;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: tr('Rời trận'),
              onPressed: () => _confirmLeave(context),
              icon: const Icon(Icons.close_rounded, size: 28),
            ),
            Expanded(
              child: ArenaProgress(
                position: turn?.position ?? widget.match.answered,
                total: turn?.total ?? widget.match.questionCount,
              ),
            ),
            const SizedBox(width: 12),
            _Score(score: battle.score),
          ],
        ),
        const SizedBox(height: 8),
        ArenaStage(
          height: 146,
          myLoadout: ref.watch(petLoadoutProvider),
          opponentLoadout: widget.match.opponentLoadout,
          opponentName: widget.match.opponentName,
          myMood: mood,
        ),
        const SizedBox(height: 14),
        if (battle.error != null)
          InkCard(
            color: const Color(0xFFFFE1DA),
            child: Column(
              children: [
                Text(
                  serverErrorMessage(battle.error!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                StickerButton(
                  key: const Key('arena-retry'),
                  label: tr('Thử lại'),
                  minHeight: 48,
                  fontSize: 15,
                  surfaceColor: AppColors.yellow,
                  borderColor: AppColors.ink,
                  onPressed: controller.retry,
                ),
              ],
            ),
          )
        else if (turn == null)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ArenaBoard(
            battle: battle,
            turn: turn,
            onChoice: controller.answer,
            onText: controller.answerText,
            onSkill: controller.useSkill,
          ),
      ],
    );
  }

  /// Nothing stays open: a match that is left is closed.
  void _leave() {
    unawaited(ref
        .read(arenaGatewayProvider)
        .leave(widget.match.id)
        .then<void>((_) {}, onError: (_) {})
        // The lobby may be there before the match is closed.
        .whenComplete(() => _lobby.invalidate(arenaMatchesProvider)));
    backToArenaLobby(context, ref);
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final leave = await confirmLeavingArena(
      context,
      tr('Trận đấu tập sẽ kết thúc tại đây.'),
    );
    if (leave && context.mounted) _leave();
  }
}

/// True when the player wants to stop.
Future<bool> confirmLeavingArena(BuildContext context, String detail) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('Rời trận đấu?')),
        content: Text(detail),
        actions: [
          StickerButton(
            key: const Key('arena-leave'),
            label: tr('Rời trận'),
            onPressed: () => Navigator.pop(dialog, true),
            surfaceColor: AppColors.softWhite,
            minHeight: 48,
            fontSize: 14,
          ),
          StickerButton(
            label: tr('Chơi tiếp'),
            onPressed: () => Navigator.pop(dialog, false),
            surfaceColor: AppColors.duoGreen,
            minHeight: 48,
            fontSize: 14,
          ),
        ],
      ),
    ) ??
    false;

class _ReadyView extends StatelessWidget {
  const _ReadyView({
    required this.match,
    required this.myLoadout,
    required this.onStart,
    required this.onBack,
  });

  final ArenaMatch match;
  final Map<String, String> myLoadout;
  final VoidCallback onStart;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppBackButton(onPressed: onBack),
          ),
          ArenaStage(
            height: 220,
            myLoadout: myLoadout,
            opponentLoadout: match.opponentLoadout,
            opponentName: match.opponentName,
          ),
          const SizedBox(height: 20),
          Text(
            tr('Đấu tập với Capy máy'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          ArenaMatchDetails(match: match),
          const SizedBox(height: 24),
          StickerButton(
            key: const Key('arena-start'),
            label: tr('Bắt đầu'),
            minHeight: 56,
            fontSize: 18,
            expand: true,
            surfaceColor: AppColors.duoGreen,
            borderColor: AppColors.ink,
            onPressed: onStart,
          ),
        ],
      );
}

class _Score extends StatelessWidget {
  const _Score({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
        tween: IntTween(begin: score, end: score),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 500),
        builder: (_, value, __) => Text(
          tr('{0} điểm', [value]),
          key: const Key('arena-score'),
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      );
}
