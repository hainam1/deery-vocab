import 'dart:ui' as ui;

import 'package:capy_vocab/features/library/domain/entities/normalized_bounding_box.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/word_card/photo_crop.dart';
import 'package:capy_vocab/features/word_card/word_card.dart';
import 'package:capy_vocab/features/word_card/word_card_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('photoCrop', () {
    const frames = [.5, 1.0, 1.6];
    const photos = [Size(1024, 768), Size(600, 1024), Size(40, 1000)];
    final boxes = [
      null,
      NormalizedBoundingBox(x: 0, y: 0, width: .02, height: .02),
      NormalizedBoundingBox(x: .9, y: .8, width: .1, height: .2),
      NormalizedBoundingBox(x: 0, y: 0, width: 1, height: 1),
      NormalizedBoundingBox(x: .4, y: .1, width: .1, height: .8),
    ];
    test('không méo ảnh và không ra ngoài ảnh', () {
      for (final photo in photos) {
        for (final aspect in frames) {
          for (final box in boxes) {
            final crop = photoCrop(photo, aspect, box);
            expect(crop.width / crop.height, closeTo(aspect, 1e-6));
            expect(crop.left, greaterThanOrEqualTo(0));
            expect(crop.top, greaterThanOrEqualTo(0));
            expect(crop.right, lessThanOrEqualTo(photo.width + 1e-6));
            expect(crop.bottom, lessThanOrEqualTo(photo.height + 1e-6));
          }
        }
      }
    });

    test('món đồ vừa khung nằm trọn trong ảnh cắt', () {
      final crop = photoCrop(const Size(1000, 1000), 1,
          NormalizedBoundingBox(x: .5, y: .4, width: .3, height: .2));
      expect(crop.contains(const Offset(500, 400)), isTrue);
      expect(crop.contains(const Offset(799, 599)), isTrue);
      expect(crop.width, lessThan(1000));
    });
  });

  testWidgets('cách đọc và số nhiều mỗi thứ một dòng, không bị cắt',
      (tester) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
    final image = recorder.endRecording().toImageSync(80, 60);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: WordCard(
              photo: image,
              word: const CardWord(
                word: 'холодильник',
                phonetic: '/xəlɐˈdʲilʲnʲɪk/ (giống đực) · Pl. холодильники',
                meaning: 'tủ lạnh',
              ),
              look: 0,
              closeUp: false,
              loadout: const {'pet': 'pet_cat'},
            ),
          ),
        ),
      ),
    ));
    for (final line in [
      '/xəlɐˈdʲilʲnʲɪk/ (giống đực)',
      'Số nhiều: холодильники',
    ]) {
      final box = tester.getRect(find
          .ancestor(of: find.text(line), matching: find.byType(FittedBox))
          .first);
      final text = tester.getRect(find.text(line));
      expect(text.width, lessThanOrEqualTo(box.width + .1));
      expect(text.height, greaterThan(4));
    }
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(390, 844), Size(320, 568), Size(560, 720)]) {
    testWidgets('đổi từ, màu và khung ngay trên thẻ ở ${size.width}',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
      final image = recorder.endRecording().toImageSync(80, 60);
      final box = NormalizedBoundingBox(x: .1, y: .1, width: .4, height: .4);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            petLoadoutProvider.overrideWithValue(const {'pet': 'pet_cat'}),
            cardPhotoProvider('note').overrideWith((_) async => (
                  image: image,
                  words: [
                    CardWord(
                      word: 'extraordinarily long word',
                      phonetic: '/ɪkˈstrɔːdnrəli lɒŋ wɜːd/',
                      meaning: 'một nghĩa rất dài để xem thẻ có bị tràn không',
                      box: box,
                    ),
                    const CardWord(word: 'cup', meaning: 'cái cốc'),
                  ],
                )),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: size, disableAnimations: true),
              child: const WordCardScreen(photoNoteId: 'note', word: 'cup'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      WordCard card() => tester.widget(find.byType(WordCard));
      expect(card().word.word, 'cup');
      // Without a box there is nothing to crop to.
      expect(find.byKey(const Key('word-card-close-up')), findsNothing);

      Future<void> tap(String key) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.pump();
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
      }

      await tap('word-card-word-0');
      expect(card().word.box, box);
      expect(card().closeUp, isTrue);
      await tap('word-card-close-up');
      expect(card().closeUp, isFalse);
      await tap('word-card-look-3');
      expect(card().look, 3);
      expect(find.text('Ảnh chỉ rời máy khi bạn bấm chia sẻ.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
