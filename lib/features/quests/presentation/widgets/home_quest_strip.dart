import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../domain/quest_models.dart';
import '../providers/quest_provider.dart';
import 'quest_chest.dart';

/// Today's quests at a glance. Hidden until the server confirms a board, so
/// Home never shows a broken entry on a server without quests.
class HomeQuestStrip extends ConsumerStatefulWidget {
  const HomeQuestStrip({super.key});

  @override
  ConsumerState<HomeQuestStrip> createState() => _HomeQuestStripState();
}

class _HomeQuestStripState extends ConsumerState<HomeQuestStrip> {
  @override
  void initState() {
    super.initState();
    // Lessons, scans and matches may have moved quests since the last visit.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(questProvider).hasValue) {
        ref.read(questProvider.notifier).refresh();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(questProvider).valueOrNull;
    final chest = board?.chestOf(QuestBoardKind.daily);
    if (board == null || chest == null) return const SizedBox.shrink();
    final ready = board.ready();
    final next = board
        .on(QuestBoardKind.daily)
        .where((quest) => !quest.isChest && !quest.claimed && !quest.ready)
        .firstOrNull;
    final invite = board.invites.firstOrNull;
    final strip = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const Key('home-quests'),
          behavior: HitTestBehavior.opaque,
          onTap: _openQuests,
          child: InkCard(
            color: ready > 0 ? AppColors.yellow : AppColors.softWhite,
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            child: Row(
              children: [
                QuestChest(
                  ready: ready > 0,
                  opened: chest.claimed,
                  size: 50,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Rương hằng ngày'),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        ready > 0
                            ? tr('{0} phần thưởng đang chờ bạn', [ready])
                            : next != null
                                ? trServer(next.detail)
                                : tr('Hôm nay bạn đã xong hết rồi!'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${chest.progress}/${chest.goal}',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
    if (invite == null) return strip;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Semantics(
            button: true,
            child: GestureDetector(
              key: const Key('home-invite-quest'),
              behavior: HitTestBehavior.opaque,
              onTap: _openQuests,
              child: InkCard(
                color: AppColors.paleGold,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.card_giftcard_rounded,
                        color: AppColors.ink, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Nhận {0} xu', [invite.coins]),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            trServer(invite.detail),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${invite.progress}/${invite.goal}',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.ink),
                  ],
                ),
              ),
            ),
          ),
        ),
        strip,
      ],
    );
  }

  Future<void> _openQuests() async {
    await context.push('/quests');
    if (mounted) unawaited(ref.read(questProvider.notifier).refresh());
  }
}
