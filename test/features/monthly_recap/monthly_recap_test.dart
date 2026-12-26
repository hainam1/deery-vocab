import 'package:capy_vocab/features/monthly_recap/monthly_recap.dart';
import 'package:capy_vocab/features/monthly_recap/monthly_recap_screen.dart';
import 'package:capy_vocab/features/monthly_recap/recap_slides.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/shared/share/share_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _look = {'pet': 'pet_capy', 'background': 'bg_meadow'};

MonthlyRecap _recap({int words = 0, String? rival, int wins = 0}) =>
    MonthlyRecap.fromJson({
      'words': words,
      'lessons': words ~/ 10,
      'study_days': words == 0 ? 0 : 12,
      'best_day': words == 0 ? null : {'day': '2026-12-03', 'words': 40},
      'wins': wins,
      'losses': rival == null ? 0 : 3,
      'rival': rival == null
          ? null
          : {'name': rival, 'avatar_url': '', 'lost': 3, 'won': 0},
      'coins': words == 0 ? 0 : 230,
      'hunts': 0,
    });

const RecapThing _thing = (
  word: 'cup',
  meaning: 'cái cốc',
  photos: 3,
  allPhotos: 9,
  picture: null,
);

Future<List<DateTime>> _open(
  WidgetTester tester,
  MonthlyRecap recap, {
  RecapThing? thing,
  Size size = const Size(390, 1400),
}) async {
  final asked = <DateTime>[];
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      shopOwnerProvider.overrideWithValue('me'),
      petLoadoutProvider.overrideWithValue(_look),
      recapLoaderProvider.overrideWithValue((month) async {
        asked.add(month);
        return recap;
      }),
      recapThingProvider.overrideWith((ref, month) async => thing),
    ],
    child: MaterialApp(home: MonthlyRecapScreen(now: DateTime(2026, 12, 24))),
  ));
  await tester.pumpAndSettle();
  return asked;
}

Finder _key(String key) => find.byKey(Key(key));

void main() {
  test('the first week still shows the finished month', () {
    expect(recapMonth(DateTime(2027, 1, 3)), DateTime(2026, 12));
    expect(recapMonth(DateTime(2027, 1, 8)), DateTime(2027));
  });

  test('photos are counted, not repetitions inside one photo', () {
    ({String photoId, String word, String meaning}) entry(
            String photo, String word) =>
        (photoId: photo, word: word, meaning: 'x');
    final best = mostPhotographed([
      entry('1', 'plate'),
      entry('1', 'plate'),
      entry('1', 'Cup'),
      entry('2', 'cup '),
      entry('3', ' '),
    ])!;
    expect((best.word, best.photos, best.photoId), ('Cup', 2, '2'));
    expect(mostPhotographed([]), isNull);
  });

  testWidgets('walks through the pictures', (tester) async {
    await _open(tester, _recap(words: 120, rival: 'Minh'), thing: _thing);
    expect(find.text('120 từ'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    for (final fact in ['12/31', 'cup', 'Minh', '230 xu']) {
      await tester.tap(_key('recap-next'));
      await tester.pumpAndSettle();
      expect(find.text(fact), findsOneWidget);
    }
    expect(tester.widget<IconButton>(_key('recap-next')).onPressed, isNull);
    expect(_key('share-picture'), findsOneWidget);
  });

  testWidgets('an empty month shares nothing', (tester) async {
    await _open(tester, _recap());
    expect(find.byType(SharePicture), findsNothing);
    expect(find.textContaining('Tháng này còn trống'), findsOneWidget);
  });

  testWidgets('months go back one year and never ahead', (tester) async {
    final asked = await _open(tester, _recap());
    expect(
        tester.widget<IconButton>(_key('recap-next-month')).onPressed, isNull);
    for (var i = 0; i < 11; i++) {
      await tester.tap(_key('recap-previous-month'));
      await tester.pumpAndSettle();
    }
    expect(asked.last, DateTime(2026));
    expect(tester.widget<IconButton>(_key('recap-previous-month')).onPressed,
        isNull);
  });

  testWidgets('every picture and screen width fits', (tester) async {
    for (final recap in [
      _recap(words: 98765, rival: 'Minh Nguyễn Trần Tên Rất Là Dài'),
      _recap(words: 5, wins: 7),
    ]) {
      final slides = recapSlides(
        recap: recap,
        thing: _thing,
        month: DateTime(2026, 2),
        loadout: _look,
      );
      expect(slides, hasLength(5));
      for (final slide in slides) {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: SizedBox(width: 360, height: 640, child: slide),
          ),
        ));
        expect(tester.takeException(), isNull);
      }
    }
    for (final width in [320.0, 390.0, 1440.0]) {
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _recap(words: 120), size: Size(width, 1400));
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });
}
