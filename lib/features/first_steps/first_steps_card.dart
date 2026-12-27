import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import 'first_steps_provider.dart';

/// The guide on top of Home: three steps, and one button for the next one.
class FirstStepsCard extends ConsumerWidget {
  const FirstStepsCard({super.key, required this.steps});

  final FirstSteps steps;

  Future<void> _go(BuildContext context, WidgetRef ref) async {
    switch (steps.step) {
      case FirstStep.scan:
        await context.push('/scan');
      case FirstStep.learn:
        await context.push('/flashcards?photo=${steps.photoNoteId ?? ''}');
      case FirstStep.gift:
        final guide = ref.read(firstStepsProvider.notifier);
        final messenger = ScaffoldMessenger.of(context);
        // The gift for the first photo is on the page of the journey.
        await context.push('/quests?tab=journey');
        await guide.finish();
        messenger.showSnackBar(SnackBar(
          content: Text(tr(
              'Bạn đã biết cách dùng Deery rồi! Mỗi ngày chỉ cần chụp ảnh và học các từ trong ảnh.')),
        ));
      case FirstStep.done:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = [
      tr('Chụp một món đồ quanh bạn'),
      tr('Học các từ có trong ảnh'),
      tr('Nhận xu cho bức ảnh đầu tiên'),
    ];
    final (label, icon) = switch (steps.step) {
      FirstStep.scan => (tr('Chụp ảnh đầu tiên'), Icons.photo_camera_rounded),
      FirstStep.learn => (tr('Học ngay các từ này'), Icons.style_rounded),
      _ => (tr('Nhận quà đầu tiên'), Icons.card_giftcard_rounded),
    };
    return InkCard(
      key: const Key('first-steps-card'),
      color: AppColors.paleGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Bắt đầu với Deery'),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                key: const Key('first-steps-skip'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => ref.read(firstStepsProvider.notifier).finish(),
                child: Text(
                  tr('Bỏ qua'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          for (final (index, row) in rows.indexed)
            _StepRow(
              number: index + 1,
              label: row,
              isDone: index < steps.step.index,
              isNext: index == steps.step.index,
            ),
          const SizedBox(height: 12),
          StickerButton(
            key: const Key('first-steps-action'),
            label: label,
            icon: Icon(icon, size: 22),
            surfaceColor: AppColors.duoGreen,
            minHeight: 54,
            fontSize: 17,
            expand: true,
            onPressed: () => _go(context, ref),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.label,
    required this.isDone,
    required this.isNext,
  });

  final int number;
  final String label;
  final bool isDone;
  final bool isNext;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: isDone,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDone
                      ? AppColors.lime
                      : isNext
                          ? AppColors.yellow
                          : AppColors.softWhite,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: isDone
                    ? const Icon(Icons.check_rounded,
                        size: 18, color: AppColors.ink)
                    : Text(
                        '$number',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isNext ? AppColors.ink : AppColors.mutedInk,
                    fontSize: 15,
                    fontWeight: isNext ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
