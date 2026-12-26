import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/arena_models.dart';
import 'arena_games.dart';

/// What will be played: the game, the language and level, the rules, the stake.
class ArenaMatchDetails extends StatelessWidget {
  const ArenaMatchDetails({super.key, required this.match});

  final ArenaMatch match;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: InkCard(
              color: AppColors.paleGold,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(arenaGameIcon(match.game), color: AppColors.ink),
                  const SizedBox(width: 8),
                  Text(
                    tr(match.game.label),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${languageLabel(match.setup.language)} · ${tr(match.setup.level.label)}',
            key: const Key('arena-ready-setup'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tr(match.game.description),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr('{0} câu hỏi, mỗi câu {1} giây. Trả lời càng nhanh càng nhiều điểm.',
                [match.questionCount, match.game.seconds]),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (match.game == ArenaGame.truefalse) ...[
            const SizedBox(height: 4),
            Text(
              tr('Trả lời nhầm bị trừ {0} điểm, bỏ qua thì không mất điểm. Khiên chặn một lần bị trừ.',
                  [arenaWrongPenalty]),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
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
        ],
      );
}
