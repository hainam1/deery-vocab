import 'dart:async';

import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/scene_sound/scene_sound_button.dart';
import 'package:capy_vocab/features/scene_sound/scene_sound_controller.dart';
import 'package:capy_vocab/features/scene_sound/scene_sounds.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_scene_sound_player.dart';

const _settled = SceneSoundController.settle;

class _Shop extends Fake implements ShopGateway {
  @override
  Future<ShopState> load(String ownerId) async => ShopState.fromJson({
        'user_id': ownerId,
        'balance': 0,
        'loadout': <String, String>{},
        'items': <Object>[],
      }, ownerId: ownerId);
}

/// Counts how often the picture around the button is built.
var _pictures = 0;

class _Picture extends StatelessWidget {
  const _Picture({required this.button});
  final SceneSoundButton button;

  @override
  Widget build(BuildContext context) {
    _pictures++;
    return button;
  }
}

void main() {
  late FakeSceneSoundPlayer player;
  late int players;
  final owner = StateProvider<String?>((_) => 'owner-1');

  setUp(() {
    player = FakeSceneSoundPlayer();
    players = 0;
    SharedPreferences.setMockInitialValues({});
  });

  /// The scenery on the shop stage.
  final stage = ValueNotifier<(SceneSoundChoice, String)>(
      (SceneSoundChoice.background, 'bg_meadow'));

  Future<GoRouter> pump(WidgetTester tester, {String at = '/home'}) async {
    stage.value = (SceneSoundChoice.background, 'bg_meadow');
    final router = GoRouter(initialLocation: at, routes: [
      ShellRoute(
        // The real pages draw what the shop says, so it is always asked.
        builder: (_, __, child) => Consumer(builder: (_, ref, __) {
          ref.watch(petLoadoutProvider);
          return Scaffold(body: child);
        }),
        routes: [
          for (final path in ['/home', '/settings'])
            GoRoute(
              path: path,
              pageBuilder: (_, state) => MaterialPage(
                key: state.pageKey,
                name: state.matchedLocation,
                child: const Column(children: [
                  _Picture(
                    button: SceneSoundButton(
                      key: Key('pet'),
                      kind: SceneSoundChoice.background,
                      sceneryId: 'bg_beach',
                    ),
                  ),
                  SceneSoundButton(
                    key: Key('map'),
                    kind: SceneSoundChoice.map,
                    sceneryId: 'map_tet',
                  ),
                ]),
              ),
            ),
          GoRoute(
            path: '/shop',
            builder: (_, __) => ValueListenableBuilder(
              valueListenable: stage,
              builder: (_, shown, __) => SceneSoundButton(
                key: const Key('stage'),
                kind: shown.$1,
                sceneryId: shown.$2,
                anyChoice: true,
              ),
            ),
          ),
          GoRoute(path: '/friends', builder: (_, __) => const Text('FRIENDS')),
        ],
      ),
      GoRoute(path: '/lesson', builder: (_, __) => const Text('LESSON')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        shopGatewayProvider.overrideWithValue(_Shop()),
        shopOwnerProvider.overrideWith((ref) => ref.watch(owner)),
        sceneSoundPlayerProvider.overrideWith((_) {
          players++;
          return player;
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.pump(_settled);
    return router;
  }

  Future<void> tap(WidgetTester tester, String button) async {
    await tester.tap(find.byKey(Key(button)));
    await tester.pumpAndSettle();
  }

  /// Leaves time for the page to change and the sound to follow.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(_settled);
  }

  Future<String?> saved() async => (await SharedPreferences.getInstance())
      .getString(SceneSoundController.key);

  testWidgets('off by default, and then not even a player is made',
      (tester) async {
    final router = await pump(tester);
    router.go('/shop');
    await settle(tester);
    stage.value = (SceneSoundChoice.map, 'map_snow');
    await settle(tester);
    router.go('/home');
    await settle(tester);
    expect(players, 0);
    expect(player.asked, isEmpty);
    expect(await saved(), isNull);
  });

  testWidgets('one sound at a time, and the choice is remembered',
      (tester) async {
    await pump(tester);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Bật âm thanh'), findsNWidgets(2));
    final pictures = _pictures;

    await tap(tester, 'pet');
    expect(player.playing, 'waves');
    expect(await saved(), 'background');
    expect(find.bySemanticsLabel('Tắt âm thanh'), findsOneWidget);

    await tap(tester, 'map');
    expect(player.playing, 'tet');
    expect(await saved(), 'map');
    expect(find.bySemanticsLabel('Tắt âm thanh'), findsOneWidget);

    await tap(tester, 'map');
    expect(player.playing, isNull);
    expect(await saved(), 'off');
    expect(find.bySemanticsLabel('Bật âm thanh'), findsNWidgets(2));
    expect(_pictures, pictures, reason: 'the picture is not built again');
    semantics.dispose();
  });

  testWidgets('the next start begins with the remembered choice',
      (tester) async {
    SharedPreferences.setMockInitialValues({SceneSoundController.key: 'map'});
    await pump(tester);
    expect(player.playing, 'tet');
    expect(player.asked, ['tet']);
  });

  testWidgets('an unknown remembered choice is off', (tester) async {
    SharedPreferences.setMockInitialValues({SceneSoundController.key: 'loud'});
    await pump(tester);
    expect(players, 0);
  });

  testWidgets('the shop follows its stage, but not every quick look',
      (tester) async {
    await pump(tester, at: '/shop');
    await tap(tester, 'stage');
    expect(player.playing, 'meadow');
    expect(await saved(), 'background');

    for (final id in ['bg_snow', 'bg_cafe', 'bg_tet']) {
      stage.value = (SceneSoundChoice.background, id);
      await tester.pump(const Duration(milliseconds: 200));
      expect(player.playing, isNull);
    }
    await tester.pump(_settled - const Duration(milliseconds: 1));
    expect(player.asked, ['meadow']);
    await tester.pump(const Duration(milliseconds: 1));
    expect(player.asked, ['meadow', 'tet']);
    expect(player.playing, 'tet');

    // The same sound goes on for another picture of the same place.
    final stops = player.stops;
    stage.value = (SceneSoundChoice.map, 'map_tet');
    await settle(tester);
    expect(player.playing, 'tet');
    expect(player.stops, stops);
    expect(await saved(), 'background');

    // Switched on again while a map is shown.
    await tap(tester, 'stage');
    expect(player.playing, isNull);
    await tap(tester, 'stage');
    expect(player.playing, 'tet');
    expect(await saved(), 'map');
  });

  testWidgets('a clip that answers late stays quiet', (tester) async {
    await pump(tester, at: '/shop');
    final late = player.slow['meadow'] = Completer();
    await tap(tester, 'stage');
    stage.value = (SceneSoundChoice.background, 'bg_snow');
    await settle(tester);
    expect(player.playing, 'snow');
    late.complete();
    await tester.pump();
    expect(player.playing, 'snow');

    final off = player.slow['pool'] = Completer();
    stage.value = (SceneSoundChoice.background, 'bg_pool');
    await settle(tester);
    expect(player.asked.last, 'pool');
    await tap(tester, 'stage');
    off.complete();
    await tester.pump();
    expect(player.playing, isNull);
  });

  testWidgets('a broken clip is quiet and tried again on the next visit',
      (tester) async {
    final router = await pump(tester);
    final broken = player.slow['waves'] = Completer();
    await tap(tester, 'pet');
    broken.completeError(StateError('offline'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(player.playing, isNull);
    player.slow.clear();
    router.go('/friends');
    await settle(tester);
    router.go('/home');
    await settle(tester);
    expect(player.playing, 'waves');
  });

  testWidgets('silent on other pages, back with the page', (tester) async {
    final router = await pump(tester);
    await tap(tester, 'pet');
    // Another tab, a box beside the page, and a page over the whole app.
    for (final away in ['/friends', '/settings', '/lesson']) {
      if (away == '/friends') {
        router.go(away);
      } else {
        unawaited(router.push(away));
      }
      await settle(tester);
      expect(player.playing, isNull, reason: away);
      away == '/friends' ? router.go('/home') : router.pop();
      await settle(tester);
      expect(player.playing, 'waves', reason: 'back from $away');
    }
  });

  testWidgets('the Home page behind a box opened by its address is silent',
      (tester) async {
    SharedPreferences.setMockInitialValues({SceneSoundController.key: 'map'});
    await pump(tester, at: '/settings');
    expect(find.byKey(const Key('map')), findsOneWidget);
    expect(players, 0);
  });

  testWidgets('silent while the app is hidden and after signing out',
      (tester) async {
    await pump(tester);
    await tap(tester, 'map');
    final binding = tester.binding;
    addTearDown(() =>
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    Future<void> app(AppLifecycleState state) async {
      binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
      await tester.pump(_settled);
    }

    // A window beside the browser took the keyboard: still in view.
    await app(AppLifecycleState.inactive);
    expect(player.playing, 'tet');
    await app(AppLifecycleState.hidden);
    expect(player.playing, isNull);
    // Some browsers report the lost keyboard after the hidden tab.
    await app(AppLifecycleState.inactive);
    expect(player.playing, isNull);
    await app(AppLifecycleState.resumed);
    expect(player.playing, 'tet');

    final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('map'))),
        listen: false);
    container.read(owner.notifier).state = null;
    await tester.pump();
    await tester.pump();
    expect(player.playing, isNull);
  });
}
