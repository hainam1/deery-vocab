import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../domain/quest_models.dart';
import 'quest_avatar_badge.dart';

(IconData, Color) _look(String metric) => switch (metric) {
      'lessons' || 'words' => (Icons.menu_book_rounded, AppColors.mint),
      'replays' => (Icons.replay_rounded, AppColors.mint),
      'lesson_days' || 'weekend' => (
          Icons.event_available_rounded,
          AppColors.mint
        ),
      'best_streak' => (Icons.local_fire_department_rounded, AppColors.coral),
      'early' => (Icons.wb_twilight_rounded, AppColors.yellow),
      'arena_wins' => (Icons.emoji_events_rounded, AppColors.yellow),
      'arena_fast' => (Icons.bolt_rounded, AppColors.yellow),
      'arena_combo' => (Icons.whatshot_rounded, AppColors.coral),
      'arena_best' => (Icons.verified_rounded, const Color(0xFFA9DCFB)),
      'arena_score' => (Icons.trending_up_rounded, const Color(0xFFA9DCFB)),
      'arena_correct' => (Icons.task_alt_rounded, const Color(0xFFA9DCFB)),
      'arena_matches' => (
          Icons.sports_esports_rounded,
          const Color(0xFFA9DCFB)
        ),
      'scans' || 'scan_words' => (
          Icons.photo_camera_rounded,
          const Color(0xFFE3BDF3)
        ),
      'pets_owned' => (Icons.pets_rounded, AppColors.pink),
      'friends' => (Icons.group_add_rounded, AppColors.coral),
      'messages' => (Icons.forum_rounded, AppColors.mint),
      _ => (Icons.shopping_bag_rounded, AppColors.pink),
    };

/// One quest: what to do, how far along it is, and what it pays.
class QuestCard extends StatelessWidget {
  const QuestCard({
    super.key,
    required this.quest,
    required this.busy,
    required this.onClaim,
    required this.onOpen,
  });

  final Quest quest;
  final bool busy;
  final VoidCallback onClaim;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _look(quest.metric);
    final playable = quest.unlocked && !quest.claimed && !quest.ready;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: playable,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: playable ? onOpen : null,
          child: InkCard(
            color: quest.ready
                ? AppColors.paleGold
                : quest.claimed
                    ? AppColors.cream
                    : AppColors.softWhite,
            elevation: quest.claimed ? 0 : 3,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: quest.claimed ? const Color(0xFFE8E3D3) : color,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: Icon(icon, color: AppColors.ink, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(quest.title),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        trServer(quest.detail),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (quest.board == QuestBoardKind.journey) ...[
                        const SizedBox(height: 6),
                        QuestDifficulty(level: quest.difficulty),
                      ],
                      if (quest.avatar case final avatar?) ...[
                        const SizedBox(height: 8),
                        QuestAvatarBadge(avatar: avatar),
                      ],
                      if (!quest.claimed) ...[
                        const SizedBox(height: 8),
                        QuestProgressBar(
                          value: quest.progress,
                          goal: quest.goal,
                          color: quest.ready ? AppColors.duoGreen : color,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 62),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (quest.claimed)
                        Icon(
                          Icons.check_circle_rounded,
                          color: const Color(0xFF2F7A00),
                          size: 30,
                          semanticLabel: tr('Đã nhận'),
                        )
                      else ...[
                        CoinAmount(amount: quest.coins, size: 15),
                        const SizedBox(height: 6),
                        if (quest.ready)
                          StickerButton(
                            key: Key('quest-claim-${quest.id}'),
                            label: tr('Nhận'),
                            minHeight: 44,
                            fontSize: 14,
                            surfaceColor: AppColors.duoGreen,
                            borderColor: AppColors.ink,
                            onPressed: busy ? null : onClaim,
                          )
                        else
                          Icon(
                            quest.unlocked
                                ? Icons.arrow_forward_rounded
                                : Icons.lock_rounded,
                            color: AppColors.mutedInk,
                            size: 22,
                          ),
                      ],
                    ],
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

class QuestProgressBar extends StatelessWidget {
  const QuestProgressBar({
    super.key,
    required this.value,
    required this.goal,
    this.color = AppColors.duoGreen,
  });

  final int value;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('{0} trên {1}', [value, goal]),
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 13,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.ink, width: 1.8),
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: goal == 0 ? 0 : value / goal),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (_, fraction, __) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fraction.clamp(0, 1),
                    child: ColoredBox(color: color),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$value/$goal',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
}
