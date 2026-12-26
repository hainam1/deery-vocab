import 'dart:async';

import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/pet_shop/presentation/screens/pet_shop_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/learning_map_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/pet_stage.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/shop_shelves.dart';
import 'package:capy_vocab/features/quests/data/quest_gateway.dart';
import 'package:capy_vocab/features/quests/domain/quest_models.dart';
import 'package:capy_vocab/features/quests/presentation/providers/quest_provider.dart';
import 'package:capy_vocab/features/scene_sound/scene_sound_controller.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../scene_sound/fake_scene_sound_player.dart';

const _owner = 'owner-1';

Map<String, dynamic> _item(
  String id,
  String category,
  int price, {
  String? slot,
  String? effect,
  int quantity = 0,
  int max = 1,
  String rarity = 'common',
  int? listPrice,
  bool isReward = false,
}) =>
    {
      'id': id,
      'name': 'Tên $id',
      'description': 'Mô tả $id',
      'price': price,
      'rarity': rarity,
      'category': category,
      'slot': slot,
      'effect': effect,
      'max_quantity': max,
      'quantity': quantity,
      'list_price': listPrice ?? price,
      'is_reward': isReward,
    };

/// One collection whose pieces are the hat and the cape.
class _FakeQuests implements QuestGateway {
  _FakeQuests(this.shop);

  final _FakeShop shop;
  bool claimed = false;
  int loads = 0;

  /// How many collections the board shows; the first is `c_test`.
  static int sets = 1;

  QuestBoard _board(String ownerId) {
    final pieces = [
      _item('head_straw_hat', 'accessory', 120,
          slot: 'head', quantity: shop.owned['head_straw_hat'] ?? 0),
      _item('acc_cape', 'accessory', 480,
          slot: 'back', quantity: shop.owned['acc_cape'] ?? 0),
    ];
    return QuestBoard.fromJson({
      'user_id': ownerId,
      'day_ends_at': '2099-01-02T00:00:00Z',
      'week_ends_at': '2099-01-05T00:00:00Z',
      'quests': [
        for (var copy = 0; copy < sets; copy++)
          {
            'id': copy == 0 ? 'c_test' : 'c_test_$copy',
            'board': 'collection',
            'metric': 'set_owned',
            'title': 'Hoàng gia',
            'detail': 'Sở hữu đủ 2 món trong bộ.',
            'goal': 2,
            'progress': pieces.where((item) => item['quantity'] == 1).length,
            'coins': 60,
            'period': '2000-01-01',
            'unlocked': true,
            'claimed': claimed,
            'items': pieces,
          },
      ],
    }, ownerId: ownerId);
  }

  @override
  Future<QuestBoard> load(String ownerId) async {
    loads++;
    return _board(ownerId);
  }

  @override
  Future<QuestBoard> claim(String ownerId, Quest quest) async {
    claimed = true;
    shop.balance += quest.coins;
    return _board(ownerId);
  }
}

/// Behaves like the server: one charge per operation id, price re-checked.
class _FakeShop implements ShopGateway {
  _FakeShop({this.balance = 500});

  int balance;
  var priceOf = <String, int>{};
  final owned = <String, int>{'pet_capy': 1, 'bg_meadow': 1};
  final loadout = <String, String>{
    'pet': 'pet_capy',
    'background': 'bg_meadow'
  };
  final operations = <String>{};
  final sentOperationIds = <String>[];
  int loads = 0;

  /// Holds the answer of a reload that has already read the server.
  Completer<void>? slowLoad;

  /// The charge succeeds but the answer never reaches the phone.
  bool loseNextResponse = false;
  Object? nextError;

  ShopState _state(String ownerId) => ShopState.fromJson({
        'user_id': ownerId,
        'balance': balance,
        'loadout': {...loadout},
        'deals_end_at': DateTime.now()
            .add(const Duration(hours: 5, minutes: 30))
            .toUtc()
            .toIso8601String(),
        'items': [
          _item('pet_capy', 'pet', 0, slot: 'pet', quantity: 1),
          _item('pet_deery', 'pet', priceOf['pet_deery'] ?? 600,
              slot: 'pet', quantity: owned['pet_deery'] ?? 0, rarity: 'rare'),
          _item('head_straw_hat', 'accessory', 120,
              slot: 'head', quantity: owned['head_straw_hat'] ?? 0),
          _item('acc_cape', 'accessory', 360,
              slot: 'back', quantity: owned['acc_cape'] ?? 0, listPrice: 480),
          _item('acc_halo', 'accessory', 0, slot: 'head', isReward: true),
          _item('buddy_chick', 'companion', 350,
              slot: 'companion', quantity: owned['buddy_chick'] ?? 0),
          _item('fx_snow', 'effect', 240,
              slot: 'effect', quantity: owned['fx_snow'] ?? 0),
          _item('bg_meadow', 'background', 0, slot: 'background', quantity: 1),
          _item('map_forest', 'map', 0, slot: 'map', quantity: 1),
          _item('map_desert', 'map', 350,
              slot: 'map', quantity: owned['map_desert'] ?? 0),
          _item('skill_fifty', 'skill', 40,
              effect: 'fifty', quantity: owned['skill_fifty'] ?? 0, max: 99),
        ],
      }, ownerId: ownerId);

  @override
  Future<ShopState> load(String ownerId) async {
    loads++;
    final answer = _state(ownerId);
    await slowLoad?.future;
    return answer;
  }

  @override
  Future<ShopState> purchase(String ownerId, ShopItem item,
      {required String operationId, int quantity = 1}) async {
    sentOperationIds.add(operationId);
    if (nextError case final error?) {
      nextError = null;
      throw error;
    }
    if (operations.add(operationId)) {
      balance -= item.price * quantity;
      owned.update(item.id, (value) => value + quantity,
          ifAbsent: () => quantity);
    }
    if (loseNextResponse) {
      loseNextResponse = false;
      throw TimeoutException('lost');
    }
    return _state(ownerId);
  }

  @override
  Future<ShopState> equip(String ownerId, ShopItem item, bool equipped) async {
    equipped ? loadout[item.slot!] = item.id : loadout.remove(item.slot);
    return _state(ownerId);
  }

  @override
  Future<List<CoinEvent>> history(String ownerId) async => [
        CoinEvent.fromJson({
          'id': 'e1',
          'amount': -120,
          'balance_after': balance,
          'description': 'Mua Nón lá',
          'created_at': '2026-12-23T08:00:00Z',
        }),
      ];
}

void main() {
  group('dữ liệu cửa hàng', () {
    test('xếp kệ theo bậc, rẻ trước, quà hành trình ở cuối', () {
      final shop = ShopState.fromJson({
        'user_id': _owner,
        'balance': 10,
        'loadout': <String, String>{},
        'items': [
          _item('acc_gift', 'accessory', 0, slot: 'head', isReward: true),
          _item('acc_crown', 'accessory', 900,
              slot: 'head', rarity: 'legendary'),
          _item('acc_wings', 'accessory', 300, slot: 'back'),
          _item('acc_hat', 'accessory', 120, slot: 'head'),
          _item('pet_deery', 'pet', 600, slot: 'pet', rarity: 'rare'),
        ],
      }, ownerId: _owner);
      List<(ShopRarity, String)> shelves([String? slot]) => [
            for (final (tier, items)
                in shop.tiersOf(ShopCategory.accessory, slot: slot))
              (tier, items.map((item) => item.id).join(' ')),
          ];
      expect(shelves(), [
        (ShopRarity.common, 'acc_hat acc_wings acc_gift'),
        (ShopRarity.legendary, 'acc_crown'),
      ]);
      expect(shelves('back'), [(ShopRarity.common, 'acc_wings')]);
    });

    test('từ chối dữ liệu của tài khoản khác hoặc số dư âm', () {
      final json = {
        'user_id': 'other',
        'balance': 10,
        'loadout': {},
        'items': [],
      };
      expect(() => ShopState.fromJson(json, ownerId: _owner),
          throwsFormatException);
      expect(
        () => ShopState.fromJson({...json, 'user_id': _owner, 'balance': -1},
            ownerId: _owner),
        throwsFormatException,
      );
    });

    test('bỏ qua loại vật phẩm mà bản app này chưa biết', () {
      final shop = ShopState.fromJson({
        'user_id': _owner,
        'balance': 0,
        'loadout': null,
        'items': [
          _item('future', 'vehicle', 10),
          _item('pet_capy', 'pet', 0, slot: 'pet', quantity: 1),
        ],
      }, ownerId: _owner);
      expect(shop.items.map((item) => item.id), ['pet_capy']);
      expect(shop.loadout, defaultLoadout);
    });
  });

  group('ShopController', () {
    late _FakeShop gateway;
    late ProviderContainer ref;
    final owner = StateProvider<String?>((_) => _owner);

    setUp(() {
      gateway = _FakeShop(balance: 1000);
      ref = ProviderContainer(overrides: [
        shopGatewayProvider.overrideWithValue(gateway),
        shopOwnerProvider.overrideWith((ref) => ref.watch(owner)),
      ]);
      ref.listen(shopProvider, (_, __) {});
    });
    tearDown(() => ref.dispose());

    ShopItem item(String id) => ref
        .read(shopProvider)
        .requireValue
        .items
        .firstWhere((item) => item.id == id);

    test('mất phản hồi rồi bấm lại chỉ trừ xu một lần', () async {
      await ref.read(shopProvider.future);
      gateway.loseNextResponse = true;
      final shop = ref.read(shopProvider.notifier);
      await expectLater(
          shop.purchase(item('pet_deery')), throwsA(isA<TimeoutException>()));
      await shop.purchase(item('pet_deery'));

      expect(gateway.sentOperationIds.toSet(), hasLength(1));
      expect(ref.read(shopProvider).requireValue.balance, 400);
      expect(item('pet_deery').quantity, 1);
    });

    test('hai lần mua thành công là hai giao dịch khác nhau', () async {
      await ref.read(shopProvider.future);
      final shop = ref.read(shopProvider.notifier);
      await shop.purchase(item('skill_fifty'), quantity: 2);
      await shop.purchase(item('skill_fifty'), quantity: 2);
      expect(gateway.sentOperationIds.toSet(), hasLength(2));
      expect(item('skill_fifty').quantity, 4);
      expect(ref.read(shopProvider).requireValue.balance, 840);
    });

    test('máy chủ từ chối giá cũ thì tải lại giá mới', () async {
      await ref.read(shopProvider.future);
      gateway
        ..priceOf = {'pet_deery': 700}
        ..nextError = const PostgrestException(message: 'price_changed');
      final shop = ref.read(shopProvider.notifier);
      await expectLater(
          shop.purchase(item('pet_deery')), throwsA(isA<PostgrestException>()));
      expect(item('pet_deery').price, 700);

      await shop.purchase(item('pet_deery'));
      expect(gateway.sentOperationIds.toSet(), hasLength(2));
    });

    test('đổi đồ trên thiết bị khác thì thấy khi mở lại app', () async {
      await ref.read(shopProvider.future);
      gateway.loadout['map'] = 'map_dino';
      expect(ref.read(petLoadoutProvider)['map'], 'map_forest');

      TestWidgetsFlutterBinding.ensureInitialized()
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(gateway.loads, 2);
      expect(ref.read(petLoadoutProvider)['map'], 'map_dino');
    });

    test('lần tải chậm không ghi đè món vừa mặc', () async {
      await ref.read(shopProvider.future);
      final shop = ref.read(shopProvider.notifier);
      await shop.purchase(item('head_straw_hat'));
      final slow = gateway.slowLoad = Completer<void>();
      final reload = shop.refresh();
      await shop.equip(item('head_straw_hat'), equipped: true);
      slow.complete();
      await reload;

      expect(ref.read(petLoadoutProvider)['head'], 'head_straw_hat');
    });

    test('đổi tài khoản tải lại cửa hàng của chủ mới', () async {
      await ref.read(shopProvider.future);
      ref.read(owner.notifier).state = 'owner-2';
      expect((await ref.read(shopProvider.future)).ownerId, 'owner-2');
      ref.read(owner.notifier).state = null;
      await expectLater(ref.read(shopProvider.future), throwsStateError);
      expect(ref.read(petLoadoutProvider), isNotEmpty);
    });
  });

  group('PetShopScreen', () {
    late _FakeShop gateway;
    late _FakeQuests quests;
    late FakeSceneSoundPlayer sounds;

    setUp(() {
      sounds = FakeSceneSoundPlayer();
      SharedPreferences.setMockInitialValues({});
    });

    Future<void> pump(WidgetTester tester,
        {Size size = const Size(390, 844), ShopSection? section}) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      quests = _FakeQuests(gateway);
      final router = GoRouter(
        initialLocation: '/pet-shop',
        routes: [
          GoRoute(path: '/quests', builder: (_, __) => const Text('QUESTS')),
          GoRoute(
            path: '/pet-shop',
            builder: (_, __) => PetShopScreen(initialSection: section),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            shopGatewayProvider.overrideWithValue(gateway),
            questGatewayProvider.overrideWithValue(quests),
            shopOwnerProvider.overrideWithValue(_owner),
            sceneSoundPlayerProvider.overrideWithValue(sounds),
          ],
          child: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: true),
            child: MaterialApp.router(
              routerConfig: router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Map<String, String> stage(WidgetTester tester) => tester
        .widget<PetStage>(find.byKey(const Key('shop-pet-stage')))
        .loadout;

    Future<void> tapTab(WidgetTester tester, String category) async {
      final tab = find.byKey(Key('shop-tab-$category'));
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
    }

    Future<void> open(WidgetTester tester, String category, String id) async {
      await tapTab(tester, category);
      await tester.pumpAndSettle();
      final tile = find.byKey(ValueKey('shop-item-$id'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    testWidgets('mỗi bậc có tiêu đề riêng và số món đã có', (tester) async {
      gateway = _FakeShop();
      await pump(tester, size: const Size(390, 2400));
      await tapTab(tester, 'pet');
      await tester.pumpAndSettle();
      final common = find.byKey(const ValueKey('shop-tier-common'));
      final rare = find.byKey(const ValueKey('shop-tier-rare'));
      expect(find.byKey(const ValueKey('shop-tier-epic')), findsNothing);
      expect(find.text('Đã có 1/1'), findsOneWidget);
      expect(find.text('Đã có 0/1'), findsOneWidget);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final heading = find.descendant(
          of: common, matching: find.byType(TierTitle), skipOffstage: false);
      expect(heading, findsOneWidget);
      expect(
        top(heading),
        lessThan(top(find.byKey(const ValueKey('shop-item-pet_capy')))),
      );
      expect(
        top(find.byKey(const ValueKey('shop-item-pet_capy'))),
        lessThan(
            top(find.descendant(of: rare, matching: find.byType(TierTitle)))),
      );
    });

    testWidgets('thử đồ không ghi gì lên máy chủ', (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await open(tester, 'accessory', 'head_straw_hat');
      expect(stage(tester)['head'], 'head_straw_hat');
      expect(gateway.loadout, isNot(contains('head')));
      expect(gateway.sentOperationIds, isEmpty);
    });

    testWidgets('xác nhận mua thì trừ xu và mặc ngay, tháo ra được',
        (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await open(tester, 'accessory', 'head_straw_hat');
      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(gateway.balance, 500);

      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop-confirm-purchase')));
      await tester.pumpAndSettle();
      expect(gateway.balance, 380);
      expect(gateway.loadout['head'], 'head_straw_hat');

      await tester.tap(find.byKey(const Key('shop-unequip')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(gateway.loadout, isNot(contains('head')));
    });

    testWidgets('thiếu xu thì báo số còn thiếu và khóa nút mua',
        (tester) async {
      gateway = _FakeShop(balance: 450);
      await pump(tester);
      await open(tester, 'pet', 'pet_deery');
      expect(find.text('Còn thiếu 150 xu'), findsOneWidget);
      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shop-confirm-purchase')), findsNothing);
    });

    testWidgets('kỹ năng mua được nhiều cái một lần', (tester) async {
      gateway = _FakeShop(balance: 200);
      await pump(tester);
      await open(tester, 'skill', 'skill_fifty');
      await tester.tap(find.byTooltip('Thêm một'));
      await tester.pumpAndSettle();
      expect(find.text('Mua · 80 xu'), findsOneWidget);
      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop-confirm-purchase')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(gateway.owned['skill_fifty'], 2);
      expect(gateway.balance, 120);
    });

    testWidgets('mục Nổi bật có ưu đãi, đồ vừa túi tiền và quà hành trình',
        (tester) async {
      gateway = _FakeShop(balance: 300);
      await pump(tester, size: const Size(390, 2400));
      expect(find.text('Ưu đãi hôm nay'), findsOneWidget);
      expect(find.textContaining('Còn 5 giờ'), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-item-acc_cape')), findsOneWidget);
      expect(find.text('-25%'), findsOneWidget);
      expect(find.text('480'), findsOneWidget);
      // Only what 300 coins can buy; skills have their own shelf.
      expect(find.byKey(const ValueKey('shop-item-fx_snow')), findsOneWidget);
      expect(find.byKey(const ValueKey('shop-item-buddy_chick')), findsNothing);
      expect(find.byKey(const ValueKey('shop-item-skill_fifty')), findsNothing);
      expect(find.byKey(const ValueKey('shop-item-acc_halo')), findsOneWidget);
    });

    testWidgets('mua đồ giảm giá trả đúng giá ưu đãi', (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await open(tester, 'accessory', 'acc_cape');
      expect(stage(tester)['back'], 'acc_cape');
      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop-confirm-purchase')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(gateway.balance, 140);
      expect(gateway.loadout['back'], 'acc_cape');
    });

    testWidgets('quà hành trình không bán, nút dẫn sang nhiệm vụ',
        (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await open(tester, 'accessory', 'acc_halo');
      expect(stage(tester)['head'], 'acc_halo');
      expect(find.byKey(const Key('shop-buy')), findsNothing);
      await tester.tap(find.byKey(const Key('shop-open-quests')));
      await tester.pumpAndSettle();
      expect(find.text('QUESTS'), findsOneWidget);
    });

    testWidgets('lọc phụ kiện theo vị trí', (tester) async {
      gateway = _FakeShop();
      await pump(tester, size: const Size(390, 1600));
      await tapTab(tester, 'accessory');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop-item-head_straw_hat')),
          findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('shop-slot-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop-slot-back')));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('shop-item-head_straw_hat')), findsNothing);
      expect(find.byKey(const ValueKey('shop-item-acc_cape')), findsOneWidget);
      // Leaving the tab clears the filter.
      await tapTab(tester, 'pet');
      await tester.pumpAndSettle();
      await tapTab(tester, 'accessory');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop-item-head_straw_hat')),
          findsOneWidget);
    });

    testWidgets('bộ sưu tập: thử cả bộ, mua đủ rồi nhận thưởng một lần',
        (tester) async {
      gateway = _FakeShop(balance: 1000);
      await pump(tester, size: const Size(390, 1600));
      await tapTab(tester, 'collections');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('collection-try-c_test')));
      await tester.pumpAndSettle();
      expect(stage(tester), containsPair('head', 'head_straw_hat'));
      expect(stage(tester), containsPair('back', 'acc_cape'));
      expect(gateway.loadout.keys, isNot(contains('back')));
      await tester.tap(find.byKey(const Key('collection-try-c_test')));
      await tester.pumpAndSettle();
      expect(stage(tester).keys, isNot(contains('back')));

      for (final id in ['head_straw_hat', 'acc_cape']) {
        await tester.tap(find.byKey(Key('collection-piece-$id')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('shop-buy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('shop-confirm-purchase')));
        await tester.pumpAndSettle(const Duration(seconds: 1));
      }
      expect(gateway.balance, 1000 - 120 - 360);

      await tester.tap(find.byKey(const Key('quest-claim-c_test')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(gateway.balance, 1000 - 120 - 360 + 60);
      expect(find.byKey(const Key('quest-claim-c_test')), findsNothing);
      expect(find.text('Trọn bộ'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('bộ sưu tập: một cột trên điện thoại, ba cột trên màn rộng',
        (tester) async {
      addTearDown(() => _FakeQuests.sets = 1);
      _FakeQuests.sets = 4;
      Offset place(int copy) => tester.getTopLeft(find.byKey(ValueKey(
          copy == 0 ? 'collection-c_test' : 'collection-c_test_$copy')));

      gateway = _FakeShop();
      await pump(tester, size: const Size(390, 2400));
      await tapTab(tester, 'collections');
      await tester.pumpAndSettle();
      expect(
          {for (var copy = 0; copy < 4; copy++) place(copy).dx}, hasLength(1));

      tester.view.physicalSize = const Size(1200, 2400);
      await tester.pumpAndSettle();
      expect(
          {for (var copy = 0; copy < 3; copy++) place(copy).dy}, hasLength(1));
      expect(place(3).dx, place(0).dx);
      expect(place(3).dy, greaterThan(place(0).dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('mở thẳng tab Bản đồ, xem trước rồi mua và dùng ngay',
        (tester) async {
      gateway = _FakeShop();
      await pump(tester, section: ShopSection.map);
      final map = find.byType(LearningMapArt);
      expect(tester.widget<LearningMapArt>(map).mapId, 'map_forest');
      final chip = tester.getRect(find.byKey(const Key('shop-tab-map')));
      expect(chip.left, greaterThanOrEqualTo(0));
      expect(chip.right, lessThanOrEqualTo(390));

      final tile = find.byKey(const ValueKey('shop-item-map_desert'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<LearningMapArt>(map).mapId, 'map_desert');
      expect(gateway.loadout, isNot(contains('map')));

      await tester.tap(find.byKey(const Key('shop-buy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shop-confirm-purchase')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(gateway.balance, 500 - 350);
      expect(gateway.loadout['map'], 'map_desert');
      // A map can be swapped but never taken off.
      expect(
        tester
            .widget<StickerButton>(find.byKey(const Key('shop-unequip')))
            .onPressed,
        isNull,
      );
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('nghe thử âm thanh của cảnh đang hiện trên sân khấu',
        (tester) async {
      gateway = _FakeShop();
      await pump(tester, size: const Size(320, 568));
      final button = find.byKey(const Key('shop-stage-sound'));
      final label = find.byKey(const Key('shop-item-has-sound'));
      await open(tester, 'accessory', 'head_straw_hat');
      expect(label, findsNothing);
      await tester.pump(SceneSoundController.settle);
      expect(sounds.asked, isEmpty);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(sounds.playing, 'meadow');

      await open(tester, 'map', 'map_desert');
      await tester.pump(SceneSoundController.settle);
      expect(label, findsOneWidget);
      expect(find.text('Có âm thanh'), findsOneWidget);
      expect(sounds.playing, 'desert');
      expect(gateway.loadout, isNot(contains('map')));

      final sound = tester.getRect(button);
      expect(sound.overlaps(tester.getRect(find.text('Đang thử'))), isFalse);
      expect(
        sound.overlaps(tester.getRect(find.byKey(const Key('shop-pet-stage')))),
        isFalse,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(sounds.playing, isNull);
      expect(sounds.asked, ['meadow', 'desert']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mở được lịch sử xu từ số dư', (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await tester.tap(find.byKey(const Key('shop-balance')));
      await tester.pumpAndSettle();
      expect(find.text('Mua Nón lá'), findsOneWidget);
    });

    testWidgets('màn rộng hiện đủ mục cho người dùng chuột', (tester) async {
      gateway = _FakeShop();
      await pump(tester, size: const Size(900, 800));
      for (final section in ShopSection.values) {
        final tab = tester.getRect(find.byKey(Key('shop-tab-${section.name}')));
        expect(tab.right, lessThanOrEqualTo(900), reason: section.name);
      }
    });

    for (final size in const [Size(320, 568), Size(1200, 800)]) {
      testWidgets('không tràn ở ${size.width.toInt()}px', (tester) async {
        gateway = _FakeShop();
        await pump(tester, size: size);
        for (final section in ShopSection.values) {
          await tapTab(tester, section.name);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
