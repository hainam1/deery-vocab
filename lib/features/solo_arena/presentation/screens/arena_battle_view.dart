import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import '../widgets/arena_stage.dart';
import '../widgets/countdown_bar.dart';
import '../../../../core/i18n/tr.dart';

class ArenaBattleView extends ConsumerStatefulWidget {
  const ArenaBattleView({super.key, required this.match});

  final ArenaMatch match;

  @override
  ConsumerState<ArenaBattleView> createState() => _ArenaBattleViewState();
}

class _ArenaBattleViewState extends ConsumerState<ArenaBattleView> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Resuming a running match must not hide a clock that is still ticking.
    _started = widget.match.answered > 0;
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return _ReadyView(
        match: widget.match,
        myLoadout: ref.watch(petLoadoutProvider),
        onStart: () => setState(() => _started = true),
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
              child: _Progress(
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
        else ...[
          CountdownBar(
            key: ValueKey('clock-${turn.position}-${battle.serial}'),
            remaining: turn.remaining,
            full: turn.remaining > const Duration(seconds: arenaTurnSeconds)
                ? turn.remaining
                : const Duration(seconds: arenaTurnSeconds),
            running: battle.acceptsInput,
            onExpired: () => controller.answer(null),
          ),
          const SizedBox(height: 12),
          _QuestionCard(turn: turn, shieldSaved: battle.shieldSaved),
          const SizedBox(height: 14),
          for (var index = 0; index < turn.options.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: _OptionButton(
                key: Key('arena-option-$index'),
                text: turn.options[index],
                removed: turn.removed.contains(index),
                chosen: (verdict?.choice ?? battle.pendingChoice) == index,
                correct: verdict == null ? null : verdict.correctIndex == index,
                onTap: battle.acceptsInput && !turn.removed.contains(index)
                    ? () => controller.answer(index)
                    : null,
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            height: 28,
            child: Center(
              child: verdict == null ? null : _VerdictLabel(verdict: verdict),
            ),
          ),
          const SizedBox(height: 4),
          _SkillBar(
            turn: turn,
            enabled: battle.acceptsInput,
            onUse: (skill) async {
              final error = await controller.useSkill(skill);
              if (error != null && context.mounted) {
                showTopNotification(
                  context,
                  SnackBar(content: Text(serverErrorMessage(error))),
                );
              }
            },
          ),
        ],
      ],
    );
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('Rời trận đấu?')),
        content: Text(
          tr('Đồng hồ của câu hiện tại vẫn chạy. Bạn có thể quay lại chơi tiếp trước khi trận hết hạn.'),
        ),
        actions: [
          StickerButton(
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
    );
    if (leave == true && context.mounted) context.go('/solo-arena');
  }
}

class _ReadyView extends StatelessWidget {
  const _ReadyView({
    required this.match,
    required this.myLoadout,
    required this.onStart,
  });

  final ArenaMatch match;
  final Map<String, String> myLoadout;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              tooltip: tr('Quay lại'),
              onPressed: () => context.go('/solo-arena'),
              icon: const Icon(Icons.arrow_back_rounded, size: 28),
            ),
          ),
          ArenaStage(
            height: 220,
            myLoadout: myLoadout,
            opponentLoadout: match.opponentLoadout,
            opponentName: match.opponentName,
          ),
          const SizedBox(height: 20),
          Text(
            match.isPractice
                ? tr('Đấu tập với Capy máy')
                : tr('Đấu với {0}', [match.opponentName]),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tr('{0} câu hỏi, mỗi câu {1} giây. Trả lời càng nhanh càng nhiều điểm.',
                [match.questionCount, arenaTurnSeconds]),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (match.bet > 0) ...[
            const SizedBox(height: 14),
            Center(
              child: InkCard(
                color: AppColors.yellow,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('Người thắng nhận'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    CoinAmount(amount: match.bet * 2, size: 17),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          StickerButton(
            key: const Key('arena-start'),
            label: tr('Bắt đầu'),
            minHeight: 56,
            fontSize: 18,
            expand: true,
            surfaceColor: AppColors.duoGreen,
            textColor: Colors.white,
            borderColor: AppColors.ink,
            onPressed: onStart,
          ),
        ],
      );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.position, required this.total});
  final int position;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Câu {0} trên {1}', [position, total]),
        excludeSemantics: true,
        child: Row(
          children: [
            for (var index = 1; index <= total; index++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: index < position
                        ? AppColors.blue
                        : index == position
                            ? AppColors.yellow
                            : AppColors.softWhite,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.ink, width: 1.4),
                  ),
                ),
              ),
          ],
        ),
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

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.turn, required this.shieldSaved});
  final ArenaTurn turn;
  final bool shieldSaved;

  @override
  Widget build(BuildContext context) => InkCard(
        color: turn.doubled ? AppColors.paleGold : AppColors.softWhite,
        child: Column(
          children: [
            Text(
              shieldSaved
                  ? tr('Khiên đã đỡ giúp bạn. Chọn lại nhé!')
                  : turn.toVietnamese
                      ? tr('Từ này nghĩa là gì?')
                      : tr('Từ tiếng Anh nào đúng?'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    shieldSaved ? const Color(0xFF0B6FA8) : AppColors.mutedInk,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              turn.prompt,
              key: const Key('arena-prompt'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.text,
    required this.removed,
    required this.chosen,
    required this.correct,
    required this.onTap,
  });

  final String text;
  final bool removed;
  final bool chosen;

  /// Null until the server has graded the question.
  final bool? correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (correct == true) {
      color = const Color(0xFFB9EE8D);
    } else if (chosen && correct == false) {
      color = const Color(0xFFFFB5A3);
    } else if (chosen) {
      color = AppColors.yellow;
    } else {
      color = AppColors.softWhite;
    }
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: AnimatedOpacity(
        opacity: removed ? .25 : 1,
        duration: const Duration(milliseconds: 220),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: InkCard(
            color: color,
            elevation: chosen ? 1 : 3,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      decoration: removed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (correct == true)
                  const Icon(Icons.check_circle_rounded, color: AppColors.ink)
                else if (chosen && correct == false)
                  const Icon(Icons.cancel_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerdictLabel extends StatelessWidget {
  const _VerdictLabel({required this.verdict});
  final ArenaVerdict verdict;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(
          begin: MediaQuery.disableAnimationsOf(context) ? 1 : .5,
          end: 1,
        ),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Semantics(
          liveRegion: true,
          child: Text(
            verdict.isCorrect
                ? tr('Chính xác! +{0}', [verdict.points])
                : verdict.choice == null
                    ? tr('Hết giờ rồi!')
                    : tr('Chưa đúng, cố lên nhé!'),
            key: const Key('arena-verdict'),
            style: TextStyle(
              color: verdict.isCorrect
                  ? const Color(0xFF2F7A00)
                  : const Color(0xFFB42318),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
}

class _SkillBar extends StatelessWidget {
  const _SkillBar({
    required this.turn,
    required this.enabled,
    required this.onUse,
  });

  final ArenaTurn turn;
  final bool enabled;
  final ValueChanged<String> onUse;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final skill in arenaSkillNames.entries)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _skill(skill.key, tr(skill.value)),
              ),
            ),
        ],
      );

  Widget _skill(String effect, String name) {
    final used = turn.usedSkills.contains(effect);
    final usable = enabled && turn.canUse(effect);
    final count = turn.skills[effect] ?? 0;
    return Semantics(
      button: true,
      enabled: usable,
      label: used
          ? tr('Kỹ năng {0}, đã dùng', [name])
          : tr('Kỹ năng {0}, còn {1}', [name, count]),
      excludeSemantics: true,
      child: AnimatedOpacity(
        opacity: turn.canUse(effect) ? 1 : .42,
        duration: const Duration(milliseconds: 200),
        child: GestureDetector(
          key: Key('arena-skill-$effect'),
          behavior: HitTestBehavior.opaque,
          onTap: usable ? () => onUse(effect) : null,
          child: InkCard(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            elevation: turn.canUse(effect) ? 3 : 0,
            child: Column(
              children: [
                SkillIcon(effect: effect, size: 38),
                const SizedBox(height: 2),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  used ? tr('Đã dùng') : '×$count',
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
