import 'dart:async';

import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/pet_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/solo_arena/data/arena_gateway.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_duel_provider.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/arena_match_screen.dart';
import 'package:capy_vocab/features/solo_arena/presentation/widgets/arena_invite_host.dart';
import 'package:capy_vocab/features/solo_arena/presentation/widgets/arena_stage.dart';
import 'package:capy_vocab/features/solo_arena/presentation/widgets/seconds_left.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _id = '22222222-2222-4222-8222-222222222222';
const _rejected = PostgrestException(message: 'turn_closed');

Map<String, dynamic> _match({
  String id = _id,
  String mode = 'friend',
  String status = 'in_progress',
  String? endReason,
  bool host = true,
  int bet = 0,
  int score = 0,
  int? opponentScore,
  String? outcome,
  Map<String, dynamic> extra = const {},
}) =>
    {
      'id': id,
      'mode': mode,
      'status': status,
      'end_reason': endReason,
      'is_host': host,
      'bet': bet,
      'question_count': 3,
      'expires_at': '2099-12-24T08:00:00Z',
      'answered': 0,
      'my_score': score,
      'my_finished': status == 'completed',
      'opponent_finished': status == 'completed',
      'opponent_score': opponentScore,
      'outcome': outcome,
      'opponent': {'id': 'lan', 'name': 'Lan'},
      ...extra,
    };

Map<String, dynamic> _turn(int position, {int score = 0}) => {
      'position': position,
      'total': 3,
      'direction': 'en_vi',
      'prompt': 'word$position',
      'options': ['A$position', 'B$position', 'C$position', 'D$position'],
      'removed': <int>[],
      'shield_ready': false,
      'doubled': false,
      'remaining_ms': 15000,
      'score': score,
      'used_skills': <String>[],
      'skills': {'fifty': 1, 'time': 0, 'shield': 1, 'double': 1},
    };

ArenaLive _live(
  String phase, {
  int? position,
  int? startsIn,
  int? expiresIn,
  Map<String, dynamic>? match,
  int theirScore = 0,
  bool answered = false,
  bool? lastCorrect,
  bool here = true,
}) =>
    ArenaLive.fromJson({
      'match': match ??
          _match(status: phase == 'waiting' ? 'waiting' : 'in_progress'),
      'phase': phase,
      'position': position,
      'starts_in_ms': startsIn,
      'expires_in_ms': expiresIn,
      'turn': phase == 'question' ? _turn(position!) : null,
      'opponent': {
        'score': theirScore,
        'answered': answered,
        'last_correct': lastCorrect,
        'here': here,
      },
    });

ArenaLive _over({String reason = 'finished', String outcome = 'win'}) => _live(
      'over',
      position: 3,
      match: _match(
        status: 'completed',
        endReason: reason,
        score: 100,
        opponentScore: 50,
        outcome: outcome,
      ),
    );

class _Gateway implements ArenaGateway {
  /// What the server would say now.
  ArenaLive? now;
  Object? liveError;
  Completer<ArenaLive>? slow;
  int looks = 0;
  Map<String, dynamic>? stored;

  final answers = <(int, int?)>[];
  Object? answerError;
  bool lastFinishes = false;

  final left = <String>[];
  final responses = <(String, bool)>[];
  Object? respondError;
  List<ArenaInvite> waiting = [];
  int inviteLoads = 0;
  final emotes = <ArenaEmote>[];
  Object? emoteError;
  final events = StreamController<void>.broadcast();

  @override
  Future<ArenaLive> live(String matchId) {
    looks++;
    if (slow case final slow?) return slow.future;
    if (liveError case final error?) return Future.error(error);
    return Future.value(now!);
  }

  @override
  Future<ArenaMatch> match(String matchId) async =>
      stored == null ? now!.match : ArenaMatch.fromJson(stored);

  @override
  Future<List<ArenaMatch>> matches() async => const [];

  @override
  Future<ArenaVerdict> answer(String matchId, int position, int? choice,
      {String? text}) async {
    answers.add((position, choice));
    if (answerError case final error?) throw error;
    return ArenaVerdict.fromJson({
      'is_correct': choice == 0,
      'choice': choice,
      'correct_index': 0,
      'points': choice == 0 ? 100 : 0,
      'score': choice == 0 ? 100 : 0,
      'finished': lastFinishes,
    });
  }

  @override
  Future<ArenaMatch> respond(String matchId, {required bool accept}) async {
    if (respondError case final error?) throw error;
    responses.add((matchId, accept));
    return ArenaMatch.fromJson(_match(id: matchId, host: false));
  }

  @override
  Future<ArenaMatch> leave(String matchId) async {
    left.add(matchId);
    return ArenaMatch.fromJson(_match(id: matchId, status: 'cancelled'));
  }

  @override
  Future<List<ArenaInvite>> invites() async {
    inviteLoads++;
    return waiting;
  }

  @override
  Future<ArenaMatch> sendEmote(String matchId, ArenaEmote emote) async {
    emotes.add(emote);
    if (emoteError case final error?) throw error;
    return ArenaMatch.fromJson(stored);
  }

  @override
  Stream<void> changes() => events.stream;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Shop implements ShopGateway {
  @override
  Future<ShopState> load(String ownerId) async => ShopState(
        ownerId: ownerId,
        balance: 100,
        items: const [],
        loadout: defaultLoadout,
      );

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

ArenaInvite _invite({String id = _id, int bet = 0, int expiresIn = 180000}) =>
    ArenaInvite.fromJson({
      'match': _match(id: id, status: 'waiting', host: false, bet: bet),
      'expires_in_ms': expiresIn,
    });

void main() {
  late _Gateway gateway;
  setUp(() => gateway = _Gateway());

  group('dữ liệu', () {
    test('trận trực tiếp', () {
      final live = _live('question',
          position: 2, theirScore: 120, answered: true, lastCorrect: false);
      expect(live.phase, ArenaPhase.question);
      expect(live.turn!.position, 2);
      expect(live.opponentScore, 120);
      expect(live.opponentAnswered, isTrue);
      expect(live.opponentLastCorrect, isFalse);
      expect(live.startsIn, isNull);
      expect(_live('countdown', position: 1, startsIn: 3200).startsIn,
          const Duration(milliseconds: 3200));
      expect(_live('waiting', expiresIn: 1000).expiresIn,
          const Duration(seconds: 1));
      expect(() => _live('sleeping'), throwsFormatException);
    });

    test('biểu cảm; mã lạ hoặc máy chủ cũ thì bỏ qua', () {
      final match = ArenaMatch.fromJson(_match(extra: {
        'can_emote': true,
        'my_emote': 'cry',
        'my_emotes': 2,
        'opponent_emote': 'dance',
        'opponent_emotes': 1,
      }));
      expect(match.canEmote, isTrue);
      expect(match.myFeeling, (emote: ArenaEmote.cry, count: 2));
      expect(match.opponentFeeling, (emote: null, count: 1));
      final old = ArenaMatch.fromJson(_match());
      expect(old.canEmote, isFalse);
      expect(old.opponentFeeling, (emote: null, count: 0));
    });
  });

  group('ArenaDuelController', () {
    ArenaDuelController start({bool dispose = true}) {
      final controller = ArenaDuelController(gateway, _id);
      if (dispose) addTearDown(controller.dispose);
      controller.sync();
      return controller;
    }

    testWidgets('cùng câu giữ đồng hồ, câu mới thì chạy lại', (tester) async {
      gateway.now = _live('question', position: 1);
      final duel = start();
      await tester.pump();
      final serial = duel.state.battle.serial;
      expect(duel.state.battle.turn!.position, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(gateway.looks, 2);
      expect(duel.state.battle.serial, serial);

      gateway.now = _live('question', position: 2);
      await tester.pump(const Duration(seconds: 2));
      expect(duel.state.battle.turn!.position, 2);
      expect(duel.state.battle.serial, serial + 1);
    });

    testWidgets('bỏ qua câu trả lời của máy chủ từ câu trước', (tester) async {
      gateway.now = _live('question', position: 2);
      final duel = start();
      await tester.pump();
      gateway.now = _live('answered', position: 1);
      await tester.pump(const Duration(seconds: 2));
      expect(duel.state.battle.turn!.position, 2);
      expect(duel.state.live!.phase, ArenaPhase.question);
    });

    testWidgets('hỏi lại đúng lúc câu mới bắt đầu', (tester) async {
      gateway.now = _live('countdown', position: 1, startsIn: 700);
      final duel = start();
      await tester.pump();
      gateway.now = _live('question', position: 1);
      await tester.pump(const Duration(milliseconds: 700));
      expect(gateway.looks, 1);
      await tester.pump(const Duration(milliseconds: 45));
      expect(gateway.looks, 2);
      expect(duel.state.battle.acceptsInput, isTrue);
    });

    testWidgets('kết quả câu đứng yên tới câu sau', (tester) async {
      gateway.now = _live('question', position: 1);
      final duel = start();
      await tester.pump();
      gateway.now = _live('reveal', position: 2, startsIn: 2400);
      await duel.answer(0);
      await tester.pump();
      expect(duel.state.battle.verdict!.isCorrect, isTrue);
      expect(duel.state.battle.score, 100);
      expect(duel.state.live!.phase, ArenaPhase.reveal);
      await duel.answer(1);
      expect(gateway.answers, [(1, 0)]);
    });

    testWidgets('mất mạng: gửi lại cùng đáp án rồi hết báo lỗi',
        (tester) async {
      gateway.now = _live('question', position: 1);
      final duel = start();
      await tester.pump();
      gateway.answerError = TimeoutException('offline');
      unawaited(duel.answer(2));
      await tester.pump();
      expect(duel.state.offline, isTrue);
      expect(duel.state.battle.acceptsInput, isFalse);
      gateway.answerError = null;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(gateway.answers, [(1, 2), (1, 2)]);
      expect(duel.state.offline, isFalse);
      expect(duel.state.battle.verdict, isNotNull);
    });

    testWidgets('mất mạng tới khi qua câu thì thôi gửi', (tester) async {
      gateway.now = _live('question', position: 1);
      final duel = start();
      await tester.pump();
      gateway.answerError = TimeoutException('offline');
      unawaited(duel.answer(2));
      await tester.pump();
      gateway.now = _live('question', position: 2);
      await tester.pump(const Duration(seconds: 2));
      final sent = gateway.answers.length;
      await tester.pump(const Duration(seconds: 5));
      expect(gateway.answers, hasLength(sent));
      expect(duel.state.battle.turn!.position, 2);
      expect(duel.state.battle.acceptsInput, isTrue);
    });

    testWidgets('trả lời quá muộn thì đợi câu sau', (tester) async {
      gateway.now = _live('question', position: 1);
      final duel = start();
      await tester.pump();
      gateway
        ..answerError = _rejected
        ..now = _live('reveal', position: 2, startsIn: 1000);
      await duel.answer(0);
      await tester.pump();
      expect(duel.state.battle.turn, isNull);
      expect(duel.state.error, isNull);
      gateway.now = _live('question', position: 2);
      await tester.pump(const Duration(milliseconds: 1050));
      expect(duel.state.battle.turn!.position, 2);
    });

    testWidgets('không hỏi được máy chủ thì báo rồi tự thử lại',
        (tester) async {
      gateway.liveError = TimeoutException('offline');
      final duel = start();
      await tester.pump();
      expect(duel.state.offline, isTrue);
      expect(duel.state.error, isNull);
      gateway
        ..liveError = null
        ..now = _live('lobby');
      await tester.pump(const Duration(seconds: 1));
      expect(duel.state.offline, isFalse);
      expect(duel.state.live!.phase, ArenaPhase.lobby);
    });

    testWidgets('máy chủ từ chối thì dừng và báo lỗi', (tester) async {
      gateway.liveError = const PostgrestException(message: 'match_not_found');
      final duel = start();
      await tester.pump();
      expect(duel.state.error, isNotNull);
      await tester.pump(const Duration(seconds: 10));
      expect(gateway.looks, 1);
    });

    testWidgets('câu cuối hiện một lúc rồi mới tới kết quả', (tester) async {
      gateway.now = _live('question', position: 3);
      final duel = start();
      await tester.pump();
      gateway
        ..lastFinishes = true
        ..now = _over();
      await duel.answer(0);
      await tester.pump();
      expect(duel.state.battle.verdict, isNotNull);
      expect(duel.state.result, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(duel.state.result!.outcome, ArenaOutcome.win);
      final looks = gateway.looks;
      await tester.pump(const Duration(seconds: 10));
      expect(gateway.looks, looks);
    });

    testWidgets('bạn rời giữa trận thì có kết quả ngay', (tester) async {
      gateway.now = _live('question', position: 2);
      final duel = start();
      await tester.pump();
      gateway.now = _over(reason: 'left');
      unawaited(duel.sync());
      await tester.pump();
      expect(duel.state.result!.endReason, 'left');
    });

    testWidgets('người mời rời phòng chờ thì rút lời mời', (tester) async {
      Future<List<String>> leftAfter(ArenaLive live) async {
        gateway
          ..left.clear()
          ..now = live;
        final duel = start(dispose: false);
        await tester.pump();
        duel.dispose();
        await tester.pump(const Duration(seconds: 5));
        return [...gateway.left];
      }

      expect(await leftAfter(_live('waiting', expiresIn: 9000)), [_id]);
      expect(
        await leftAfter(_live('waiting',
            expiresIn: 9000, match: _match(status: 'waiting', host: false))),
        isEmpty,
      );
      expect(await leftAfter(_live('question', position: 1)), isEmpty);
      expect(await leftAfter(_over()), isEmpty);
    });

    testWidgets('tín hiệu lúc đang hỏi thì hỏi thêm một lần', (tester) async {
      final slow = gateway.slow = Completer<ArenaLive>();
      final duel = start();
      await tester.pump();
      await duel.sync();
      expect(gateway.looks, 1);
      gateway
        ..slow = null
        ..now = _live('lobby');
      slow.complete(gateway.now);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(gateway.looks, 2);
    });
  });

  group('lời mời', () {
    ProviderContainer container({String? owner = 'me'}) {
      final container = ProviderContainer(overrides: [
        arenaGatewayProvider.overrideWithValue(gateway),
        shopGatewayProvider.overrideWithValue(_Shop()),
        shopOwnerProvider.overrideWithValue(owner),
      ]);
      container.listen(arenaInvitesProvider, (_, __) {});
      return container;
    }

    testWidgets('hiện, tự mất khi hết hạn, có tín hiệu thì tải lại',
        (tester) async {
      gateway.waiting = [_invite(expiresIn: 3000)];
      final scope = container();
      await tester.pump();
      expect(scope.read(arenaInvitesProvider), hasLength(1));
      gateway.waiting = [];
      await tester.pump(const Duration(milliseconds: 3250));
      expect(scope.read(arenaInvitesProvider), isEmpty);

      gateway.waiting = [_invite()];
      gateway.events.add(null);
      await tester.pump();
      await tester.pump();
      expect(scope.read(arenaInvitesProvider), hasLength(1));
      scope.dispose();
    });

    testWidgets('trả lời thì biến mất; bị từ chối thì tải lại', (tester) async {
      gateway.waiting = [_invite(), _invite(id: 'other')];
      final scope = container();
      await tester.pump();
      final controller = scope.read(arenaInvitesProvider.notifier);
      await controller.respond(_invite(bet: 10), accept: false);
      expect(gateway.responses, [(_id, false)]);
      expect(scope.read(arenaInvitesProvider).single.match.id, 'other');

      gateway
        ..respondError = const PostgrestException(message: 'match_not_found')
        ..waiting = [];
      await expectLater(controller.respond(_invite(id: 'other'), accept: true),
          throwsA(isA<PostgrestException>()));
      await tester.pump();
      expect(scope.read(arenaInvitesProvider), isEmpty);
      scope.dispose();
    });

    testWidgets('chưa đăng nhập thì không hỏi', (tester) async {
      gateway.waiting = [_invite()];
      final scope = container(owner: null);
      await tester.pump();
      expect(scope.read(arenaInvitesProvider), isEmpty);
      expect(gateway.inviteLoads, 0);
      scope.dispose();
    });
  });

  group('màn hình', () {
    Finder keyed(String key) => find.byKey(Key(key));

    Future<GoRouter> pump(
      WidgetTester tester, {
      String location = '/solo-arena/$_id',
      Size size = const Size(390, 1100),
      double textScale = 1,
      VoidCallback? onBelow,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: location, routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: Center(
              child: TextButton(
                  onPressed: onBelow, child: const Text('Trang dưới')),
            ),
          ),
        ),
        GoRoute(
          path: '/solo-arena',
          builder: (_, __) => const Scaffold(body: Text('Sảnh')),
        ),
        GoRoute(
          path: '/solo-arena/:id',
          builder: (_, state) =>
              ArenaMatchScreen(matchId: state.pathParameters['id']!),
        ),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          arenaGatewayProvider.overrideWithValue(gateway),
          shopGatewayProvider.overrideWithValue(_Shop()),
          shopOwnerProvider.overrideWithValue('me'),
          arenaSetupProvider.overrideWith((_) => const ArenaSetup()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: ArenaInviteHost(router: router, child: child!),
          ),
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      return router;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('lời mời ở giữa màn hình, che trang dưới, nhận thì vào trận',
        (tester) async {
      var below = 0;
      gateway
        ..waiting = [_invite(bet: 20)]
        ..now = _live('lobby', match: _match(host: false), here: false);
      final router = await pump(tester, location: '/', onBelow: () => below++);
      final card = tester.getCenter(keyed('arena-invite'));
      expect(card.dx, closeTo(195, 1));
      expect(card.dy, closeTo(550, 1));
      expect(find.text('Lan mời bạn đấu'), findsOneWidget);
      await tester.tapAt(const Offset(8, 8));
      await tester.tap(find.text('Trang dưới'), warnIfMissed: false);
      expect(below, 0);
      expect(find.semantics.byLabel('Trang dưới'), findsNothing);

      await tester.tap(keyed('arena-invite-accept'));
      await settle(tester);
      expect(gateway.responses, [(_id, true)]);
      expect(keyed('arena-invite'), findsNothing);
      expect(router.state.matchedLocation, '/solo-arena/$_id');
      expect(find.text('Đang chờ Lan vào phòng…'), findsOneWidget);
    });

    testWidgets('từ chối thì đóng và ở lại trang đang xem', (tester) async {
      var below = 0;
      gateway.waiting = [_invite()];
      final router = await pump(tester, location: '/', onBelow: () => below++);
      await tester.tap(keyed('arena-invite-decline'));
      await settle(tester);
      expect(gateway.responses, [(_id, false)]);
      expect(keyed('arena-invite'), findsNothing);
      expect(router.state.matchedLocation, '/');
      await tester.tap(find.text('Trang dưới'));
      expect(below, 1);
    });

    testWidgets('lỗi hiện trong hộp lời mời', (tester) async {
      gateway
        ..waiting = [_invite()]
        ..respondError = TimeoutException('offline');
      final router = await pump(tester, location: '/');
      final before = find
          .descendant(of: keyed('arena-invite'), matching: find.byType(Text))
          .evaluate()
          .length;
      await tester.tap(keyed('arena-invite-accept'));
      await settle(tester);
      expect(
        find.descendant(of: keyed('arena-invite'), matching: find.byType(Text)),
        findsNWidgets(before + 1),
      );
      expect(router.state.matchedLocation, '/');
      gateway.respondError = null;
      await tester.tap(keyed('arena-invite-decline'));
      await settle(tester);
      expect(keyed('arena-invite'), findsNothing);
    });

    testWidgets('lời mời không tràn ở 320px, chữ gấp đôi', (tester) async {
      gateway.waiting = [_invite(bet: 100)];
      await pump(tester,
          location: '/', size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(keyed('arena-invite-decline'));
      await tester.tap(keyed('arena-invite-decline'));
      await settle(tester);
      expect(gateway.responses, [(_id, false)]);
    });

    testWidgets('người mời đợi trong phòng và hủy được', (tester) async {
      gateway.now = _live('waiting', expiresIn: 170000);
      await pump(tester);
      expect(find.text('Đang chờ Lan nhận lời…'), findsOneWidget);
      expect(find.textContaining('Lời mời còn 2:'), findsOneWidget);
      expect(keyed('arena-room-accept'), findsNothing);
      await tester.ensureVisible(keyed('arena-room-cancel'));
      await tester.tap(keyed('arena-room-cancel'));
      await settle(tester);
      expect(gateway.left.toSet(), {_id});
      expect(find.text('Sảnh'), findsOneWidget);
    });

    testWidgets('người được mời mở thẳng trận thì nhận ở đó', (tester) async {
      gateway.now = _live('waiting',
          expiresIn: 170000, match: _match(status: 'waiting', host: false));
      await pump(tester);
      gateway.now = _live('lobby', match: _match(host: false));
      await tester.ensureVisible(keyed('arena-room-accept'));
      await tester.tap(keyed('arena-room-accept'));
      await settle(tester);
      expect(gateway.responses, [(_id, true)]);
      expect(keyed('arena-room-accept'), findsNothing);
    });

    testWidgets('đếm ngược rồi cùng một câu, thấy điểm hai bên và ai đang chờ',
        (tester) async {
      gateway.now = _live('countdown', position: 1, startsIn: 3500);
      await pump(tester);
      expect(find.text('Chuẩn bị!'), findsOneWidget);
      expect(tester.widget<Text>(keyed('arena-countdown')).data, '4');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<Text>(keyed('arena-countdown')).data, isNot('4'));

      gateway.now =
          _live('question', position: 1, theirScore: 70, answered: true);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(find.text('word1'), findsOneWidget);
      expect(tester.widget<Text>(keyed('arena-their-score')).data, ' · 70');
      expect(find.text('Lan đã trả lời!'), findsOneWidget);

      gateway.now = _live('answered', position: 1);
      await tester.tap(keyed('arena-option-0'));
      await settle(tester);
      expect(keyed('arena-verdict'), findsOneWidget);
      expect(tester.widget<Text>(keyed('arena-score')).data, ' · 100');
      expect(find.text('Đang chờ Lan trả lời…'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bạn mất kết nối thì nói rõ', (tester) async {
      gateway.now = _live('question', position: 2, here: false);
      await pump(tester);
      expect(find.text('Lan đang mất kết nối…'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('trận trực tiếp không tràn ở 320px, chữ cỡ $scale',
          (tester) async {
        gateway.now = _live('question', position: 2, theirScore: 1200);
        await pump(tester, size: const Size(320, 640), textScale: scale);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('rời giữa trận phải xác nhận, cả khi bấm Back', (tester) async {
      gateway.now = _live('question', position: 2);
      await pump(tester);
      await tester.tap(find.byTooltip('Rời trận'));
      await settle(tester);
      expect(
          find.text('Trận đấu sẽ kết thúc ngay và Lan thắng.'), findsOneWidget);
      await tester.tap(find.text('Chơi tiếp'));
      await settle(tester);
      expect(gateway.left, isEmpty);
      expect(find.text('word2'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(keyed('arena-leave'));
      await settle(tester);
      expect(gateway.left, [_id]);
      expect(find.text('Sảnh'), findsOneWidget);
    });

    testWidgets('trận xong thì tới kết quả đầy đủ', (tester) async {
      gateway.now = _live('question', position: 2);
      await pump(tester);
      gateway
        ..stored = _match(
          status: 'completed',
          endReason: 'left',
          outcome: 'win',
          opponentScore: 0,
          extra: {
            'review': [
              {
                'prompt': 'word1',
                'answer': 'A1',
                'choice': 'A1',
                'is_correct': true,
                'points': 100,
              },
            ],
          },
        )
        ..now = _over(reason: 'left');
      gateway.events.add(null);
      await settle(tester);
      expect(find.text('Bạn thắng!'), findsOneWidget);
      expect(find.text('Lan đã rời trận.'), findsOneWidget);
      expect(find.text('word1 = A1'), findsOneWidget);
    });

    Map<String, dynamic> done(String outcome,
            {bool canEmote = true,
            String mode = 'friend',
            Map<String, dynamic> extra = const {}}) =>
        _match(
          mode: mode,
          status: 'completed',
          endReason: 'finished',
          outcome: outcome,
          opponentScore: 50,
          extra: {'can_emote': canEmote, ...extra},
        );

    for (final (outcome, mine, theirs) in const [
      ('win', PetMood.happy, PetMood.sad),
      ('loss', PetMood.sad, PetMood.happy),
      ('draw', PetMood.calm, PetMood.calm),
    ]) {
      testWidgets('nhân vật theo kết quả: $outcome', (tester) async {
        gateway.stored = done(outcome);
        await pump(tester);
        final stage = tester.widget<ArenaStage>(find.byType(ArenaStage));
        expect((stage.myMood, stage.opponentMood), (mine, theirs));
      });
    }

    testWidgets('thả biểu cảm và thấy biểu cảm của bạn', (tester) async {
      gateway.stored = done('loss');
      await pump(tester);
      Finder bubble(String symbol) => find.descendant(
          of: find.byType(ArenaStage), matching: find.text(symbol));
      for (final emote in ArenaEmote.values) {
        expect(keyed('arena-emote-${emote.name}'), findsOneWidget);
      }
      await tester.tap(keyed('arena-emote-cry'));
      await settle(tester);
      expect(gateway.emotes, [ArenaEmote.cry]);
      expect(bubble('😭'), findsOneWidget);

      gateway.stored = done('loss', extra: {
        'my_emote': 'cry',
        'my_emotes': 1,
        'opponent_emote': 'laugh',
        'opponent_emotes': 1,
      });
      gateway.events.add(null);
      await settle(tester);
      expect(bubble('😭'), findsOneWidget);
      expect(bubble('😂'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('không có biểu cảm khi hết giờ gửi hoặc khi đấu tập',
        (tester) async {
      gateway.stored = done('win', canEmote: false);
      await pump(tester);
      expect(keyed('arena-emotes'), findsNothing);
      expect(keyed('arena-rematch'), findsOneWidget);

      gateway.stored = done('win', canEmote: false, mode: 'practice');
      gateway.events.add(null);
      await settle(tester);
      expect(keyed('arena-emotes'), findsNothing);
      expect(keyed('arena-rematch'), findsNothing);
      expect(keyed('arena-again'), findsOneWidget);
    });

    testWidgets('kết quả có biểu cảm không tràn ở 320px, chữ gấp đôi',
        (tester) async {
      gateway.stored = done('win');
      await pump(tester, size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('đấu lại mở hộp thách đấu đúng bạn đó', (tester) async {
      gateway.stored = done('win');
      await pump(tester);
      await tester.ensureVisible(keyed('arena-rematch'));
      await tester.tap(keyed('arena-rematch'));
      await settle(tester);
      expect(keyed('arena-send-challenge'), findsOneWidget);
      expect(find.text('Thách đấu Lan'), findsOneWidget);
    });

    testWidgets('SecondsLeft chỉ chỉnh khi lệch nhiều', (tester) async {
      Widget clock(int ms) => Directionality(
            textDirection: TextDirection.ltr,
            child: SecondsLeft(
              duration: Duration(milliseconds: ms),
              builder: (_, seconds) => Text('$seconds'),
            ),
          );
      await tester.pumpWidget(clock(10000));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('8'), findsOneWidget);
      await tester.pumpWidget(clock(8900));
      expect(find.text('8'), findsOneWidget);
      await tester.pumpWidget(clock(5000));
      expect(find.text('5'), findsOneWidget);
      expect(clockLabel(125), '2:05');
    });
  });
}
