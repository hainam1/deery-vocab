import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:capy_vocab/features/home/presentation/providers/daily_lesson_provider.dart';
import 'package:capy_vocab/features/home/presentation/widgets/monthly_lesson_route_map.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/learning_map_art.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Finder node(int day, {int month = 10, int year = 2026}) => find.byKey(Key(
    'home-lesson-node-$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}'));

Future<void> openMap(WidgetTester tester, DateTime today,
    {DateTime? anchor, ValueChanged<DailyLessonNode>? onOpen}) async {
  final overview = buildDailyLessonOverview(
    snapshots: const [],
    selection: HomeLessonMapSelection(
        period: LessonMapPeriod.month, anchorDay: anchor ?? today),
    boundary: const AccountDayBoundary(Duration.zero),
    now: today,
    dailyTarget: 10,
  );
  await tester.pumpWidget(MaterialApp(
      // The scenery never stops moving, so it is held still to settle.
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: Scaffold(
          body: Padding(
        padding: const EdgeInsets.all(12),
        child: MonthlyLessonRouteMap(
            key: ValueKey(anchor ?? today),
            nodes: overview.nodes,
            today: today,
            onOpen: onOpen ?? (_) {}),
      ))));
  await tester.pumpAndSettle();
}

void main() {
  // The place of the theme button depends on the real width of its name.
  setUpAll(() => (FontLoader('Nunito')
        ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf')))
      .load());

  for (final (width, scale, between) in const [
    // As wide as the map of a phone with 360 px.
    (314.0, 1.0, true),
    (390.0, 1.0, true),
    (1200.0, 1.0, true),
    (390.0, 2.0, true),
    (314.0, 2.0, false),
  ]) {
    testWidgets('the theme button at $width px, text $scale', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await openMap(tester, DateTime.utc(2026, 10, 8));
      Rect rect(String key) => tester.getRect(find.byKey(Key(key)));
      final theme = rect('home-map-change-theme');
      final previous = rect('home-monthly-map-previous');
      final next = rect('home-monthly-map-next');
      if (between) {
        expect(theme.center.dy, previous.center.dy);
        expect(theme.left, greaterThan(previous.right));
        expect(theme.right, lessThan(next.left));
        expect(theme.center.dx, closeTo((previous.left + next.right) / 2, .01));
        expect(
            tester
                .renderObject<RenderParagraph>(find.descendant(
                    of: find.text('Đổi bản đồ'),
                    matching: find.byType(RichText)))
                .didExceedMaxLines,
            isFalse);
      } else {
        expect(theme.top, greaterThan(previous.bottom));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'current cycle ends today and arrows move exactly seven calendar days',
      (tester) async {
    DailyLessonNode? opened;
    await openMap(tester, DateTime.utc(2026, 10, 8),
        onOpen: (day) => opened = day);
    expect(node(14).hitTestable(), findsOneWidget);
    final background = find.byKey(const Key('home-map-background'));
    expect(tester.widget<LearningMapArt>(background).mapId, 'map_forest');
    final landscapeSize = tester.getSize(background);
    final topPosition = tester.getTopLeft(node(14));
    final bottomPosition = tester.getTopLeft(node(8));
    expect(node(8), findsOneWidget);
    expect(find.byType(StickerButton), findsNWidgets(10));
    for (var day = 9; day <= 14; day++) {
      expect(tester.widget<StickerButton>(node(day)).surfaceColor,
          const Color(0xFFF1F1EE));
      expect(tester.widget<StickerButton>(node(day)).onPressed, isNull);
      expect(find.text('$day/10'), findsOneWidget);
    }
    expect(tester.widget<StickerButton>(node(8)).surfaceColor,
        AppColors.softWhite);
    expect(node(1), findsNothing);
    expect(find.text('8/10'), findsOneWidget);
    final previous = find.byKey(const Key('home-monthly-map-previous'));
    final next = find.byKey(const Key('home-monthly-map-next'));
    expect(tester.widget<StickerButton>(next).onPressed, isNull);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.byType(StickerButton), findsNWidgets(10));
    expect(node(8), findsNothing);
    expect(tester.widget<LearningMapArt>(background).mapId, 'map_forest');
    expect(tester.getSize(background), landscapeSize);
    expect(tester.getTopLeft(node(7)), topPosition);
    expect(tester.getTopLeft(node(1)), bottomPosition);
    for (var day = 1; day <= 7; day++) {
      expect(node(day), findsOneWidget);
      expect(find.text('$day/10'), findsOneWidget);
    }
    expect(
        tester.getTopLeft(node(7)).dy, lessThan(tester.getTopLeft(node(1)).dy));
    expect(tester.widget<StickerButton>(previous).onPressed, isNull);
    expect(node(1).hitTestable(), findsOneWidget);
    await tester.tap(node(1));
    expect(opened?.day, DateTime.utc(2026, 10, 1));
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(node(14).hitTestable(), findsOneWidget);
    expect(node(1), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('past months paginate correctly including leap February',
      (tester) async {
    for (final sample in [
      (2026, 9, 30),
      (2027, 2, 28),
      (2028, 2, 29),
      (2026, 10, 31)
    ]) {
      final anchor = DateTime.utc(sample.$1, sample.$2);
      await openMap(tester, DateTime.utc(sample.$1, sample.$2 + 1, 8),
          anchor: anchor);
      expect(find.byType(StickerButton), findsNWidgets(10));
      expect(node(sample.$3 - 6, month: sample.$2, year: sample.$1),
          findsOneWidget);
      expect(node(sample.$3, month: sample.$2, year: sample.$1).hitTestable(),
          findsOneWidget);
      final next = find.byKey(const Key('home-monthly-map-next'));
      expect(tester.widget<StickerButton>(next).onPressed, isNull);
      await tester.tap(find.byKey(const Key('home-monthly-map-previous')));
      await tester.pumpAndSettle();
      expect(find.byType(StickerButton), findsNWidgets(10));
      expect(
          node(((sample.$3 - 1) ~/ 7) * 7, month: sample.$2, year: sample.$1)
              .hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  for (final size in const [Size(320, 568), Size(360, 800), Size(430, 932)]) {
    testWidgets('all seven stops fit without an inner scroll at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openMap(tester, DateTime.utc(2026, 10, 7));
      final viewport = find.byKey(const Key('home-monthly-map-viewport'));
      expect(find.descendant(of: viewport, matching: find.byType(Scrollable)),
          findsNothing);
      for (var day = 1; day <= 7; day++) {
        expect(node(day).hitTestable(), findsOneWidget);
        expect(tester.getSize(node(day)).width, greaterThanOrEqualTo(48));
      }
      final map = tester.getRect(find.byKey(const Key('home-lesson-map-grid')));
      expect(tester.getBottomLeft(find.text('1/10')).dy, lessThan(map.bottom));
      expect(tester.getTopLeft(find.byIcon(Icons.location_on_rounded)).dy,
          greaterThanOrEqualTo(map.top));
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('seven-day navigation remains bounded at text scale $scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await openMap(tester, DateTime.utc(2026, 10, 31));
      expect(
          tester
              .getSize(find.byKey(const Key('home-monthly-map-viewport')))
              .height,
          lessThanOrEqualTo(800 - 110));
      final previous = find.byKey(const Key('home-monthly-map-previous'));
      for (var i = 0; i < 4; i++) {
        await tester.tap(previous);
        await tester.pumpAndSettle();
      }
      expect(node(7).hitTestable(), findsOneWidget);
      expect(node(1), findsOneWidget);
      expect(tester.widget<StickerButton>(previous).onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
