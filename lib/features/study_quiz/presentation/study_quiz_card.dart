import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../shared/share/share_picture.dart';
import '../../pet_shop/presentation/art/pet_art.dart';
import '../../pet_shop/presentation/widgets/pet_stage.dart';
import '../domain/study_quiz.dart';

/// The story picture with a visitor's result.
class StudyQuizCard extends StatelessWidget {
  const StudyQuizCard({super.key, required this.animal});

  final StudyZodiac animal;

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.yellow,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
          child: Column(
            children: [
              Text(
                tr('Tớ là con giáp học kiểu gì?').toUpperCase(),
                textAlign: TextAlign.center,
                style: _text.copyWith(fontSize: 14, letterSpacing: .4),
              ),
              const SizedBox(height: 2),
              FittedBox(
                child: Text(
                  tr(animal.name),
                  style: _text.copyWith(
                    fontSize: 46,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ),
              Text(
                tr(animal.kind),
                textAlign: TextAlign.center,
                style: _text.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: const [
                      BoxShadow(color: AppColors.ink, offset: Offset(0, 5)),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: PetStage(
                    loadout: {'pet': animal.petId, 'background': animal.scene},
                    mood: PetMood.happy,
                    animate: false,
                    semanticLabel: tr(animal.name),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _bubble(),
              const SizedBox(height: 12),
              _bar(tr('Chăm học'), animal.diligence, AppColors.duoGreen),
              _bar(tr('Bền bỉ'), animal.stamina, AppColors.duoBlue),
              _bar(tr('Buồn ngủ'), animal.sleepiness, AppColors.lavender),
              const SizedBox(height: 10),
              ShareSignature(invitation: tr('Còn cậu là con gì?')),
            ],
          ),
        ),
      );

  Widget _bubble() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 2.5),
          boxShadow: const [
            BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
          ],
        ),
        child: Text(
          tr(animal.roast),
          textAlign: TextAlign.center,
          style: _text.copyWith(fontSize: 19, fontWeight: FontWeight.w900),
        ),
      );

  Widget _bar(String label, int value, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 82,
              child: Text(label, style: _text.copyWith(fontSize: 13)),
            ),
            Expanded(
              child: Container(
                height: 15,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.softWhite,
                  borderRadius: BorderRadius.circular(8),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value / 100,
                  heightFactor: 1,
                  child: ColoredBox(color: color),
                ),
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                '$value%',
                textAlign: TextAlign.end,
                style: _text.copyWith(fontSize: 13),
              ),
            ),
          ],
        ),
      );
}
