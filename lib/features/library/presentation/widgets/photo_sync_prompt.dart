import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../settings/presentation/providers/cloud_backup_consent_provider.dart';

const _buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);

final _postponedProvider = StateProvider<bool>((ref) => false);

/// Asks once per device whether photos should appear on every device.
class PhotoSyncPrompt extends ConsumerStatefulWidget {
  const PhotoSyncPrompt({super.key});

  @override
  ConsumerState<PhotoSyncPrompt> createState() => _PhotoSyncPromptState();
}

class _PhotoSyncPromptState extends ConsumerState<PhotoSyncPrompt> {
  bool _saving = false;

  Future<void> _turnOn() async {
    setState(() => _saving = true);
    var saved = true;
    try {
      await ref.read(setCloudBackupConsentProvider)(true);
    } catch (error) {
      debugPrint('Photo sync not turned on (${error.runtimeType}).');
      saved = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    showTopNotification(
      context,
      SnackBar(
        content: Text(saved
            ? tr('Đã bật đồng bộ ảnh.')
            : tr('Chưa đổi được đồng bộ ảnh. Vui lòng thử lại.')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final undecided = ref.watch(photoSyncUndecidedProvider).valueOrNull;
    if (undecided != true || ref.watch(_postponedProvider)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: InkCard(
        key: const Key('photo-sync-prompt'),
        color: AppColors.paleGold,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.devices_rounded, color: AppColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('Xem ảnh trên cả điện thoại và web'),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr(photoSyncExplanation),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 10,
              children: [
                StickerButton(
                  key: const Key('photo-sync-later'),
                  text: tr('Để sau'),
                  surfaceColor: AppColors.softWhite,
                  padding: _buttonPadding,
                  fontSize: 15,
                  onPressed: _saving
                      ? null
                      : () =>
                          ref.read(_postponedProvider.notifier).state = true,
                ),
                StickerButton(
                  key: const Key('photo-sync-turn-on'),
                  text: tr('Bật đồng bộ'),
                  surfaceColor: AppColors.mint,
                  padding: _buttonPadding,
                  fontSize: 15,
                  onPressed: _saving ? null : _turnOn,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
