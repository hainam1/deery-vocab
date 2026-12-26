import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../pet_shop/presentation/art/background_art.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../domain/arena_models.dart';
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
    this.myScore,
    this.opponentScore,
    this.opponentHere = true,
    this.myFeeling = _none,
    this.opponentFeeling = _none,
    this.height = 160,
  });

  static const ArenaFeeling _none = (emote: null, count: 0);

  final Map<String, String> myLoadout;
  final Map<String, String> opponentLoadout;
  final String opponentName;
  final PetMood myMood;
  final PetMood opponentMood;

  /// Shown beside the names while two friends play.
  final int? myScore;
  final int? opponentScore;

  /// False while the other place is still empty.
  final bool opponentHere;
  final ArenaFeeling myFeeling;
  final ArenaFeeling opponentFeeling;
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
                Expanded(
                    child: _fighter(
                        myLoadout, myMood, tr('Bạn'), myScore, myFeeling)),
                const Text(
                  'VS',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Expanded(
                  child: AnimatedOpacity(
                    opacity: opponentHere ? 1 : .4,
                    duration: const Duration(milliseconds: 220),
                    child: _fighter(opponentLoadout, opponentMood, opponentName,
                        opponentScore, opponentFeeling,
                        mirrored: true),
                  ),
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
    int? score,
    ArenaFeeling feeling, {
    bool mirrored = false,
  }) =>
      Column(
        children: [
          const SizedBox(height: 8),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform.flip(
                  flipX: mirrored,
                  child: PetStage(
                    loadout: loadout,
                    mood: mood,
                    showBackground: false,
                    semanticLabel: tr('Thú cưng của {0}', [name]),
                  ),
                ),
                if (feeling.emote case final emote?)
                  // Beside the head, on the outer side.
                  LayoutBuilder(
                    builder: (context, box) {
                      final aside = math.min(64.0, box.maxWidth / 2 - 27);
                      return Align(
                        alignment: Alignment.topCenter,
                        child: Transform.translate(
                          offset: Offset(mirrored ? aside : -aside, 0),
                          // A new one pops up again, also when it is the same.
                          child: _FeelingBubble(
                            key: ValueKey(feeling.count),
                            emote: emote,
                            name: name,
                          ),
                        ),
                      );
                    },
                  ),
              ],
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
            // The score is always whole: a narrow place makes it smaller.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(name, maxLines: 1, style: _label),
                  ),
                  if (score != null)
                    Text(
                      ' · $score',
                      key: Key(mirrored ? 'arena-their-score' : 'arena-score'),
                      style: _label.copyWith(fontSize: 14),
                    ),
                ],
              ),
            ),
          ),
        ],
      );

  static const _label = TextStyle(
    color: AppColors.ink,
    fontSize: 12,
    fontWeight: FontWeight.w900,
    overflow: TextOverflow.ellipsis,
  );
}

class _FeelingBubble extends StatelessWidget {
  const _FeelingBubble({super.key, required this.emote, required this.name});

  final ArenaEmote emote;
  final String name;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(
          begin: MediaQuery.disableAnimationsOf(context) ? 1 : .2,
          end: 1,
        ),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Semantics(
          liveRegion: true,
          label: '$name: ${tr(emote.label)}',
          excludeSemantics: true,
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Text(
              emote.symbol,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 26, height: 1.15),
            ),
          ),
        ),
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
