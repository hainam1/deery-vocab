import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/popup_page.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../pet_shop/presentation/art/pet_avatar.dart';
import '../../../pet_shop/presentation/widgets/shop_item_tile.dart'
    show rarityColor;
import '../providers/avatar_provider.dart';
import '../providers/current_user_profile_provider.dart';

const _titleStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 18,
  fontWeight: FontWeight.w900,
);

/// Pick an owned pet or an earned picture, or go back to the account picture.
class AvatarScreen extends ConsumerStatefulWidget {
  const AvatarScreen({super.key});

  @override
  ConsumerState<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends ConsumerState<AvatarScreen> {
  /// Shown at once while it is being saved.
  String? _saving;
  bool _busy = false;

  Future<void> _save(String? id) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saving = id == null
          ? ref.read(accountPictureProvider) ?? ''
          : petAvatarUrl(id);
    });
    String message;
    try {
      await saveAvatar(ref, id);
      await ref.read(currentUserProfileProvider.future);
      message = tr('Đã đổi ảnh đại diện.');
    } catch (error) {
      message = serverErrorMessage(error);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _saving = null;
    });
    showTopNotification(context, SnackBar(content: Text(message)));
  }

  /// A closer look at a picture that has to be earned first.
  Future<void> _preview(AvatarChoice choice) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: InkCard(
            key: const Key('avatar-preview'),
            radius: 26,
            elevation: 6,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  AppUserAvatar(
                    avatarUrl: petAvatarUrl(choice.id),
                    size: 170,
                    borderWidth: 3,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr(choice.name),
                    textAlign: TextAlign.center,
                    style: _titleStyle.copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 6),
                  InkTag(
                    label: tr(choice.rarity.label),
                    color: rarityColor(choice.rarity),
                  ),
                  const SizedBox(height: 12),
                  if (choice.price case final price?
                      when choice.source == AvatarSource.shop)
                    CoinAmount(amount: price, size: 18)
                  else
                    Text(
                      tr(choice.source.label),
                      textAlign: TextAlign.center,
                      style: _titleStyle.copyWith(fontSize: 15),
                    ),
                  const SizedBox(height: 16),
                  StickerButton(
                    key: const Key('avatar-get'),
                    label: switch (choice.source) {
                      AvatarSource.shop => tr('Đến Cửa hàng'),
                      AvatarSource.journey => tr('Xem Hành trình'),
                      _ => tr('Đi lấy ngay'),
                    },
                    surfaceColor: AppColors.duoGreen,
                    minHeight: 50,
                    fontSize: 16,
                    expand: true,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                  const SizedBox(height: 10),
                  StickerButton(
                    label: tr('Để sau'),
                    minHeight: 46,
                    fontSize: 14,
                    expand: true,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if ((go ?? false) && mounted) context.go(choice.source.route);
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(currentUserProfileProvider).valueOrNull?.avatarUrl;
    final current = _saving ?? saved ?? '';
    final currentId = petIdOfAvatar(current);
    final accountPicture = ref.watch(accountPictureProvider);
    final choices = ref.watch(avatarChoicesProvider);
    final all = choices.valueOrNull ?? const <AvatarChoice>[];
    final name =
        all.where((choice) => choice.id == currentId).firstOrNull?.name;
    return PopupPage(
      title: tr('Ảnh đại diện'),
      onRefresh: () async => ref.refresh(avatarChoicesProvider.future),
      children: [
        InkCard(
          color: AppColors.paleGold,
          child: Column(
            children: [
              AppUserAvatar(
                key: const Key('avatar-current'),
                avatarUrl: current,
                size: 132,
                borderWidth: 3,
              ),
              const SizedBox(height: 10),
              Text(
                currentId == null
                    ? accountPicture == null
                        ? tr('Ảnh mặc định')
                        : tr('Ảnh từ tài khoản của bạn')
                    : tr(name ?? 'Thú cưng'),
                textAlign: TextAlign.center,
                style: _titleStyle.copyWith(fontSize: 20),
              ),
              if (currentId != null) ...[
                const SizedBox(height: 12),
                StickerButton(
                  key: const Key('avatar-default'),
                  label: accountPicture == null
                      ? tr('Về ảnh mặc định')
                      : tr('Dùng ảnh Google / Facebook'),
                  minHeight: 46,
                  fontSize: 14,
                  onPressed: _busy ? null : () => _save(null),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...choices.when(
          skipLoadingOnRefresh: true,
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [
            InkMessage(
              icon: Icons.cloud_off_rounded,
              title: serverErrorMessage(error),
              action: StickerButton(
                label: tr('Thử lại'),
                surfaceColor: AppColors.yellow,
                minHeight: 48,
                fontSize: 15,
                onPressed: () => ref.invalidate(avatarChoicesProvider),
              ),
            ),
          ],
          data: (choices) => [
            _section(tr('Của bạn'), currentId, [
              for (final choice in choices)
                if (choice.owned) choice,
            ]),
            _section(tr('Độc quyền trong Hành trình'), currentId, [
              for (final choice in choices)
                if (!choice.owned && choice.isSpecial) choice,
            ]),
            _section(tr('Chưa sở hữu'), currentId, [
              for (final choice in choices)
                if (!choice.owned && !choice.isSpecial) choice,
            ]),
          ],
        ),
      ],
    );
  }

  Widget _section(
          String title, String? currentId, List<AvatarChoice> choices) =>
      choices.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, textAlign: TextAlign.center, style: _titleStyle),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final choice in choices)
                        _choice(choice, selected: choice.id == currentId),
                    ],
                  ),
                ],
              ),
            );

  Widget _choice(AvatarChoice choice, {required bool selected}) {
    final onTap = _busy || selected
        ? null
        : () => choice.owned ? _save(choice.id) : _preview(choice);
    final badge = selected
        ? Icons.check_rounded
        : choice.owned
            ? null
            : Icons.lock_rounded;
    return Semantics(
      button: true,
      selected: selected,
      label: choice.owned
          ? tr(choice.name)
          : tr('{0}, chưa sở hữu', [tr(choice.name)]),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: Key('avatar-${choice.id}'),
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? AppColors.duoGreen : Colors.transparent,
              ),
              child: Opacity(
                opacity: choice.owned || choice.isSpecial ? 1 : .45,
                child: AppUserAvatar(
                  avatarUrl: petAvatarUrl(choice.id),
                  size: 76,
                ),
              ),
            ),
            if (badge != null)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.duoGreen
                        : rarityColor(choice.rarity),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: Icon(
                    badge,
                    size: 14,
                    color: AppColors.ink,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
