import 'dart:async';

import 'package:capy_vocab/core/routes/app_router.dart';
import 'package:capy_vocab/core/services/web_update/web_update.dart';
import 'package:capy_vocab/features/settings/presentation/providers/cloud_backup_consent_provider.dart';
import 'package:capy_vocab/shared/widgets/web_update_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Tab extends WebTab {
  String? published = '1';
  bool hidden = false;
  int checks = 0;
  int asked = 0;
  final loaded = <String>[];
  final changes = StreamController<bool>.broadcast(sync: true);

  void hide(bool value) => changes.add(hidden = value);

  @override
  bool get isHidden => hidden;
  @override
  Stream<bool> get hiddenChanges => changes.stream;
  @override
  Future<String?> publishedBuild() async {
    checks++;
    return published;
  }

  @override
  bool reloadOnceFor(String build) {
    if (loaded.contains(build)) return false;
    loaded.add(build);
    return true;
  }

  @override
  void reload() => asked++;
}

void main() {
  late _Tab tab;
  late GoRouter router;
  late StreamController<int?> unsent;

  Future<void> start(WidgetTester tester, {String build = '1'}) async {
    tab = _Tab();
    unsent = StreamController<int?>.broadcast();
    final root = GlobalKey<NavigatorState>();
    Widget page(String name) => Scaffold(
          body: ListView(children: [
            Text(name),
            const TextField(key: Key('field')),
          ]),
        );
    router = GoRouter(
      navigatorKey: root,
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/flashcards', builder: (_, __) => page('cards')),
        ShellRoute(
          builder: (context, _, child) => WebUpdateBar(
            show: webUpdateRoutes.contains(openRoutes(context).lastOrNull),
            child: child,
          ),
          routes: [
            for (final path in [...webUpdateRoutes, '/quests', '/lesson'])
              GoRoute(path: path, builder: (_, __) => page(path)),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(unsent.close);
    addTearDown(tab.changes.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        photoSyncPendingProvider.overrideWith((_) async* {
          yield 0;
          yield* unsent.stream;
        }),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) => WebUpdateRuntime(
          router: router,
          tab: tab,
          build: build,
          now: tester.binding.clock.now,
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// A new version, seen and settled on all servers.
  Future<void> publish(WidgetTester tester, [String build = '2']) async {
    tab.published = build;
    await tester.pump(WebUpdateRuntime.checkEvery);
    await tester.pump(WebUpdateRuntime.settleTime);
    await tester.pumpAndSettle();
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    await tester.pump(Duration(seconds: seconds));
    await tester.pumpAndSettle();
  }

  final bar = find.byKey(const Key('web-update-bar'));

  testWidgets('nothing happens without a build number', (tester) async {
    await start(tester, build: '');
    tab
      ..published = '2'
      ..hide(true);
    await wait(tester, 1200);
    expect(tab.checks, 0);
    expect(tab.loaded, isEmpty);
    expect(bar, findsNothing);
  });

  testWidgets('the same version stays, a newer one waits for a good moment',
      (tester) async {
    await start(tester);
    tab.hide(true);
    await wait(tester, 1200);
    tab.hide(false);
    await wait(tester, 1);
    expect(tab.loaded, isEmpty);

    tab.published = '2';
    await tester.pump(WebUpdateRuntime.checkEvery);
    await wait(tester, 5);
    // Not all servers may have it yet.
    router.go('/friends');
    await wait(tester, 2);
    expect(tab.loaded, isEmpty);
    expect(bar, findsNothing);

    await tester.pump(WebUpdateRuntime.settleTime);
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    expect(tab.loaded, isEmpty, reason: 'the person is reading this page');

    router.go('/storage');
    await wait(tester, 1);
    expect(tab.loaded, ['2']);
  });

  testWidgets('a tab left alone changes, a short look away does not',
      (tester) async {
    await start(tester);
    await publish(tester);
    tab.hide(true);
    await wait(tester, 10);
    tab.hide(false);
    await wait(tester, 60);
    expect(tab.loaded, isEmpty);
    tab.hide(true);
    await wait(tester, 31);
    expect(tab.loaded, ['2']);
  });

  testWidgets('a version found while the tab is hidden is loaded there',
      (tester) async {
    await start(tester);
    tab.hide(true);
    await publish(tester);
    expect(tab.loaded, ['2']);
    // Once: a server that still sends old files must not make a loop.
    await wait(tester, 3600);
    expect(tab.loaded, ['2']);
    await publish(tester, '3');
    expect(tab.loaded, ['2', '3']);
  });

  testWidgets('a release that was taken back is forgotten', (tester) async {
    await start(tester);
    await publish(tester);
    expect(bar, findsOneWidget);
    tab.published = '1';
    await tester.pump(WebUpdateRuntime.checkEvery);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    router.go('/friends');
    await wait(tester, 2);
    expect(tab.loaded, isEmpty);
  });

  testWidgets('no answer changes nothing', (tester) async {
    await start(tester);
    tab.published = null;
    await wait(tester, 1200);
    expect(bar, findsNothing);
  });

  testWidgets('never during a lesson, a page on top or a dialog',
      (tester) async {
    await start(tester);
    await publish(tester);
    Future<void> away(String reason) async {
      tab.hide(true);
      await wait(tester, 60);
      expect(tab.loaded, isEmpty, reason: reason);
      tab.hide(false);
      await wait(tester, 1);
      expect(tab.loaded, isEmpty, reason: reason);
    }

    router.go('/lesson');
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await away('lesson');

    router.go('/lesson');
    unawaited(router.push('/flashcards'));
    await tester.pumpAndSettle();
    await away('flashcards');
    router.pop();

    // Back on a main page without loading, to open things there.
    tab.loaded.add('2');
    router.go('/home');
    await wait(tester, 1);
    tab.loaded.clear();
    unawaited(router.push('/quests'));
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await away('box over Home');
    router.pop();
    await tester.pumpAndSettle();

    unawaited(showDialog<void>(
      context: tester.element(find.text('/home')),
      builder: (_) => const Dialog(child: Text('question')),
    ));
    await tester.pumpAndSettle();
    await away('dialog');
  });

  testWidgets('waits for typing, open work and photos on their way',
      (tester) async {
    await start(tester);
    await publish(tester);
    Future<void> away(Object? expected, String reason) async {
      tab.hide(true);
      await wait(tester, 60);
      expect(tab.loaded, expected, reason: reason);
      tab.hide(false);
      await wait(tester, 1);
    }

    await tester.tap(find.byKey(const Key('field')));
    await tester.pump();
    await away(isEmpty, 'typing');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();

    unsent.add(2);
    await tester.pumpAndSettle();
    await away(isEmpty, 'two photos are not sent');
    tab.hide(true);
    await wait(tester, 60);
    unsent.add(0);
    await tester.pumpAndSettle();
    expect(tab.loaded, ['2'], reason: 'sent while hidden');
  });

  testWidgets('open work holds the tab until it is gone', (tester) async {
    Future<void> show({required bool when}) => tester.pumpWidget(
          HoldWebUpdate(when: when, child: const SizedBox()),
        );
    await show(when: false);
    expect(HoldWebUpdate.active, isFalse);
    await show(when: true);
    expect(HoldWebUpdate.active, isTrue);
    await show(when: false);
    expect(HoldWebUpdate.active, isFalse);
    await show(when: true);
    await tester.pumpWidget(const SizedBox());
    expect(HoldWebUpdate.active, isFalse);
  });

  testWidgets('the bar updates now or goes away', (tester) async {
    await start(tester);
    await publish(tester);
    expect(find.text('Có bản mới'), findsOneWidget);
    await tester.tap(find.byKey(const Key('web-update-now')));
    await tester.pumpAndSettle();
    expect(tab.asked, 1);
    await tester.tap(find.byKey(const Key('web-update-later')));
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
  });
}
