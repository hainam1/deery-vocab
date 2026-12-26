import 'dart:math';

import 'package:capy_vocab/core/theme/app_theme.dart';
import 'package:capy_vocab/features/home/presentation/widgets/home_fun_card.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:capy_vocab/features/solo_arena/presentation/widgets/home_arena_card.dart';
import 'package:capy_vocab/shared/widgets/entry_tile.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  Future<GoRouter> pump(
    WidgetTester tester,
    Widget card,
    double width, {
    double textScale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 1600);
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(body: SingleChildScrollView(child: card)),
      ),
      GoRoute(
        path: '/word-game/:game',
        builder: (_, state) =>
            Scaffold(body: Text('Own ${state.pathParameters['game']}')),
      ),
      GoRoute(
        path: '/flashcards',
        builder: (_, __) => const Scaffold(body: Text('FlashcardScreen')),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        arenaSetupProvider.overrideWith((_) => const ArenaSetup()),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return router;
  }

  for (final width in [320.0, 360.0, 760.0, 1200.0]) {
    testWidgets('arena: six equal games, then two halves at $width',
        (tester) async {
      await pump(tester, const HomeArenaCard(), width);
      expect(ArenaGame.playable, hasLength(6));
      expect(find.byKey(const Key('home-arena-play-chain')), findsNothing);
      final tiles = find.byType(EntryTile);
      expect(tiles, findsNWidgets(8));
      final rects = [for (var i = 0; i < 8; i++) tester.getRect(tiles.at(i))];
      expect(
        {for (final rect in rects.take(6)) rect.width.round()},
        hasLength(1),
        reason: 'no odd game in the last row',
      );
      expect(rects[6].width, moreOrLessEquals(rects[7].width));
      expect(rects[6].top, rects[7].top);
      expect(rects[6].left, moreOrLessEquals(rects[0].left));
      final rightEdge = rects.take(6).map((rect) => rect.right).reduce(max);
      expect(rects[7].right, moreOrLessEquals(rightEdge));
      expect(find.byType(StickerButton), findsNothing,
          reason: 'no button competes with the main ones');

      // The whole tile opens the game.
      final tile = find.byKey(const Key('home-arena-play-truefalse'));
      await tester.tapAt(tester.getRect(tile).topRight + const Offset(-20, 8));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-arena-bot-truefalse')), findsOneWidget);
    });
  }

  for (final card in const [HomeFunCard(), HomeArenaCard()]) {
    testWidgets('${card.runtimeType}: names fit with large letters',
        (tester) async {
      await pump(tester, card, 360, textScale: 1.8);
      final tiles = find.byType(EntryTile);
      // The flashcards fill the first row of the fun corner.
      final first = card is HomeFunCard ? 1 : 0;
      final rects = [
        for (var i = first; i < first + 3; i++) tester.getRect(tiles.at(i)),
      ];
      expect(rects[0].top, rects[1].top);
      expect(rects[2].top, greaterThan(rects[0].bottom));
    });
  }

  testWidgets('arena: a game can be practised with own words', (tester) async {
    await pump(tester, const HomeArenaCard(), 390);
    await tester.tap(find.byKey(const Key('home-arena-play-pairs')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-arena-own-pairs')));
    await tester.pumpAndSettle();
    expect(find.text('Own pairs'), findsOneWidget);
  });

  testWidgets('arena: a screen reader can press play', (tester) async {
    await pump(tester, const HomeArenaCard(), 360);
    final semantics = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('${ArenaGame.quiz.label}: Chơi')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  for (final width in [320.0, 760.0, 1200.0]) {
    testWidgets('fun corner: flashcards over six equal tiles at $width',
        (tester) async {
      await pump(tester, const HomeFunCard(), width);
      final tiles = find.byType(EntryTile);
      expect(tiles, findsNWidgets(7));
      final rects = [for (var i = 0; i < 7; i++) tester.getRect(tiles.at(i))];
      expect(
        {for (final rect in rects.skip(1)) rect.width.round()},
        hasLength(1),
        reason: 'no odd tile in the last row',
      );
      expect(rects[0].left, moreOrLessEquals(rects[1].left));
      expect(
        rects[0].right,
        moreOrLessEquals(rects.skip(1).map((rect) => rect.right).reduce(max)),
      );
      await tester.tap(find.byKey(const Key('home-fun-flashcards')));
      await tester.pumpAndSettle();
      expect(find.text('FlashcardScreen'), findsOneWidget);
    });
  }
}
