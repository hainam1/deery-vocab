import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../shared/share/share_picture.dart';
import '../../language_profile/domain/entities/language_profile.dart';
import '../../pet_shop/presentation/art/pet_art.dart';
import '../../pet_shop/presentation/widgets/pet_stage.dart';

/// The story picture that dares a friend.
class LinkChallengeCard extends StatelessWidget {
  const LinkChallengeCard({
    super.key,
    required this.score,
    required this.loadout,
    required this.seconds,
    required this.questionCount,
    required this.language,
  });

  final int score;
  final Map<String, String> loadout;
  final int seconds;
  final int questionCount;
  final String language;

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w900,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.coral,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 18),
          child: Column(
            children: [
              Text(tr('Tớ được'), style: _text.copyWith(fontSize: 20)),
              FittedBox(
                child: Text(
                  tr('{0} điểm',
                      [MaterialLocalizations.of(context).formatDecimal(score)]),
                  style: _text.copyWith(
                      fontSize: 58,
                      color: Colors.white,
                      shadows: const [
                        Shadow(color: AppColors.ink, offset: Offset(0, 4)),
                        Shadow(color: AppColors.ink, offset: Offset(2, 2)),
                        Shadow(color: AppColors.ink, offset: Offset(-2, 0)),
                        Shadow(color: AppColors.ink, offset: Offset(0, -2)),
                      ]),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  child: PetStage(
                    loadout: loadout,
                    mood: PetMood.happy,
                    animate: false,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Transform.rotate(
                angle: -.035,
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.yellow,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.ink, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.ink, offset: Offset(0, 5)),
                    ],
                  ),
                  child: Text(
                    tr('Cậu dám không?'),
                    textAlign: TextAlign.center,
                    style: _text.copyWith(fontSize: 32),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                tr('{0} câu {1} trong {2} giây',
                    [questionCount, languageInSentence(language), seconds]),
                textAlign: TextAlign.center,
                style: _text.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 12),
              ShareSignature(invitation: tr('mở link là chơi luôn')),
            ],
          ),
        ),
      );
}
