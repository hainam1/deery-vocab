import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../core/utils/word_reading.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import 'arena_question.dart';
import 'countdown_bar.dart';

/// One question: its clock, the answers, the result and the skills. The same in
/// practice and against a friend.
class ArenaBoard extends StatelessWidget {
  const ArenaBoard({
    super.key,
    required this.battle,
    required this.turn,
    required this.onChoice,
    required this.onText,
    required this.onSkill,
  });

  final ArenaBattleState battle;
  final ArenaTurn turn;
  final ValueChanged<int?> onChoice;
  final ValueChanged<String> onText;

  /// Returns what went wrong, or null.
  final Future<Object?> Function(String skill) onSkill;

  @override
  Widget build(BuildContext context) {
    final verdict = battle.verdict;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountdownBar(
          key: ValueKey('clock-${turn.position}-${battle.serial}'),
          remaining: turn.remaining,
          full: turn.remaining > Duration(seconds: turn.game.seconds)
              ? turn.remaining
              : Duration(seconds: turn.game.seconds),
          running: battle.acceptsInput,
          onExpired: () => onChoice(null),
        ),
        const SizedBox(height: 12),
        ArenaQuestionCard(
          turn: turn,
          shieldSaved: battle.shieldSaved,
          graded: verdict != null,
        ),
        const SizedBox(height: 14),
        ArenaAnswers(
          turn: turn,
          serial: battle.serial,
          verdict: verdict,
          pendingChoice: battle.pendingChoice,
          onChoice: battle.acceptsInput ? onChoice : null,
          onText: battle.acceptsInput ? onText : null,
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          // The result and the plural, after true or false also the real
          // meaning and after scramble the word. The room is always there, so
          // that nothing moves.
          constraints: BoxConstraints(
              minHeight: switch (turn.game) {
            ArenaGame.truefalse || ArenaGame.scramble => 78,
            _ => 52,
          }),
          child: Center(
            child: verdict == null
                ? null
                : _VerdictLabel(verdict: verdict, turn: turn),
          ),
        ),
        const SizedBox(height: 4),
        _SkillBar(
          turn: turn,
          enabled: battle.acceptsInput,
          onUse: (skill) async {
            final error = await onSkill(skill);
            if (error != null && context.mounted) {
              showTopNotification(
                context,
                SnackBar(content: Text(serverErrorMessage(error))),
              );
            }
          },
        ),
      ],
    );
  }
}

class _VerdictLabel extends StatelessWidget {
  const _VerdictLabel({required this.verdict, required this.turn});
  final ArenaVerdict verdict;
  final ArenaTurn turn;

  String get _result => [
        if (verdict.isCorrect)
          tr('Chính xác! +{0}', [verdict.points])
        else if (verdict.timedOut)
          tr('Hết giờ rồi!')
        else if (verdict.points < 0)
          tr('Chưa đúng, trừ {0} điểm', [-verdict.points])
        else if (turn.game == ArenaGame.truefalse)
          tr('Chưa đúng, nhưng Khiên đã chặn điểm trừ')
        else
          tr('Chưa đúng, cố lên nhé!'),
        if (!verdict.isCorrect && turn.game == ArenaGame.scramble)
          tr('Đáp án: {0}', [verdict.answer]),
        if (verdict.meaning case final meaning?) '${turn.prompt} = $meaning',
      ].join('\n');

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _result,
                textAlign: TextAlign.center,
                key: const Key('arena-verdict'),
                style: TextStyle(
                  color: verdict.isCorrect
                      ? const Color(0xFF2F7A00)
                      : const Color(0xFFB42318),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              // Four pairs are too much to read here: they are in the review.
              if (turn.game != ArenaGame.pairs && showsPlural(turn.language))
                for (final noun in verdict.plurals)
                  // One line, whatever the word: the room below is fixed.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${noun.word} · ${pluralLabel(noun.plural)}',
                      key: const Key('arena-plural'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
            ],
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
            if (turn.game.offers(skill.key))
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
