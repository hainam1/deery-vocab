import 'dart:async';

import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/solo_arena/data/arena_gateway.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/arena_match_screen.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/solo_lobby_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _matchId = '11111111-1111-4111-8111-111111111111';

Map<String, dynamic> _matchJson({
  String id = _matchId,
  String mode = 'practice',
  String status = 'in_progress',
  String? endReason,
  bool host = true,
  int bet = 0,
  int answered = 0,
  int score = 0,
  bool finished = false,
  bool opponentFinished = false,
  int? opponentScore,
  String? outcome,
  Object? opponent,
  List<Map<String, dynamic>>? review,
}) =>
    {
      'id': id,
      'mode': mode,
      'status': status,
      'end_reason': endReason,
      'is_host': host,
      'bet': bet,
      'question_count': 2,
      'created_at': '2026-12-23T08:00:00Z',
      'expires_at': '2099-12-24T08:00:00Z',
      'finished_at': null,
      'answered': answered,
      'my_score': score,
      'my_finished': finished,
      'opponent_finished': opponentFinished,
      'opponent_score': opponentScore,
      'outcome': outcome,
      'opponent': opponent,
      if (review != null) 'review': review,
    };

Map<String, dynamic> _turnJson(
  int position, {
  int score = 0,
  List<int> removed = const [],
  bool shield = false,
  List<String> used = const [],
}) =>
    {
      'position': position,
      'total': 2,
      'direction': 'en_vi',
      'prompt': 'word$position',
      'options': ['A$position', 'B$position', 'C$position', 'D$position'],
      'removed': removed,
      'shield_ready': shield,
      'doubled': false,
      'remaining_ms': 15000,
      'score': score,
      'used_skills': used,
      'skills': {'fifty': 1, 'time': 0, 'shield': 1, 'double': 1},
    };

/// A two-question match where option 0 is always right.
class _FakeArena implements ArenaGateway {
  int position = 1;
  int score = 0;
  bool shield = false;
  final removed = <int>[];
  final used = <String>[];
  final answers = <(int, int?)>[];
  final created = <(String, String?, int)>[];
  final responses = <(String, bool)>[];
  final cancelled = <String>[];
  Object? nextError;
  List<ArenaMatch> lobby = const [];
  ArenaMatch? fixedMatch;
  final events = StreamController<void>.broadcast();

  void _maybeFail() {
    if (nextError case final error?) {
      nextError = null;
      throw error;
    }
  }

  ArenaTurn get _turn => ArenaTurn.fromJson(_turnJson(position,
      score: score, removed: removed, shield: shield, used: used));

  @override
  Future<List<ArenaMatch>> matches() async => lobby;

  @override
  Future<ArenaMatch> match(String matchId) async =>
      fixedMatch ??
      ArenaMatch.fromJson(position > 2
          ? _matchJson(
              status: 'completed',
              endReason: 'finished',
              answered: 2,
              score: score,
              finished: true,
              opponentFinished: true,
              opponentScore: 90,
              outcome: score > 90 ? 'win' : 'loss',
              review: [
                {
                  'prompt': 'word1',
                  'answer': 'A1',
                  'choice': 'A1',
                  'is_correct': true,
                  'points': 100,
                },
                {
                  'prompt': 'word2',
                  'answer': 'A2',
                  'choice': null,
                  'is_correct': false,
                  'points': 0,
                },
              ],
            )
          : _matchJson(answered: position - 1, score: score));

  @override
  Future<ArenaMatch> create({
    required String operationId,
    String? friendId,
    int bet = 0,
  }) async {
    created.add((operationId, friendId, bet));
    _maybeFail();
    return ArenaMatch.fromJson(_matchJson(
      mode: friendId == null ? 'practice' : 'friend',
      status: friendId == null ? 'in_progress' : 'waiting',
      bet: bet,
      opponent: friendId == null ? null : {'id': friendId, 'name': 'Lan'},
    ));
  }

  @override
  Future<ArenaMatch> respond(String matchId, {required bool accept}) async {
    responses.add((matchId, accept));
    return ArenaMatch.fromJson(_matchJson(id: matchId, mode: 'friend'));
  }

  @override
  Future<ArenaMatch> cancel(String matchId) async {
    cancelled.add(matchId);
    return ArenaMatch.fromJson(_matchJson(id: matchId, status: 'cancelled'));
  }

  @override
  Future<ArenaTurn?> nextTurn(String matchId) async {
    _maybeFail();
    return position > 2 ? null : _turn;
  }

  @override
  Future<ArenaTurn> useSkill(String matchId, int at, String skill) async {
    _maybeFail();
    used.add(skill);
    if (skill == 'fifty') removed.addAll([2, 3]);
    if (skill == 'shield') shield = true;
    return _turn;
  }

  @override
  Future<ArenaVerdict> answer(String matchId, int at, int? choice) async {
    answers.add((at, choice));
    _maybeFail();
    if (shield && choice != null && choice != 0) {
      shield = false;
      removed.add(choice);
      return ArenaVerdict(retryTurn: _turn);
    }
    final correct = choice == 0;
    if (correct) score += 100;
    position++;
    removed.clear();
    return ArenaVerdict(
      isCorrect: correct,
      choice: choice,
      correctIndex: 0,
      points: correct ? 100 : 0,
      score: score,
      finished: position > 2,
    );
  }

  @override
  Stream<void> changes() => events.stream;
}

class _FakeShop implements ShopGateway {
  _FakeShop(this.balance);
  int balance;
  int loads = 0;

  @override
  Future<ShopState> load(String ownerId) async {
    loads++;
    return ShopState(
      ownerId: ownerId,
      balance: balance,
      items: const [],
      loadout: defaultLoadout,
    );
  }

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  group('dữ liệu trận đấu', () {
    test('điểm đối thủ được giữ kín tới khi có kết quả', () {
      final match = ArenaMatch.fromJson(_matchJson(
        mode: 'friend',
        opponentFinished: true,
        opponent: {'id': 'f', 'name': 'Lan'},
      ));
      expect(match.opponentScore, isNull);
      expect(match.outcome, isNull);
      expect(match.coinResult, 0);
    });

    test('đối thủ đã xóa tài khoản vẫn hiển thị được', () {
      final match = ArenaMatch.fromJson(_matchJson(mode: 'friend'));
      expect(match.opponentId, isNull);
      expect(match.opponentName, 'Người chơi');
      expect(match.opponentLoadout, defaultLoadout);
    });

    test('xu thắng thua lấy theo kết quả', () {
      int coins(String outcome) => ArenaMatch.fromJson(_matchJson(
            mode: 'friend',
            status: 'completed',
            bet: 50,
            outcome: outcome,
          )).coinResult;
      expect([coins('win'), coins('loss'), coins('draw')], [50, -50, 0]);
    });

    test('từ chối câu hỏi không đủ bốn đáp án và trạng thái lạ', () {
      expect(
        () => ArenaTurn.fromJson({
          ..._turnJson(1),
          'options': ['a', 'b'],
        }),
        throwsFormatException,
      );
      expect(() => ArenaMatch.fromJson(_matchJson(status: 'paused')),
          throwsFormatException);
    });
  });

  group('ArenaBattleController', () {
    late _FakeArena gateway;
    late ArenaBattleController battle;

    setUp(() async {
      gateway = _FakeArena();
      battle = ArenaBattleController(gateway, _matchId,
          feedbackDuration: Duration.zero);
      await battle.start();
    });
    tearDown(() => battle.dispose());

    test('chơi hết trận: đúng, rồi hết giờ', () async {
      await battle.answer(0);
      expect(battle.state.turn!.position, 2);
      expect(battle.state.score, 100);
      await battle.answer(null);
      expect(battle.state.finished, isTrue);
      expect(gateway.answers, [(1, 0), (2, null)]);
    });

    test('chạm hai lần chỉ gửi một câu trả lời', () async {
      final first = battle.answer(1);
      final second = battle.answer(0);
      await Future.wait([first, second]);
      expect(gateway.answers, [(1, 1)]);
    });

    test('khiên giữ lại câu hỏi và loại đáp án vừa chọn', () async {
      expect(await battle.useSkill('shield'), isNull);
      await battle.answer(3);
      expect(battle.state.shieldSaved, isTrue);
      expect(battle.state.turn!.position, 1);
      expect(battle.state.turn!.removed, {3});
      await battle.answer(3);
      expect(gateway.answers, hasLength(1));
      await battle.answer(0);
      expect(battle.state.score, 100);
    });

    test('mất mạng giữ nguyên câu và gửi lại đúng đáp án cũ', () async {
      gateway.nextError = TimeoutException('offline');
      await battle.answer(2);
      expect(battle.state.error, isNotNull);
      expect(battle.state.acceptsInput, isFalse);
      await battle.answer(0);
      expect(gateway.answers, [(1, 2)]);

      await battle.retry();
      expect(gateway.answers, [(1, 2), (1, 2)]);
      expect(battle.state.error, isNull);
      expect(battle.state.turn!.position, 2);
    });

    test('mỗi trận tối đa hai kỹ năng và không dùng khi đã hết', () async {
      await battle.useSkill('time');
      expect(gateway.used, isEmpty);
      await battle.useSkill('fifty');
      await battle.useSkill('fifty');
      await battle.useSkill('shield');
      await battle.useSkill('double');
      expect(gateway.used, ['fifty', 'shield']);
    });

    test('kỹ năng bị từ chối thì trả lỗi và tải lại câu hiện tại', () async {
      const error = PostgrestException(message: 'skill_not_owned');
      gateway.nextError = error;
      expect(await battle.useSkill('fifty'), error);
      expect(battle.state.acceptsInput, isTrue);
    });
  });

  group('màn hình', () {
    late _FakeArena gateway;
    late _FakeShop shop;

    setUp(() {
      gateway = _FakeArena();
      shop = _FakeShop(500);
    });

    Future<GoRouter> pump(
      WidgetTester tester, {
      String location = '/solo-arena',
      List<ArenaFriend> friends = const [],
      Size size = const Size(390, 1100),
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: '/solo-arena',
            builder: (_, state) =>
                SoloLobbyScreen(friend: state.extra as ArenaFriend?),
            routes: [
              GoRoute(
                path: ':matchId',
                builder: (_, state) =>
                    ArenaMatchScreen(matchId: state.pathParameters['matchId']!),
              ),
            ],
          ),
          GoRoute(
            path: '/friends',
            builder: (_, __) => const Text('FriendsScreen'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            arenaGatewayProvider.overrideWithValue(gateway),
            shopGatewayProvider.overrideWithValue(shop),
            shopOwnerProvider.overrideWithValue('me'),
            arenaFriendsProvider.overrideWithValue(friends),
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return router;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    testWidgets('đấu tập từ sảnh tới kết quả', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('arena-practice')));
      await settle(tester);
      // The clock must not start before the player is ready.
      expect(find.byKey(const Key('arena-prompt')), findsNothing);
      await tester.tap(find.byKey(const Key('arena-start')));
      await settle(tester);
      expect(find.text('word1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('arena-option-0')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('arena-verdict')), findsOneWidget);
      await settle(tester);
      expect(find.text('word2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('arena-option-1')));
      await settle(tester);
      await settle(tester);
      expect(
        tester.widget<Text>(find.byKey(const Key('arena-result-title'))).data,
        'Bạn thắng!',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('hết giờ thì tự gửi câu trống', (tester) async {
      await pump(tester, location: '/solo-arena/$_matchId');
      await tester.tap(find.byKey(const Key('arena-start')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.answers, isEmpty);
      await tester.pump(const Duration(seconds: 16));
      await tester.pump();
      expect(gateway.answers, [(1, null)]);
      await settle(tester);
    });

    testWidgets('vào lại trận đang chơi thì tiếp tục ngay', (tester) async {
      gateway
        ..position = 2
        ..score = 100;
      await pump(tester, location: '/solo-arena/$_matchId');
      await settle(tester);
      expect(find.byKey(const Key('arena-start')), findsNothing);
      expect(find.text('word2'), findsOneWidget);
    });

    testWidgets('gửi thách đấu có cược, lỗi mạng gửi lại cùng mã giao dịch',
        (tester) async {
      await pump(tester, friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
      final challenge = find.byKey(const Key('arena-challenge-lan'));
      await tester.ensureVisible(challenge);
      await tester.tap(challenge);
      await settle(tester);
      final slider = find.byKey(const Key('arena-bet-slider'));
      expect(tester.widget<Slider>(slider).max, arenaMaxBet);
      await tester.drag(slider, const Offset(1000, 0));
      await tester.pump();
      gateway.nextError = TimeoutException('offline');
      await tester.tap(find.byKey(const Key('arena-send-challenge')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('arena-send-challenge')));
      await settle(tester);

      expect(gateway.created, hasLength(2));
      expect(gateway.created[0], gateway.created[1]);
      expect(gateway.created[0].$2, 'lan');
      expect(gateway.created[0].$3, arenaMaxBet);
      expect(find.byKey(const Key('arena-send-challenge')), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });

    testWidgets('mức cược không vượt quá số dư', (tester) async {
      shop.balance = 47;
      await pump(tester, friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
      final challenge = find.byKey(const Key('arena-challenge-lan'));
      await tester.ensureVisible(challenge);
      await tester.tap(challenge);
      await settle(tester);
      expect(
        tester.widget<Slider>(find.byKey(const Key('arena-bet-slider'))).max,
        40,
      );
    });

    testWidgets('từ chối lời mời ngay ở sảnh', (tester) async {
      gateway.lobby = [
        ArenaMatch.fromJson(_matchJson(
          mode: 'friend',
          status: 'waiting',
          host: false,
          bet: 30,
          opponent: {'id': 'lan', 'name': 'Lan'},
        )),
      ];
      await pump(tester);
      // Read out as its own button, not as part of the whole card.
      expect(find.bySemanticsLabel('Nhận lời'), findsOneWidget);
      final decline = find.byKey(const Key('arena-decline-$_matchId'));
      await tester.ensureVisible(decline);
      await tester.tap(decline);
      await settle(tester);
      expect(gateway.responses, [(_matchId, false)]);
    });

    testWidgets('tín hiệu realtime cập nhật sảnh', (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('arena-accept-$_matchId')), findsNothing);
      gateway.lobby = [
        ArenaMatch.fromJson(_matchJson(
          mode: 'friend',
          status: 'waiting',
          host: false,
          opponent: {'id': 'lan', 'name': 'Lan'},
        )),
      ];
      gateway.events.add(null);
      await settle(tester);
      expect(find.byKey(const Key('arena-accept-$_matchId')), findsOneWidget);
    });

    testWidgets('không tràn ở 320px khi đang đấu', (tester) async {
      gateway.position = 2;
      await pump(tester,
          location: '/solo-arena/$_matchId', size: const Size(320, 640));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
