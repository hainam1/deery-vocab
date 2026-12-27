import 'package:capy_vocab/features/guide/guide_button.dart';
import 'package:capy_vocab/features/guide/guide_pages.dart';
import 'package:capy_vocab/features/guide/guide_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Future<void> _open(
  WidgetTester tester,
  GuidePage page, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    initialLocation: '/page',
    routes: [
      GoRoute(
        path: '/page',
        builder: (_, __) => Scaffold(body: Center(child: GuideButton(page))),
      ),
      GoRoute(
        path: '/guide',
        builder: (_, state) => GuideScreen(
          initialPage: GuidePage.byName(state.uri.queryParameters['page']),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester
      .pumpWidget(MaterialApp.router(key: UniqueKey(), routerConfig: router));
  await tester.tap(find.byKey(const Key('open-guide')));
  await tester.pumpAndSettle();
}

void main() {
  for (final page in GuidePage.values) {
    testWidgets('the button of ${page.name} opens the guide at that page',
        (tester) async {
      await _open(tester, page);
      expect(find.text(page.summary), findsOneWidget);
      for (final item in page.items) {
        await tester.scrollUntilVisible(find.text(item.text), 120,
            scrollable: find.descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable)));
      }
      await tester.tap(find.byKey(const Key('guide-back')));
      await tester.pumpAndSettle();
      expect(find.byType(GuideScreen), findsNothing);
    });
  }

  testWidgets('next goes through all five pages', (tester) async {
    await _open(tester, GuidePage.home, size: const Size(390, 2400));
    for (final page in GuidePage.values.skip(1)) {
      await tester.tap(find.byKey(const Key('guide-next')));
      await tester.pumpAndSettle();
      expect(find.text(page.summary), findsOneWidget);
    }
    expect(find.byKey(const Key('guide-next')), findsNothing);
  });

  test('an unknown address opens the first page', () {
    expect(GuidePage.byName('nothing'), GuidePage.home);
    expect(GuidePage.byName(null), GuidePage.home);
  });

  for (final (size, scale) in [
    (const Size(320, 4000), 1.0),
    (const Size(320, 9000), 2.0),
    (const Size(1200, 3000), 1.0),
  ]) {
    testWidgets('fits ${size.width.toInt()}px with text $scale',
        (tester) async {
      for (final page in GuidePage.values) {
        await _open(tester, page, size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: page.name);
      }
    });
  }
}
