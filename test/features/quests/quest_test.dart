import 'dart:async';

import 'package:capy_vocab/core/i18n/app_language.dart';
import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/quests/data/quest_gateway.dart';
import 'package:capy_vocab/features/quests/domain/quest_models.dart';
import 'package:capy_vocab/features/quests/presentation/providers/quest_provider.dart';
import 'package:capy_vocab/features/quests/presentation/screens/quest_screen.dart';
import 'package:capy_vocab/features/quests/presentation/widgets/home_quest_strip.dart';
import 'package:capy_vocab/features/settings/presentation/providers/avatar_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _owner = 'owner-1';

const _compass = {
  'id': 'acc_compass',
  'name': 'La bàn',
  'description': 'Luôn chỉ về phía bài học tiếp theo.',
  'price': 0,
  'rarity': 'rare',
  'category': 'accessory',
  'slot': 'hand',
  'effect': null,
  'quantity': 0,
  'max_quantity': 1,
  'is_reward': true,
};

const _chef = {
  'id': 'avt_chef',
  'name': 'Miu Đầu Bếp',
  'description': 'Món ngon là món được nấu lại nhiều lần.',
  'rarity': 'common',
  'category': 'avatar',
  'slot': 'avatar',
};

class _FakeAvatars implements AvatarGateway {
  final saved = <String?>[];

  @override
  Future<List<AvatarChoice>> load() async => const [];

  @override
  Future<void> save(String? id) async => saved.add(id);
}

Map<String, dynamic> _quest(
  String id,
  String board, {
  String metric = 'lessons',
  int goal = 1,
  int progress = 0,
  int coins = 15,
  int? chapter,
  bool unlocked = true,
  Map<String, dynamic>? reward,
  int? difficulty,
  Map<String, dynamic>? avatar,
}) =>
    {
      'id': id,
      'board': board,
      'chapter': chapter,
      'metric': metric,
      'title': 'Tên $id',
      'detail': 'Hoàn thành $goal bài học.',
      'goal': goal,
      'progress': progress,
      'coins': coins,
      'period': '2026-12-23',
      'unlocked': unlocked,
      'claimed': false,
      'reward': reward,
      if (difficulty != null) 'difficulty': difficulty,
      'avatar': avatar,
      'items': null,
    };

/// Behaves like the server: pays once per quest and period.
class _FakeQuests implements QuestGateway {
  final rows = [
    _quest('d_lesson', 'daily', progress: 1),
    _quest('d_win', 'daily', metric: 'arena_wins', goal: 2, progress: 1),
    _quest('d_chest', 'daily', metric: 'claimed', goal: 1, coins: 10),
    _quest('w_words', 'weekly', metric: 'words', goal: 40, progress: 12),
    _quest('w_chest', 'weekly', metric: 'claimed', goal: 4),
    _quest('j1_lesson', 'journey', chapter: 1, progress: 1),
    _quest('j1_gift', 'journey',
        chapter: 1, metric: 'claimed', coins: 0, reward: {..._compass}),
    _quest('j2_words', 'journey',
        chapter: 2, metric: 'words', goal: 50, unlocked: false),
    _quest('j2_gift', 'journey',
        chapter: 2,
        metric: 'claimed',
        coins: 0,
        unlocked: false,
        reward: {..._compass, 'id': 'buddy_spark', 'name': 'Đốm lửa'}),
    _quest('a_early', 'achievement', metric: 'early', progress: 1),
  ];
  int loads = 0;
  int paid = 0;
  Object? loadError;
  Object? claimError;
  int? rate;

  QuestBoard _board(String ownerId) => QuestBoard.fromJson({
        'user_id': ownerId,
        'day_ends_at': '2099-01-02T00:00:00Z',
        'week_ends_at': '2099-01-05T00:00:00Z',
        if (rate != null) 'extra': {'earned': 300, 'rate': rate},
        'quests': rows,
      }, ownerId: ownerId);

  @override
  Future<QuestBoard> load(String ownerId) async {
    loads++;
    if (loadError case final error?) throw error;
    return _board(ownerId);
  }

  @override
  Future<QuestBoard> claim(String ownerId, Quest quest) async {
    if (claimError case final error?) {
      claimError = null;
      throw error;
    }
    final row = rows.firstWhere((row) => row['id'] == quest.id);
    if (row['claimed'] == false) paid += quest.coins;
    row['claimed'] = true;
    for (final chest in rows.where((other) =>
        other['metric'] == 'claimed' &&
        other['board'] == row['board'] &&
        other['chapter'] == row['chapter'] &&
        other['id'] != row['id'])) {
      chest['progress'] = (chest['progress'] as int) + 1;
    }
    return _board(ownerId);
  }
}

class _FakeShop implements ShopGateway {
  int loads = 0;
  final loadout = <String, String>{};

  ShopState _state(String ownerId) => ShopState(
        ownerId: ownerId,
        balance: 100,
        items: const [],
        loadout: {...defaultLoadout, ...loadout},
      );

  @override
  Future<ShopState> load(String ownerId) async {
    loads++;
    return _state(ownerId);
  }

  @override
  Future<ShopState> equip(String ownerId, ShopItem item, bool equipped) async {
    loadout[item.slot!] = item.id;
    return _state(ownerId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late _FakeQuests quests;
  late _FakeShop shop;
  late _FakeAvatars avatars;
  setUp(() {
    quests = _FakeQuests();
    shop = _FakeShop();
    avatars = _FakeAvatars();
  });

  group('dữ liệu nhiệm vụ', () {
    Map<String, dynamic> board(List<Map<String, dynamic>> rows) => {
          'user_id': _owner,
          'day_ends_at': '2026-12-24T00:00:00Z',
          'week_ends_at': '2026-12-28T00:00:00Z',
          'quests': rows,
        };

    test('từ chối dữ liệu của tài khoản khác', () {
      expect(() => QuestBoard.fromJson(board([]), ownerId: 'other'),
          throwsFormatException);
    });

    test('bỏ qua bảng chưa biết và chặn tiến độ ở mức mục tiêu', () {
      final parsed = QuestBoard.fromJson(
        board([
          _quest('x', 'season'),
          _quest('d', 'daily', goal: 3, progress: 9),
        ]),
        ownerId: _owner,
      );
      expect(parsed.quests.single.progress, 3);
      expect(parsed.quests.single.ready, isTrue);
    });

    test('máy chủ cũ chưa có độ khó, avatar và mức xu vẫn đọc được', () {
      final parsed = QuestBoard.fromJson(
        board([_quest('j', 'journey', chapter: 1)]),
        ownerId: _owner,
      );
      expect(parsed.quests.single.difficulty, 1);
      expect(parsed.quests.single.avatar, isNull);
      expect(parsed.coinRate, 100);
    });

    test('nhiệm vụ của chương khóa không báo có thưởng', () {
      final parsed = QuestBoard.fromJson(
        board(
            [_quest('j', 'journey', chapter: 2, progress: 1, unlocked: false)]),
        ownerId: _owner,
      );
      expect(parsed.ready(), 0);
    });
  });

  group('QuestController', () {
    late ProviderContainer ref;
    setUp(() {
      ref = ProviderContainer(overrides: [
        questGatewayProvider.overrideWithValue(quests),
        shopGatewayProvider.overrideWithValue(shop),
        shopOwnerProvider.overrideWithValue(_owner),
      ]);
      ref.listen(questProvider, (_, __) {});
      ref.listen(shopProvider, (_, __) {});
    });
    tearDown(() => ref.dispose());

    Quest quest(String id) => ref
        .read(questProvider)
        .requireValue
        .quests
        .firstWhere((quest) => quest.id == id);

    test('nhận thưởng thì mở rương và tải lại số xu', () async {
      await ref.read(questProvider.future);
      await ref.read(shopProvider.future);
      await ref.read(questProvider.notifier).claim(quest('d_lesson'));
      await pumpEventQueue();
      expect(quest('d_lesson').claimed, isTrue);
      expect(quest('d_chest').ready, isTrue);
      expect(shop.loads, 2);
    });

    test('nhiệm vụ hết hạn thì tải danh sách mới', () async {
      await ref.read(questProvider.future);
      quests.claimError = const PostgrestException(message: 'quest_expired');
      await expectLater(
        ref.read(questProvider.notifier).claim(quest('d_lesson')),
        throwsA(isA<PostgrestException>()),
      );
      expect(quests.loads, 2);
      expect(quests.paid, 0);
    });

    test('mất mạng khi tải lại vẫn giữ bảng đang xem', () async {
      await ref.read(questProvider.future);
      quests.loadError = TimeoutException('offline');
      await ref.read(questProvider.notifier).refresh();
      expect(ref.read(questProvider).hasError, isFalse);
      expect(ref.read(questProvider).requireValue.quests, isNotEmpty);
    });
  });

  Future<GoRouter> pump(WidgetTester tester, Widget screen,
      {Size size = const Size(390, 1600)}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(path: '/start', builder: (_, __) => screen),
        GoRoute(path: '/quests', builder: (_, __) => const Text('QUESTS')),
        GoRoute(path: '/solo-arena', builder: (_, __) => const Text('ARENA')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questGatewayProvider.overrideWithValue(quests),
          shopGatewayProvider.overrideWithValue(shop),
          shopOwnerProvider.overrideWithValue(_owner),
          avatarGatewayProvider.overrideWithValue(avatars),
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

  group('QuestScreen', () {
    testWidgets('nhận nhiệm vụ ngày rồi mở rương ngày', (tester) async {
      await pump(tester, const QuestScreen());
      expect(find.byKey(const Key('quest-claim-d_chest')), findsNothing);
      await tester.tap(find.byKey(const Key('quest-claim-d_lesson')));
      await tester.pumpAndSettle();
      expect(quests.paid, 15);
      expect(find.byKey(const Key('quest-claim-d_lesson')), findsNothing);
      await tester.tap(find.byKey(const Key('quest-claim-d_chest')));
      await tester.pumpAndSettle();
      expect(quests.paid, 25);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('hướng dẫn người mới mở thẳng Hành trình', (tester) async {
      await pump(tester, const QuestScreen(startsWithJourney: true));
      expect(find.byKey(const Key('quest-claim-j1_lesson')), findsOneWidget);
      expect(find.byKey(const Key('quest-claim-d_lesson')), findsNothing);
    });

    testWidgets('quà cuối chương mở hộp quà và mặc được ngay', (tester) async {
      await pump(tester, const QuestScreen());
      await tester.tap(find.byKey(const Key('quest-tab-journey')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('quest-claim-j2_words')), findsNothing);
      for (final id in ['j1_lesson', 'j1_gift']) {
        final button = find.byKey(Key('quest-claim-$id'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      expect(find.text('Quà của bạn đây!'), findsOneWidget);
      await tester.tap(find.text('Dùng ngay'));
      await tester.pumpAndSettle();
      expect(shop.loadout['hand'], 'acc_compass');
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('thử thách phụ ở chương đã xong tặng avatar dùng được ngay',
        (tester) async {
      quests.rows.firstWhere((row) => row['id'] == 'j1_lesson')['claimed'] =
          true;
      quests.rows.firstWhere((row) => row['id'] == 'j1_gift')['claimed'] = true;
      quests.rows.insert(
        5,
        _quest('j1_replay', 'journey',
            chapter: 1,
            metric: 'replays',
            progress: 1,
            difficulty: 3,
            avatar: {..._chef}),
      );
      await pump(tester, const QuestScreen());
      await tester.tap(find.byKey(const Key('quest-tab-journey')));
      await tester.pumpAndSettle();
      expect(find.text('Tên j1_lesson'), findsNothing);
      expect(find.text('Khó'), findsOneWidget);
      expect(find.text('Tặng avatar Miu Đầu Bếp'), findsOneWidget);
      await tester.tap(find.byKey(const Key('quest-claim-j1_replay')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dùng làm avatar'));
      await tester.pumpAndSettle();
      expect(avatars.saved, ['avt_chef']);
      expect(shop.loadout, isEmpty);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('chỉ báo khi xu nhiệm vụ đang giảm', (tester) async {
      await pump(tester, const QuestScreen());
      expect(find.byKey(const Key('quest-taper-note')), findsNothing);
      quests.rate = 50;
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const QuestScreen());
      expect(find.textContaining('còn 50% xu'), findsOneWidget);
    });

    testWidgets('chạm nhiệm vụ đang làm thì tới đúng nơi chơi', (tester) async {
      await pump(tester, const QuestScreen());
      await tester.tap(find.text('Tên d_win'));
      await tester.pumpAndSettle();
      expect(find.text('ARENA'), findsOneWidget);
    });

    testWidgets('lỗi tải có nút thử lại', (tester) async {
      quests.loadError = TimeoutException('offline');
      await pump(tester, const QuestScreen());
      expect(find.text('Chưa mở được nhiệm vụ'), findsOneWidget);
      quests.loadError = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Tên d_lesson'), findsOneWidget);
    });

    for (final (width, language) in const [
      (320.0, AppLanguage.vi),
      (320.0, AppLanguage.en),
      (1200.0, AppLanguage.en),
    ]) {
      testWidgets('không tràn ở ${width.toInt()}px ${language.name}',
          (tester) async {
        language.activate();
        addTearDown(AppLanguage.vi.activate);
        quests.rate = 25;
        for (final row in quests.rows) {
          if (row['board'] == 'journey') row['avatar'] = {..._chef};
          if (row['id'] == 'j1_gift') row['progress'] = 1;
        }
        await pump(tester, const QuestScreen(), size: Size(width, 640));
        for (final tab in ['today', 'journey', 'achievements']) {
          final button = find.byKey(Key('quest-tab-$tab'));
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
          await tester.drag(
              find.byType(Scrollable).last, const Offset(0, -900));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('HomeQuestStrip', () {
    const strip = Scaffold(
      body: SingleChildScrollView(child: HomeQuestStrip()),
    );

    testWidgets('đếm phần thưởng đang chờ và mở màn nhiệm vụ', (tester) async {
      await pump(tester, strip);
      // d_lesson, j1_lesson and a_early.
      expect(find.text('3 phần thưởng đang chờ bạn'), findsOneWidget);
      await tester.tap(find.byKey(const Key('home-quests')));
      await tester.pumpAndSettle();
      expect(find.text('QUESTS'), findsOneWidget);
    });

    testWidgets('phần thưởng rủ bạn đứng đầu cho tới khi đã nhận',
        (tester) async {
      quests.rows.add(_quest('a_friends3', 'achievement',
          metric: 'friends', goal: 3, progress: 1, coins: 5000));
      await pump(tester, strip);
      final invite = find.byKey(const Key('home-invite-quest'));
      expect(invite, findsOneWidget);
      expect(find.text('Nhận 5000 xu'), findsOneWidget);
      await tester.tap(invite);
      await tester.pumpAndSettle();
      expect(find.text('QUESTS'), findsOneWidget);

      await pump(tester, const QuestScreen());
      expect(find.text('Phần thưởng lớn'), findsOneWidget);
      expect(find.byKey(const ValueKey('quest-a_friends3')), findsOneWidget);
    });

    testWidgets('ẩn hẳn khi máy chủ chưa có nhiệm vụ', (tester) async {
      quests.loadError =
          const PostgrestException(message: 'not found', code: 'PGRST202');
      await pump(tester, strip);
      expect(find.byKey(const Key('home-quests')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
