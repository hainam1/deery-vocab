import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../pet_shop/presentation/art/background_art.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../../../core/i18n/tr.dart';

/// Both pets face each other in the player's own scene.
class ArenaStage extends StatelessWidget {
  const ArenaStage({
    super.key,
    required this.myLoadout,
    required this.opponentLoadout,
    required this.opponentName,
    this.myMood = PetMood.calm,
    this.opponentMood = PetMood.calm,
    this.height = 160,
  });

  final Map<String, String> myLoadout;
  final Map<String, String> opponentLoadout;
  final String opponentName;
  final PetMood myMood;
  final PetMood opponentMood;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: InkCard(
          padding: EdgeInsets.zero,
          radius: 22,
          borderWidth: 2.5,
          clip: true,
          child: CustomPaint(
            painter: _ScenePainter(myLoadout['background']),
            child: Row(
              children: [
                Expanded(child: _fighter(myLoadout, myMood, tr('Bạn'), false)),
                const Text(
                  'VS',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Expanded(
                  child: _fighter(
                      opponentLoadout, opponentMood, opponentName, true),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _fighter(
    Map<String, String> loadout,
    PetMood mood,
    String name,
    bool mirrored,
  ) =>
      Column(
        children: [
          const SizedBox(height: 8),
          Expanded(
            child: Transform.flip(
              flipX: mirrored,
              child: PetStage(
                loadout: loadout,
                mood: mood,
                showBackground: false,
                semanticLabel: tr('Thú cưng của {0}', [name]),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.ink, width: 1.6),
            ),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.backgroundId);
  final String? backgroundId;

  @override
  void paint(Canvas canvas, Size size) =>
      paintBackground(canvas, size, backgroundId, 5.4);

  @override
  bool shouldRepaint(_ScenePainter old) => old.backgroundId != backgroundId;
}
