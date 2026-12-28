import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/share/share_picture.dart';
import '../library/domain/entities/normalized_bounding_box.dart';
import '../pet_shop/presentation/art/pet_art.dart';
import '../pet_shop/presentation/widgets/pet_stage.dart';
import 'photo_crop.dart';
import '../../core/utils/word_reading.dart';

/// The word shown on a card.
class CardWord {
  const CardWord({
    required this.word,
    this.phonetic,
    this.meaning,
    this.box,
  });

  final String word;
  final String? phonetic;
  final String? meaning;
  final NormalizedBoundingBox? box;
}

/// Two colours per look: the page and the sticker behind the word.
const wordCardLooks = [
  (page: Color(0xFFFFD36B), sticker: Color(0xFFFFFDF7)),
  (page: Color(0xFF9ADFC8), sticker: Color(0xFFFFF2CC)),
  (page: Color(0xFFF7B8C8), sticker: Color(0xFFFFFDF7)),
  (page: Color(0xFFA9D6FF), sticker: Color(0xFFFFF2CC)),
  (page: Color(0xFFD7B8F3), sticker: Color(0xFFFFFDF7)),
];

/// A sticker card made from the owner's own photo.
class WordCard extends StatelessWidget {
  const WordCard({
    super.key,
    required this.photo,
    required this.word,
    required this.loadout,
    required this.look,
    required this.closeUp,
  });

  final ui.Image photo;
  final CardWord word;
  final Map<String, String> loadout;
  final int look;

  /// Shows the object itself instead of the whole photo.
  final bool closeUp;

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w900,
    height: 1.12,
  );

  @override
  Widget build(BuildContext context) {
    final colors = wordCardLooks[look];
    final reading = readingLines(word.phonetic, word: word.word);
    final meaning = word.meaning;
    return ColoredBox(
      color: colors.page,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _DotsPainter())),
          Positioned(
            left: 26,
            right: 26,
            top: 40,
            height: 330,
            child: Transform.rotate(
              angle: -.03,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.ink, width: 3),
                  boxShadow: const [
                    BoxShadow(color: AppColors.ink, offset: Offset(0, 6)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _PhotoPainter(photo, closeUp ? word.box : null),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 62,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 116, 18),
              constraints: const BoxConstraints(minHeight: 158),
              decoration: BoxDecoration(
                color: colors.sticker,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.ink, width: 3),
                boxShadow: const [
                  BoxShadow(color: AppColors.ink, offset: Offset(0, 6)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      word.word,
                      maxLines: 1,
                      style: _text.copyWith(fontSize: 42),
                    ),
                  ),
                  if (reading.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    for (final line in reading)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          line,
                          maxLines: 1,
                          style: _text.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mutedInk,
                          ),
                        ),
                      ),
                  ],
                  if (meaning != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      meaning,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _text.copyWith(fontSize: 21),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // The owner's pet stands on the sticker, in front of the photo.
          Positioned(
            right: 12,
            bottom: 74,
            width: 136,
            height: 150,
            child: PetStage(
              loadout: loadout,
              mood: PetMood.happy,
              showBackground: false,
              animate: false,
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 14,
            child: Center(
              child: ShareSignature(invitation: tr('từ ảnh tớ chụp')),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.photo, this.box);

  final ui.Image photo;
  final NormalizedBoundingBox? box;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
        photo,
        photoCrop(
          Size(photo.width.toDouble(), photo.height.toDouble()),
          size.aspectRatio,
          box,
        ),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium,
      );

  @override
  bool shouldRepaint(_PhotoPainter old) => old.photo != photo || old.box != box;
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x38FFFFFF);
    for (var row = 0; row * 26 < size.height; row++) {
      for (var column = 0; column * 26 < size.width + 13; column++) {
        canvas.drawCircle(
          Offset(column * 26 + (row.isOdd ? 13 : 0), row * 26.0),
          4,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}
