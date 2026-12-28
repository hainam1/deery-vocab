import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/word_audio_button.dart';
import '../library/domain/entities/normalized_bounding_box.dart';
import '../word_card/photo_crop.dart';
import 'flashcard.dart';
import '../../core/utils/word_reading.dart';

/// Why a card has no examples yet.
enum ExampleState { ready, loading, unavailable }

/// One card with the word in front and its meaning on the back.
class FlashcardFace extends StatelessWidget {
  const FlashcardFace({
    super.key,
    required this.card,
    required this.flipped,
    required this.onFlip,
    this.info,
    this.exampleState = ExampleState.ready,
    this.onRetryExamples,
    this.photo,
  });

  final Flashcard card;
  final bool flipped;
  final VoidCallback onFlip;
  final WordInfo? info;
  final ExampleState exampleState;
  final VoidCallback? onRetryExamples;

  /// The photo of the word, null while it is loading or when it is not here.
  final ui.Image? photo;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: flipped ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
        builder: (context, turn, _) {
          final back = turn >= .5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0011)
              ..rotateY(math.pi * (back ? turn - 1 : turn)),
            // The button below the card does the same for screen readers.
            child: GestureDetector(
              key: const Key('flashcard'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onFlip,
              child: InkCard(
                radius: 24,
                elevation: 6,
                borderWidth: 3,
                padding: EdgeInsets.zero,
                clip: true,
                color: back ? AppColors.softWhite : AppColors.paleGold,
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    key: ValueKey(back),
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: box.hasBoundedHeight
                            ? math.max(0, box.maxHeight - 46)
                            : 0,
                      ),
                      child: back ? _back() : _front(),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  /// The scan's own reading and plural come first; the word bank fills in what
  /// an older photo does not have.
  ({String? reading, String? plural}) get _forms {
    final scanned = splitReading(card.phonetic, word: card.word);
    return (
      reading: scanned.reading ?? info?.reading,
      plural:
          showsPlural(card.language) ? scanned.plural ?? info?.plural : null,
    );
  }

  Widget _front() {
    final phonetic = _forms.reading;
    return Column(
      key: const Key('flashcard-front'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (card.photoNoteId != null) ...[
          FlashcardPhoto(photo: photo, box: card.box),
          const SizedBox(height: 20),
        ],
        _Word(card.word, size: 40),
        if (phonetic != null) ...[
          const SizedBox(height: 6),
          Text(phonetic, textAlign: TextAlign.center, style: _phonetic),
        ],
        const SizedBox(height: 18),
        SizedBox.square(
          dimension: 64,
          child: FittedBox(
            child: WordAudioButton(
              word: card.word,
              languageCode: card.language,
            ),
          ),
        ),
      ],
    );
  }

  Widget _back() {
    final meaning = card.meaning ?? info?.meaning;
    final (reading: phonetic, :plural) = _forms;
    final partOfSpeech = card.partOfSpeech ?? info?.partOfSpeech;
    final examples = info?.examples ?? const <FlashcardExample>[];
    return Column(
      key: const Key('flashcard-back'),
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Word(card.word, size: 24, align: Alignment.centerLeft),
                  if (phonetic != null)
                    Text(phonetic, style: _phonetic.copyWith(fontSize: 15)),
                  if (plural != null)
                    Text(
                      pluralLabel(plural),
                      key: const Key('flashcard-plural'),
                      style: _text.copyWith(fontSize: 16),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            WordAudioButton(word: card.word, languageCode: card.language),
          ],
        ),
        const SizedBox(height: 14),
        if (partOfSpeech != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.ink, width: 1.8),
              ),
              child: Text(
                partOfSpeechLabel(partOfSpeech),
                style: _text.copyWith(fontSize: 13),
              ),
            ),
          ),
        const SizedBox(height: 6),
        // Read out when the card is turned.
        Semantics(
          liveRegion: true,
          child: Text(
            meaning ?? tr('Từ này chưa có nghĩa.'),
            key: const Key('flashcard-meaning'),
            style: _text.copyWith(fontSize: 30),
          ),
        ),
        if (examples.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            tr('Ví dụ'),
            style: _text.copyWith(fontSize: 15, color: AppColors.mutedInk),
          ),
          for (final example in examples) _Example(example),
          const SizedBox(height: 10),
          Text(
            tr('Câu ví dụ và bản dịch: Tatoeba.org, giấy phép CC BY 2.0 FR.'),
            style: _source,
          ),
        ] else if (exampleState == ExampleState.loading) ...[
          const SizedBox(height: 18),
          Text(tr('Đang tìm câu ví dụ…'), style: _phonetic),
        ] else if (exampleState == ExampleState.unavailable) ...[
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                tr('Cần có mạng để xem câu ví dụ.'),
                style: _phonetic.copyWith(fontSize: 15),
              ),
              TextButton(
                key: const Key('flashcard-examples-retry'),
                onPressed: onRetryExamples,
                child: Text(tr('Thử lại')),
              ),
            ],
          ),
        ],
      ],
    );
  }

  static const _text = TextStyle(
    color: AppColors.ink,
    fontFamily: 'Nunito',
    fontWeight: FontWeight.w900,
    height: 1.2,
  );
  static final _phonetic = _text.copyWith(
    color: AppColors.mutedInk,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static final _source = _text.copyWith(
    color: AppColors.mutedInk,
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );
}

/// The word in one line, smaller when it is long.
class _Word extends StatelessWidget {
  const _Word(this.word, {required this.size, this.align = Alignment.center});

  final String word;
  final double size;
  final Alignment align;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: align,
        child: Text(
          word,
          maxLines: 1,
          style: FlashcardFace._text.copyWith(fontSize: size),
        ),
      );
}

class _Example extends StatelessWidget {
  const _Example(this.example);
  final FlashcardExample example;

  @override
  Widget build(BuildContext context) {
    final translation = example.translation;
    final sources = [
      example.sentence,
      if (translation != null) translation,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.ink, width: 1.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: example.before),
                  TextSpan(
                    text: example.word,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      backgroundColor: AppColors.yellow,
                    ),
                  ),
                  TextSpan(text: example.after),
                ],
              ),
              style: FlashcardFace._text.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            if (translation != null) ...[
              const SizedBox(height: 2),
              Text(
                translation.text,
                style: FlashcardFace._phonetic.copyWith(fontSize: 15),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              [for (final text in sources) '#${text.id} ${text.author}']
                  .join(' · '),
              style: FlashcardFace._source,
            ),
          ],
        ),
      ),
    );
  }
}

/// The object cut out of its photo, on a taped print.
class FlashcardPhoto extends StatelessWidget {
  const FlashcardPhoto({super.key, required this.photo, required this.box});

  final ui.Image? photo;
  final NormalizedBoundingBox? box;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: AspectRatio(
          aspectRatio: 1.25,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.ink, width: 2.4),
              boxShadow: const [
                BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: photo == null
                  ? const ColoredBox(
                      color: AppColors.cream,
                      child: Icon(
                        Icons.photo_outlined,
                        size: 44,
                        color: AppColors.mutedInk,
                      ),
                    )
                  : CustomPaint(
                      size: Size.infinite,
                      painter: _CropPainter(photo, box),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.photo, this.box);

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
  bool shouldRepaint(_CropPainter old) => old.photo != photo || old.box != box;
}
