import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../shared/widgets/coming_soon.dart';
import '../../../../shared/widgets/sticker_button.dart';

/// The monthly plan as a preview: nothing can be bought until payments open,
/// so no price is shown and the button does nothing.
class ProPlanCard extends StatelessWidget {
  const ProPlanCard({super.key});

  @override
  Widget build(BuildContext context) {
    final benefits = [
      (Icons.photo_camera_rounded, tr('Nhiều lượt quét ảnh hơn mỗi ngày')),
      (Icons.palette_rounded, tr('Tự thiết kế nhãn từ vựng và lưu mẫu riêng')),
    ];
    return Container(
      key: const Key('pro-plan-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.ink, width: 2.8),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                tr('Gói Deery Pro theo tháng'),
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
              ),
              const ComingSoonTag(),
            ],
          ),
          const SizedBox(height: 12),
          ComingSoonShade(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (icon, label) in benefits)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(icon, size: 22, color: AppColors.ink),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          ComingSoonShade(
            child: StickerButton(
              key: const Key('pro-plan-button'),
              label: tr('Mua gói tháng'),
              icon: const Icon(Icons.lock_rounded, size: 18),
              surfaceColor: const Color(0xFFD9D9D9),
              onPressed: null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown instead of [ProPlanCard] while Pro is open, for example after a gift.
class ProActiveCard extends StatelessWidget {
  const ProActiveCard({super.key, required this.until});

  final DateTime until;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('pro-active-card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.paleGold,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.ink, width: 2.8),
          boxShadow: const [
            BoxShadow(color: AppColors.ink, offset: Offset(4, 4)),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.workspace_premium_rounded,
              size: 34,
              color: AppColors.ink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Deery Pro đang mở'),
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    tr('Dùng tới hết ngày {0}', [dayText(until)]),
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
