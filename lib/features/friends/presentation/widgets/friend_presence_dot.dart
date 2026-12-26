import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../providers/friend_presence_provider.dart';

/// Green while a friend uses the app and for five minutes after, yellow when it
/// is only open, grey when it is closed. The words are for a mouse and for
/// screen readers.
class FriendPresenceDot extends StatelessWidget {
  const FriendPresenceDot({super.key, required this.presence});

  final FriendPresence presence;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: switch (presence) {
          FriendPresence.online => tr('Đang online'),
          FriendPresence.idle => tr('Đang mở app, tạm vắng'),
          FriendPresence.offline => tr('Đang offline'),
        },
        child: Container(
          width: 17,
          height: 17,
          decoration: BoxDecoration(
            color: switch (presence) {
              FriendPresence.online => AppColors.duoGreen,
              FriendPresence.idle => AppColors.yellow,
              FriendPresence.offline => const Color(0xFFA8A8A8),
            },
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2),
          ),
        ),
      );
}
