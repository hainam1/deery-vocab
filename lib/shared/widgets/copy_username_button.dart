import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import 'top_notification.dart';

/// Copies the username to send to a friend.
class CopyUsernameButton extends StatelessWidget {
  const CopyUsernameButton({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr('Sao chép username'),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: username));
          if (!context.mounted) return;
          showTopNotification(
            context,
            SnackBar(content: Text(tr('Đã sao chép username.'))),
          );
        },
        icon: const Icon(Icons.copy_rounded, size: 20),
      );
}
