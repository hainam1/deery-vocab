import 'package:capy_vocab/core/routes/app_router.dart';
import 'package:capy_vocab/features/home/presentation/providers/home_provider.dart';
import 'package:capy_vocab/features/home/presentation/screens/home_screen.dart';
import 'package:capy_vocab/shared/navigation/bottom_nav_bar.dart';
import 'package:capy_vocab/shared/navigation/popup_box.dart';
import 'package:capy_vocab/shared/widgets/graph_paper_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  final box = find.byKey(const Key('popup-box'));
  final menu = find.byKey(const Key('side-nav-bar'));
  final phoneBar = find.byKey(const Key('bottom-nav-shell'));

  testWidgets('desktop: a tile opens a box over the page and closes it again',
      (tester) async {
    await _pump(tester, const Size(1440, 900));
    expect(menu, findsOneWidget);
    expect(phoneBar, findsNothing);

    await tester.tap(find.byKey(const Key('side-nav-quests')));
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    expect(tester.getSize(box), const Size(560, 720));
    expect(find.text('page /friends'), findsOneWidget);
    expect(find.text('page /quests'), findsOneWidget);

    // Another tile replaces the box instead of stacking a second one.
    await tester.tap(find.byKey(const Key('side-nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('page /quests'), findsNothing);
    expect(find.text('page /settings'), findsOneWidget);

    await tester.tap(find.byKey(const Key('side-nav-settings')));
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    expect(find.text('page /friends'), findsOneWidget);
  });

  testWidgets('desktop: Esc, a click outside and the close button close a box',
      (tester) async {
    await _pump(tester, const Size(1440, 900));
    final closers = <Future<void> Function()>[
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tapAt(const Offset(1400, 450)),
      () => tester.tap(find.byIcon(Icons.close_rounded)),
    ];
    for (final close in closers) {
      await tester.tap(find.byKey(const Key('side-nav-notifications')));
      await tester.pumpAndSettle();
      expect(box, findsOneWidget);
      await close();
      await tester.pumpAndSettle();
      expect(box, findsNothing);
      expect(find.text('page /friends'), findsOneWidget);
    }
  });

  testWidgets('a box opened by its web address has Home behind it',
      (tester) async {
    final router =
        await _pump(tester, const Size(1440, 900), location: '/settings');
    expect(box, findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    expect(router.state.matchedLocation, '/home');

    router.go('/settings');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1400, 450));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/home');
  });

  testWidgets('a page opened from a box takes the place of the box',
      (tester) async {
    final router = await _pump(tester, const Size(1440, 900));
    router.push('/quests');
    await tester.pumpAndSettle();
    openFromPopupBox(tester.element(find.text('page /quests')), '/pet-shop');
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    expect(find.text('page /pet-shop'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('tablet: box without a side menu', (tester) async {
    final router = await _pump(tester, const Size(820, 1180));
    expect(menu, findsNothing);
    expect(phoneBar, findsOneWidget);
    router.push('/groups');
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    // Only the page underneath has the bottom bar.
    expect(phoneBar, findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(844, 390)]) {
    testWidgets('phone $size: the same page is full screen', (tester) async {
      final router = await _pump(tester, size);
      router.push('/quests');
      await tester.pumpAndSettle();
      expect(box, findsNothing);
      expect(menu, findsNothing);
      expect(find.text('page /friends'), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('page /friends'), findsOneWidget);
    });
  }

  testWidgets('a box follows the window when it is resized', (tester) async {
    final router = await _pump(tester, const Size(390, 844));
    router.push('/quests');
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    expect(find.text('page /friends'), findsOneWidget);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    expect(find.text('page /quests'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('side menu: one row per function, settings at the bottom',
      (tester) async {
    await _pump(tester, const Size(1440, 900));
    final rows = [
      for (final route in [
        'home', 'storage', 'pet-shop', 'friends', //
        'quests', 'solo-arena', 'notifications', 'settings',
      ])
        tester.getRect(find.byKey(Key('side-nav-$route'))),
    ];
    for (var index = 1; index < rows.length; index++) {
      expect(rows[index].left, rows.first.left);
      expect(rows[index].top, greaterThanOrEqualTo(rows[index - 1].bottom));
    }
    expect(rows.last.bottom, greaterThan(850));
  });

  testWidgets('side menu: compact size, unread badge, none on sign-in',
      (tester) async {
    final router = await _pump(tester, const Size(1024, 768), unread: 120);
    expect(tester.getSize(menu).width, AdaptiveNavShell.compactWidth);
    expect(find.text('99+'), findsOneWidget);
    expect(tester.takeException(), isNull);
    router.go('/auth');
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  });
}

class _Page extends StatelessWidget {
  const _Page(this.route);

  final String route;

  @override
  Widget build(BuildContext context) => GraphPaperScaffold(
        body: Column(
          children: [
            IconButton(
              onPressed: () => context.pop(),
              icon: Icon(PopupBoxScope.backIcon(context)),
            ),
            Text('page $route'),
          ],
        ),
        bottomNavigationBar: const BottomNavBar(),
      );
}

Future<GoRouter> _pump(
  WidgetTester tester,
  Size size, {
  String location = '/friends',
  int unread = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      ShellRoute(
        builder: (_, __, child) => RouterNavShell(child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          for (final route in ['/friends', '/pet-shop', '/auth'])
            GoRoute(path: route, builder: (_, __) => _Page(route)),
          for (final route in popupBoxRoutes)
            GoRoute(
              path: route,
              pageBuilder: (context, state) =>
                  popupBoxPage(context, state, child: _Page(route)),
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        homeProvider.overrideWith(
          (ref) => Stream.value(
            HomeState(
              userId: 'box-test-owner',
              displayName: 'Box Test',
              yuzuBalance: 100,
              pendingYuzu: 0,
              streakDays: 0,
              updatedAt: DateTime(2026, 12, 24),
            ),
          ),
        ),
        homeUnreadNotificationsProvider
            .overrideWith((ref) => Stream.value(unread)),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}
