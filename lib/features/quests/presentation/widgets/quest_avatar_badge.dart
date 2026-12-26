import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../pet_shop/presentation/art/pet_avatar.dart';
import '../../domain/quest_models.dart';

/// How hard a stop of the journey is, in one to four flames and in words.
class QuestDifficulty extends StatelessWidget {
  const QuestDifficulty({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 4; i++)
            Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color:
                  i <= level ? AppColors.orangeText : const Color(0xFF857E74),
            ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              switch (level) {
                1 => tr('Dễ'),
                2 => tr('Vừa sức'),
                3 => tr('Khó'),
                _ => tr('Rất khó'),
              },
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );
}

/// The picture a stop gives besides its coins.
class QuestAvatarBadge extends StatelessWidget {
  const QuestAvatarBadge({super.key, required this.avatar});

  final QuestAvatar avatar;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          AppUserAvatar(avatarUrl: petAvatarUrl(avatar.id), size: 44),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('Tặng avatar {0}', [tr(avatar.name)]),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );
}
