import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/settings/presentation/providers/avatar_provider.dart';
import 'package:capy_vocab/features/settings/presentation/providers/current_user_profile_provider.dart';
import 'package:capy_vocab/features/settings/presentation/screens/avatar_screen.dart';
import 'package:capy_vocab/shared/widgets/app_user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeGateway implements AvatarGateway {
  _FakeGateway(this.saved);

  String saved;
  bool offline = false;
  final calls = <String?>[];

  @override
  Future<List<AvatarChoice>> load() async => [
        for (final (id, owned, source) in const [
          ('pet_capy', true, 'starter'),
          ('pet_fox', true, 'shop'),
          ('pet_shark', false, 'shop'),
          ('pet_from_the_future', true, 'shop'),
        ])
          AvatarChoice.fromJson({
            'id': id,
            'name': id,
            'rarity': 'rare',
            'owned': owned,
            'source': source,
            'price': 900,
          }),
      ];

  @override
  Future<void> save(String? id) async {
    calls.add(id);
    if (offline) throw Exception('offline');
    saved = id == null ? 'https://example.com/me.png' : 'pet:$id';
  }
}

Finder _key(String key) => find.byKey(Key(key));

Future<_FakeGateway> _open(
  WidgetTester tester, {
  String saved = '',
  Size size = const Size(390, 1600),
}) async {
  final gateway = _FakeGateway(saved);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      avatarGatewayProvider.overrideWithValue(gateway),
      shopOwnerProvider.overrideWithValue('me'),
      accountPictureProvider.overrideWithValue('https://example.com/me.png'),
      currentUserProfileProvider.overrideWith((ref) async => CurrentUserProfile(
            id: 'me',
            displayName: 'Linh',
            avatarUrl: gateway.saved,
          )),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/avatar',
        routes: [
          GoRoute(path: '/avatar', builder: (_, __) => const AvatarScreen()),
          GoRoute(path: '/pet-shop', builder: (_, __) => const Text('shop')),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return gateway;
}

String? _current(WidgetTester tester) =>
    tester.widget<AppUserAvatar>(_key('avatar-current')).avatarUrl;

void main() {
  test('every source and rarity of the server is known', () {
    expect(AvatarSource.fromName('class'), AvatarSource.klass);
    expect(AvatarSource.fromName('journey').route, '/quests');
    expect(ShopRarity.values.byName('legendary'), ShopRarity.legendary);
  });

  testWidgets('an owned pet becomes the picture, and can be undone',
      (tester) async {
    final gateway = await _open(tester);
    await tester.tap(_key('avatar-pet_fox'));
    await tester.pumpAndSettle();
    expect(_current(tester), 'pet:pet_fox');
    await tester.tap(_key('avatar-default'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['pet_fox', null]);
    expect(_current(tester), 'https://example.com/me.png');
    expect(_key('avatar-default'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a locked pet only shows where to get it', (tester) async {
    final gateway = await _open(tester);
    await tester.tap(_key('avatar-pet_shark'));
    await tester.pumpAndSettle();
    expect(_key('avatar-preview'), findsOneWidget);
    await tester.tap(_key('avatar-get'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    expect(find.text('shop'), findsOneWidget);
  });

  testWidgets('a picture this version cannot draw is left out', (tester) async {
    await _open(tester);
    expect(_key('avatar-pet_from_the_future'), findsNothing);
  });

  testWidgets('a failed save puts the old picture back', (tester) async {
    final gateway = await _open(tester, saved: 'pet:pet_capy');
    gateway.offline = true;
    await tester.tap(_key('avatar-pet_fox'));
    await tester.pumpAndSettle();
    expect(_current(tester), 'pet:pet_capy');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('fits narrow and wide screens', (tester) async {
    for (final width in [320.0, 390.0, 1440.0]) {
      await tester.pumpWidget(const SizedBox());
      await _open(tester, size: Size(width, 1600));
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });
}
