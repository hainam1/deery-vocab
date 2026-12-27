import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/ink_card.dart';

/// The QR code and what a transfer does and does not give.
Future<void> showSupportDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => const _SupportDialog(),
    );

/// Voluntary support for the developer: nothing is given in return.
///
/// Web only, because the app stores do not allow a payment of their own kind
/// inside the installed apps.
class SupportCard extends StatelessWidget {
  const SupportCard({this.visible = kIsWeb, super.key});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('support-card'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showSupportDialog(context),
        child: InkCard(
          color: AppColors.paleGold,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.local_cafe_rounded,
                  color: AppColors.ink, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Ủng hộ nhà phát triển'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      tr('Mời mình một ly cà phê nếu bạn thấy app có ích.'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportDialog extends StatelessWidget {
  const _SupportDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Ủng hộ nhà phát triển')),
        scrollable: true,
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The height is fixed so the dialog does not jump when the
              // picture arrives.
              Image.asset(
                'assets/images/support_qr.png',
                height: 380,
                fit: BoxFit.contain,
                semanticLabel: tr('Mã QR chuyển khoản cho nhà phát triển'),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Ủng hộ là tự nguyện và không kèm quyền lợi nào. Mọi tính năng vẫn như nhau.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                tr('Đang dùng điện thoại? Chụp màn hình rồi mở ảnh trong app ngân hàng.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.mutedInk),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Đóng')),
          ),
        ],
      );
}
