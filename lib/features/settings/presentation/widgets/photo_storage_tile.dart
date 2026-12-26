import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/format_bytes.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../library/presentation/providers/library_device_storage_provider.dart';
import '../../../library/presentation/providers/library_provider.dart';
import 'settings_dialog.dart';

/// Shows how much space pictures take on this device and frees it on request.
class PhotoStorageTile extends ConsumerStatefulWidget {
  const PhotoStorageTile({
    super.key,
    required this.leading,
    required this.syncEnabled,
  });

  final Widget leading;

  /// Without sync no picture can come back, so there is nothing to offer.
  final bool syncEnabled;

  @override
  ConsumerState<PhotoStorageTile> createState() => _PhotoStorageTileState();
}

class _PhotoStorageTileState extends ConsumerState<PhotoStorageTile> {
  bool _isCleaning = false;

  Future<void> _clean() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SettingsDialog(
        title: tr('Dọn ảnh trên máy?'),
        icon: Icons.cleaning_services_rounded,
        accentColor: AppColors.yellow,
        content: Text(
          tr('Chỉ xóa bản trên máy của những ảnh đã có trên máy chủ. Album và từ vựng giữ nguyên, ảnh tự tải lại khi bạn mở xem lúc có mạng. Ảnh chưa đồng bộ không bị đụng đến.'),
        ),
        actions: [
          SettingsDialogAction(
            actionKey: const Key('photo-storage-cancel-button'),
            label: tr('Hủy'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            surfaceColor: AppColors.softWhite,
          ),
          SettingsDialogAction(
            actionKey: const Key('photo-storage-confirm-button'),
            label: tr('Dọn ảnh'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.cleaning_services_rounded),
            surfaceColor: AppColors.yellow,
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isCleaning = true);
    String message;
    try {
      final result = await ref.read(cleanDevicePhotosProvider)();
      message = [
        if (result.removedPhotos > 0)
          tr('Đã giải phóng {0} từ {1} ảnh.',
              [formatBytes(result.freedBytes), result.removedPhotos]),
        if (result.keptPhotos > 0)
          tr('Giữ lại {0} ảnh chưa đồng bộ.', [result.keptPhotos]),
        if (result.removedPhotos == 0 && result.keptPhotos == 0)
          tr('Không có ảnh nào cần dọn.'),
      ].join(' ');
    } catch (error, stackTrace) {
      debugPrint('Failed to clean device photos: ${error.runtimeType}');
      debugPrintStack(stackTrace: stackTrace);
      message = tr('Chưa dọn được ảnh. Hãy kiểm tra mạng rồi thử lại.');
    }
    if (!mounted) return;
    setState(() => _isCleaning = false);
    showTopNotification(context, SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(libraryStorageSummaryProvider).valueOrNull;
    if (summary == null) return const SizedBox.shrink();
    final canClean = widget.syncEnabled && summary.localMediaCount > 0;
    return ListTile(
      key: const Key('photo-storage-tile'),
      leading: widget.leading,
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
      title: Text(
        tr('Ảnh trên máy'),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: AppColors.ink,
        ),
      ),
      subtitle: Text(
        summary.cloudOnlyMediaCount > 0
            ? tr('{0} ảnh, {1}. {2} ảnh khác tải khi mở xem', [
                summary.localMediaCount,
                formatBytes(summary.localMediaBytes),
                summary.cloudOnlyMediaCount,
              ])
            : tr('{0} ảnh, {1}', [
                summary.localMediaCount,
                formatBytes(summary.localMediaBytes),
              ]),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.mutedInk,
        ),
      ),
      trailing: _isCleaning
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : canClean
              ? const Icon(Icons.cleaning_services_outlined,
                  color: AppColors.ink)
              : null,
      onTap: canClean && !_isCleaning ? _clean : null,
    );
  }
}
