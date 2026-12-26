import 'package:capy_vocab/features/duo_pet/duo_pet_card.dart';
import 'package:capy_vocab/features/duo_pet/duo_pet_models.dart';
import 'package:capy_vocab/features/duo_pet/duo_pet_provider.dart';
import 'package:capy_vocab/features/duo_pet/duo_pet_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/solo_lobby_screen.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _member(String id, String name, {bool studied = false}) =>
    {'id': id, 'name': name, 'avatar_url': null, 'studied_today': studied};

Map<String, dynamic> _duo({
  int days = 0,
  String? pet,
  bool mine = false,
  bool theirs = false,
  bool sulking = false,
  bool studied = false,
  int waiting = 0,
  bool? laid,
  bool byMe = true,
}) =>
    {
      'id': 'duo-1',
      'pet_id': pet,
      'name': 'Bơ Béo',
      'invited_by_me': byMe,
      'me': _member('me', 'Linh', studied: studied),
      'partner': _member('you', 'Minh'),
      'days': days,
      'sulking': sulking,
      'rarity': pet == null ? null : 'epic',
      'species': pet == null ? null : 'Hồng Hạt Dẻ',
      'odds': [
        {'rarity': 'common', 'percent': 60},
        {'rarity': 'rare', 'percent': 27},
        {'rarity': 'epic', 'percent': 10},
        {'rarity': 'legendary', 'percent': 3},
      ],
      'hit_by_me': mine,
      'hit_by_partner': theirs,
      'gold': pet == null
          ? null
          : {
              'coins': 10,
              'chance': 55,
              'waiting': waiting,
              'laid_today': laid,
            },
      'rewards': [
        {'days': 3, 'coins': 20, 'claimed': false},
        {'days': 7, 'coins': 50, 'claimed': false},
      ],
    };

DuoState _state(Map<String, dynamic>? duo, [List<Object> invites = const []]) =>
    DuoState.fromJson({'duo': duo, 'invites': invites});

class _FakeGateway implements DuoPetGateway {
  _FakeGateway(this.state);

  DuoState state;
  final calls = <String>[];

  Future<DuoState> _answer(String call, DuoState next) async {
    calls.add(call);
    return state = next;
  }

  @override
  Future<DuoState> load() async => state;
  @override
  Future<DuoState> invite(String friendId, String name) =>
      _answer('invite $friendId $name', _state(null, [_duo()]));
  @override
  Future<DuoState> respond(String duoId, {required bool accept}) =>
      _answer('respond $accept', _state(accept ? _duo() : null));
  @override
  Future<DuoState> hit() => _answer(
        'hit',
        state.duo!.hitByPartner
            ? _state(_duo(days: 3, pet: 'pet_redpanda'))
            : _state(_duo(days: 3, mine: true)),
      );
  @override
  Future<DuoState> collectGold() =>
      _answer('collect', _state(_duo(days: 8, pet: 'pet_redpanda')));
  @override
  Future<DuoState> nudge() => _answer('nudge', state);
  @override
  Future<DuoState> claim(int days) => _answer('claim $days', state);
  @override
  Future<DuoState> end() => _answer('end', _state(null));
}

Future<_FakeGateway> _open(
  WidgetTester tester,
  DuoState state, {
  List<ArenaFriend> friends = const [],
  Size size = const Size(390, 3000),
  bool seen = true,
}) async {
  SharedPreferences.setMockInitialValues(
      {if (seen) 'duo_hatch_seen_duo-1': true});
  final gateway = _FakeGateway(state);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      duoPetGatewayProvider.overrideWithValue(gateway),
      shopOwnerProvider.overrideWithValue('me'),
      arenaFriendsProvider.overrideWith((ref) => friends),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const DuoPetScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return gateway;
}

Finder _key(String key) => find.byKey(Key(key));

void main() {
  test('a pet has a size only once it hatched', () {
    expect(_state(_duo(days: 9)).duo!.stage, DuoStage.egg);
    expect(_state(_duo(days: 2)).duo!.eggReady, isFalse);
    expect(_state(_duo(days: 3)).duo!.eggReady, isTrue);
    expect(_state(_duo(days: 30, pet: 'pet_fox')).duo!.stage, DuoStage.grown);
    expect(DuoStage.at(6), DuoStage.baby);
    expect(DuoStage.at(14), DuoStage.teen);
  });

  testWidgets('inviting needs a friend and a name', (tester) async {
    final gateway = await _open(tester, _state(null),
        friends: const [ArenaFriend(id: 'you', name: 'Minh', avatarUrl: null)]);
    StickerButton invite() => tester.widget(_key('duo-invite'));
    expect(invite().onPressed, isNull);
    await tester.tap(_key('duo-friend-you'));
    await tester.enterText(_key('duo-name'), 'Bơ <Béo>');
    await tester.pump();
    await tester.tap(_key('duo-invite'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['invite you Bơ Béo']);
    expect(_key('duo-waiting'), findsOneWidget);
  });

  testWidgets('an invitation can be accepted', (tester) async {
    final gateway = await _open(tester, _state(null, [_duo(byMe: false)]));
    await tester.tap(_key('duo-accept-duo-1'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['respond true']);
    expect(_key('duo-stage'), findsOneWidget);
  });

  testWidgets('a young egg shows the odds but cannot be hit', (tester) async {
    await _open(tester, _state(_duo(days: 1)));
    for (final odds in [
      'Phổ thông 60%',
      'Hiếm 27%',
      'Sử thi 10%',
      'Huyền thoại 3%'
    ]) {
      expect(find.text(odds), findsOneWidget);
    }
    expect(_key('duo-hit'), findsNothing);
  });

  testWidgets('the first hit waits for the friend', (tester) async {
    await _open(tester, _state(_duo(days: 3)));
    await tester.tap(_key('duo-hit'));
    await tester.pumpAndSettle();
    expect(_key('duo-hatch'), findsNothing);
    expect(_key('duo-hit-message'), findsOneWidget);
  });

  testWidgets('the second hit opens the egg, once', (tester) async {
    await _open(tester, _state(_duo(days: 3, theirs: true)), seen: false);
    await tester.tap(_key('duo-hit'));
    await tester.pumpAndSettle();
    expect(_key('duo-hatch'), findsOneWidget);
    expect(find.text('Bơ Béo là Hồng Hạt Dẻ!'), findsOneWidget);
    await tester.tap(_key('duo-hatch-close'));
    await tester.pumpAndSettle();
    expect(_key('duo-hatch'), findsNothing);
    expect(_key('duo-gold'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool('duo_hatch_seen_duo-1'),
      isTrue,
    );
  });

  testWidgets('waiting gold can be picked up', (tester) async {
    final gateway = await _open(
      tester,
      _state(_duo(days: 8, pet: 'pet_redpanda', waiting: 2, laid: true)),
    );
    expect(find.text('Nhặt 20 xu vàng'), findsOneWidget);
    await tester.tap(_key('duo-collect'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['collect']);
    expect(_key('duo-collect'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('stopping asks first', (tester) async {
    final gateway =
        await _open(tester, _state(_duo(days: 8, pet: 'pet_redpanda')));
    await tester.tap(_key('duo-end'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-cancel'));
    await tester.pumpAndSettle();
    expect(gateway.calls, isEmpty);
    await tester.tap(_key('duo-end'));
    await tester.pumpAndSettle();
    await tester.tap(_key('confirm-ok'));
    await tester.pumpAndSettle();
    expect(gateway.calls, ['end']);
  });

  testWidgets('fits narrow and wide screens in every state', (tester) async {
    for (final width in [320.0, 390.0, 1440.0]) {
      for (final state in [
        _state(null, [_duo(byMe: false)]),
        _state(null, [_duo()]),
        _state(_duo(days: 3, theirs: true, sulking: true)),
        _state(_duo(days: 31, pet: 'pet_redpanda', studied: true, waiting: 9)),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await _open(tester, state, size: Size(width, 3000));
        expect(tester.takeException(), isNull, reason: '$width');
      }
    }
  });

  testWidgets('the story picture fits for every size of pet', (tester) async {
    for (final days in [0, 3, 7, 14, 30]) {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: 360,
            height: 640,
            child: DuoPetCard(
              duo: _state(_duo(days: days, pet: days == 0 ? null : 'pet_fox'))
                  .duo!,
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull, reason: '$days');
    }
  });
}
