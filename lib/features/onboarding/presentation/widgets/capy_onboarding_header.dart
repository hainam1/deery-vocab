import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import 'deery_note_taker.dart';

class CapyOnboardingHeader extends StatelessWidget {
  final int currentStep;
  final Object? answers;
  const CapyOnboardingHeader({
    super.key,
    required this.currentStep,
    this.answers,
  });

  /// Deery takes a note whenever this value changes.

  static const _prompts = <Map<String, String>>[
    {
      'title': 'Chào bạn mới! 🍪',
      'subtitle': 'Nhập tên thật và biệt danh bạn muốn bạn bè nhìn thấy nhé!',
    },
    {
      'title': 'Bạn muốn dùng ngôn ngữ nào? 🌏',
      'subtitle': 'Chọn ngôn ngữ muốn học và trình độ hiện tại!',
    },
    {
      'title': 'Bạn bao nhiêu tuổi? 🎂',
      'subtitle': 'Giúp Bé Deer chọn tính năng an toàn và phù hợp với bạn!',
    },
    {
      'title': 'Chọn vai trò tài khoản 👥',
      'subtitle': 'Bạn dùng ứng dụng làm cá nhân hay phụ huynh theo dõi con?',
    },
    {
      'title': 'Lên lịch học tập ⏰',
      'subtitle': 'Bật thông báo nhắc học vào khung giờ vàng mỗi ngày nhé!',
    },
    {
      'title': 'Mục tiêu học từ vựng 📚',
      'subtitle': 'Tự nhập số lượng từ vựng bạn muốn chinh phục mỗi ngày!',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final stepCount = _prompts.length;
    final stepIndex = currentStep.clamp(0, stepCount - 1);
    final prompt = _prompts[stepIndex];
    final progress = (stepIndex + 1) / stepCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Progress Text & Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              tr('Bước {0} / {1}', [stepIndex + 1, stepCount]),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
                fontFamily: 'Nunito',
                letterSpacing: 0.1,
              ),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
                fontFamily: 'Nunito',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          key: const Key('onboarding-progress-bar'),
          height: 12,
          decoration: BoxDecoration(
            color: AppColors.softWhite,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppColors.ink,
              width: 2.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: progress,
                child: Container(
                  color: AppColors.lime,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Mascot Chat Banner Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.ink,
              width: 2.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.ink,
                offset: Offset(3, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: LayoutBuilder(builder: (context, constraints) {
            final width = (constraints.maxWidth * .42).clamp(96.0, 170.0);
            return Row(
              children: [
                Container(
                  key: const Key('onboarding-picture-box'),
                  width: width,
                  height: width * 1.2,
                  // In front, so the picture cannot cover the ink line.
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: DeeryNoteTaker(step: stepIndex, answers: answers),
                  ),
                ),
                const SizedBox(width: 14),

                // Chat Text Prompt
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(prompt['title']!),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ink,
                          fontFamily: 'Nunito',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(prompt['subtitle']!),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                          fontFamily: 'Nunito',
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ),
      ],
    );
  }
}
