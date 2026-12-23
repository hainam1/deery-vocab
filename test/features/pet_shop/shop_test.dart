import 'dart:async';

import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/pet_shop/presentation/screens/pet_shop_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/pet_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    };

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

  /// The charge succeeds but the answer never reaches the phone.
  bool loseNextResponse = false;
  Object? nextError;

  ShopState _state(String ownerId) => ShopState.fromJson({
        'user_id': ownerId,
        'balance': balance,
        'loadout': {...loadout},
        'items': [
          _item('pet_capy', 'pet', 0, slot: 'pet', quantity: 1),
          _item('pet_deery', 'pet', priceOf['pet_deery'] ?? 600,
              slot: 'pet', quantity: owned['pet_deery'] ?? 0, rarity: 'rare'),
          _item('head_straw_hat', 'accessory', 120,
              slot: 'head', quantity: owned['head_straw_hat'] ?? 0),
          _item('bg_meadow', 'background', 0, slot: 'background', quantity: 1),
          _item('skill_fifty', 'skill', 40,
              effect: 'fifty', quantity: owned['skill_fifty'] ?? 0, max: 99),
        ],
      }, ownerId: ownerId);

  @override
  Future<ShopState> load(String ownerId) async {
    loads++;
    return _state(ownerId);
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

    Future<void> pump(WidgetTester tester,
        {Size size = const Size(390, 844)}) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/pet-shop',
        routes: [
          GoRoute(
            path: '/pet-shop',
            builder: (_, __) => const PetShopScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            shopGatewayProvider.overrideWithValue(gateway),
            shopOwnerProvider.overrideWithValue(_owner),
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

    testWidgets('mở được lịch sử xu từ số dư', (tester) async {
      gateway = _FakeShop();
      await pump(tester);
      await tester.tap(find.byKey(const Key('shop-balance')));
      await tester.pumpAndSettle();
      expect(find.text('Mua Nón lá'), findsOneWidget);
    });

    for (final size in const [Size(320, 568), Size(1200, 800)]) {
      testWidgets('không tràn ở ${size.width.toInt()}px', (tester) async {
        gateway = _FakeShop();
        await pump(tester, size: size);
        for (final category in ShopCategory.values) {
          await tapTab(tester, category.name);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
