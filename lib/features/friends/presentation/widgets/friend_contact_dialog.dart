import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../auth/domain/account_phone.dart';
import '../../domain/entities/friend_entity.dart';
import '../../domain/friend_shared_contact.dart';
import '../providers/accepted_friends_provider.dart';
import '../providers/friend_contact_provider.dart';
import '../../../safety/chat_safety.dart';
import '../../../../core/i18n/tr.dart';

Future<void> showFriendContactDialog(
  BuildContext context, {
  required FriendOwner owner,
  required FriendPublicProfile profile,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FriendContactDialog(owner: owner, profile: profile),
  );
}

class _FriendContactDialog extends ConsumerWidget {
  const _FriendContactDialog({required this.owner, required this.profile});

  final FriendOwner owner;
  final FriendPublicProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = FriendSharedContactRequest(
      owner: owner,
      friendId: profile.id,
    );
    final contact = ref.watch(friendContactProvider(request));
    return AlertDialog(
      title: Text(
        profile.displayName.trim().isEmpty
            ? '@${profile.username}'
            : profile.displayName,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          contact.when(
            loading: () => const SizedBox(
              height: 96,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('Không thể tải liên hệ. Quan hệ bạn bè có thể đã thay đổi.'),
                  key: const Key('friend-contact-error'),
                ),
                const SizedBox(height: 12),
                StickerButton(
                  onPressed: () =>
                      ref.invalidate(friendContactProvider(request)),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: tr('Thử lại'),
                  fontSize: 14,
                  minHeight: 48,
                ),
              ],
            ),
            data: (value) => _ContactContent(contact: value),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('friend-report'),
                onPressed: () => reportChat(
                    context, ref.read(chatSafetyProvider),
                    userId: profile.id),
                icon: const Icon(Icons.flag_outlined),
                label: Text(tr('Báo cáo')),
              ),
              TextButton.icon(
                key: const Key('friend-block'),
                onPressed: () async {
                  if (!await blockUser(
                          context, ref.read(chatSafetyProvider), profile.id) ||
                      !context.mounted) {
                    return;
                  }
                  ref.read(acceptedFriendsProvider(owner).notifier).refresh();
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.block_rounded),
                label: Text(tr('Chặn')),
              ),
            ],
          ),
        ],
      ),
      actions: [
        StickerButton(
          onPressed: () => Navigator.pop(context),
          label: tr('Đóng'),
          surfaceColor: AppColors.yellow,
          edgeColor: AppColors.duoOrange,
          fontSize: 14,
          minHeight: 48,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ],
    );
  }
}

class _ContactContent extends StatelessWidget {
  const _ContactContent({required this.contact});

  final FriendSharedContact contact;

  @override
  Widget build(BuildContext context) {
    if (contact.email == null &&
        (!accountSmsVerificationEnabled || contact.phone == null)) {
      return Text(
        accountSmsVerificationEnabled
            ? tr('Người bạn này đang ẩn email và số điện thoại.')
            : tr('Người bạn này đang ẩn email.'),
        key: const Key('friend-contact-hidden'),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (contact.email case final email?)
          ListTile(
            key: const Key('friend-contact-email'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.email_outlined, color: AppColors.ink),
            title: const Text('Email'),
            subtitle: SelectableText(email),
          ),
        if (accountSmsVerificationEnabled && contact.phone != null)
          ListTile(
            key: const Key('friend-contact-phone'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_outlined, color: AppColors.ink),
            title: Text(tr('Số điện thoại')),
            subtitle: SelectableText(contact.phone!),
          ),
      ],
    );
  }
}
