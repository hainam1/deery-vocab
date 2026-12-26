import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../../settings/presentation/providers/avatar_provider.dart';
import '../../domain/quest_models.dart';
import '../providers/quest_provider.dart';
import 'quest_reward_dialog.dart';

/// Claims [quest] and celebrates it. Shared by the quest screen and the shop's
/// collections, so a reward always looks and behaves the same.
Future<void> claimQuest(
  BuildContext context,
  WidgetRef ref,
  Quest quest, {
  VoidCallback? onPaid,
}) async {
  try {
    await ref.read(questProvider.notifier).claim(quest);
    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    onPaid?.call();
    if (quest.reward == null && quest.avatar == null) {
      showTopNotification(
        context,
        SnackBar(
            content: Text(tr('Bạn nhận được {0} xu vàng!', [quest.coins]))),
      );
      return;
    }
    final use = await showDialog<QuestRewardUse>(
      context: context,
      builder: (_) => QuestRewardDialog(
        quest: quest,
      ),
    );
    if (!context.mounted) return;
    switch (use) {
      case QuestRewardUse.wear:
        await ref
            .read(shopProvider.notifier)
            .equip(quest.reward!, equipped: true);
      case QuestRewardUse.avatar:
        await saveAvatar(ref, quest.avatar!.id);
        if (!context.mounted) return;
        showTopNotification(
          context,
          SnackBar(content: Text(tr('Đã đổi ảnh đại diện.'))),
        );
      case null:
    }
  } catch (error) {
    if (context.mounted) {
      showTopNotification(
        context,
        SnackBar(content: Text(serverErrorMessage(error))),
      );
    }
  }
}
