import 'dart:async';

import 'package:capy_vocab/core/services/server_error_message.dart';
import 'package:capy_vocab/core/services/tts_service.dart';
import 'package:capy_vocab/features/language_profile/application/language_profile_store.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/solo_arena/data/arena_gateway.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/arena_match_screen.dart';
import 'package:capy_vocab/features/solo_arena/presentation/screens/solo_lobby_screen.dart';
import 'package:capy_vocab/features/solo_arena/presentation/widgets/home_arena_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final games = <ArenaGame>[];
  final setups = <ArenaSetup>[];
  final texts = <String?>[];
  Map<String, dynamic> extra = const {};
  final responses = <(String, bool)>[];
  final left = <String>[];
  Object? nextError;
  List<ArenaMatch> lobby = const [];
  int lobbyLoads = 0;
  int matchLoads = 0;
  ArenaMatch? fixedMatch;
  final events = StreamController<void>.broadcast();

  void _maybeFail() {
    if (nextError case final error?) {
      nextError = null;
      throw error;
    }
  }

  ArenaTurn get _turn => ArenaTurn.fromJson({
        ..._turnJson(position,
            score: score, removed: removed, shield: shield, used: used),
        ...extra,
      });

  @override
  Future<List<ArenaMatch>> matches() async {
    lobbyLoads++;
    return lobby;
  }

  @override
  Future<ArenaMatch> match(String matchId) async {
    matchLoads++;
    return fixedMatch ??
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
                    'plurals': [
                      {'word': 'der Stuhl', 'plural': 'die Stühle'},
                      {'word': 'das Buch', 'plural': 'die Bücher'},
                    ],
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
  }

  @override
  Future<ArenaMatch> create({
    required String operationId,
    String? friendId,
    int bet = 0,
    ArenaGame game = ArenaGame.quiz,
    ArenaSetup setup = const ArenaSetup(),
  }) async {
    games.add(game);
    setups.add(setup);
    created.add((operationId, friendId, bet));
    _maybeFail();
    final match = ArenaMatch.fromJson(_matchJson(
      mode: friendId == null ? 'practice' : 'friend',
      status: friendId == null ? 'in_progress' : 'waiting',
      bet: bet,
      opponent: friendId == null ? null : {'id': friendId, 'name': 'Lan'},
    ));
    if (friendId != null) fixedMatch = match;
    return match;
  }

  @override
  Future<ArenaMatch> respond(String matchId, {required bool accept}) async {
    responses.add((matchId, accept));
    return ArenaMatch.fromJson(_matchJson(id: matchId, mode: 'friend'));
  }

  @override
  Future<ArenaMatch> leave(String matchId) async {
    left.add(matchId);
    return ArenaMatch.fromJson(_matchJson(id: matchId, status: 'cancelled'));
  }

  /// Only the room: arena_duel_test.dart plays these matches.
  @override
  Future<ArenaLive> live(String matchId) async => ArenaLive(
        match: fixedMatch!,
        phase: fixedMatch!.status == ArenaStatus.waiting
            ? ArenaPhase.waiting
            : ArenaPhase.lobby,
        expiresIn: fixedMatch!.status == ArenaStatus.waiting
            ? const Duration(minutes: 3)
            : null,
      );

  @override
  Future<List<ArenaInvite>> invites() async => const [];

  @override
  Future<ArenaMatch> sendEmote(String matchId, ArenaEmote emote) =>
      match(matchId);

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
  Future<ArenaVerdict> answer(String matchId, int at, int? choice,
      {String? text}) async {
    answers.add((at, choice));
    texts.add(text);
    _maybeFail();
    final meaning = extra['meaning'] as String?;
    if (meaning == null && shield && choice != null && choice != 0) {
      shield = false;
      removed.add(choice);
      return ArenaVerdict(retryTurn: _turn);
    }
    final rightText = extra['answer_text'] as String?;
    final correct = rightText == null ? choice == 0 : text == rightText;
    final points = correct
        ? 100
        : meaning != null && choice != null && !shield
            ? -100
            : 0;
    score = (score + points).clamp(0, 9999);
    position++;
    removed.clear();
    return ArenaVerdict(
      isCorrect: correct,
      choice: choice,
      correctIndex: rightText == null ? 0 : null,
      answer: rightText,
      timedOut: choice == null && text == null,
      meaning: meaning,
      plurals: ArenaVerdict.fromJson({
        'correct_index': 0,
        'points': 0,
        'score': 0,
        'plurals': extra['plurals'],
      }).plurals,
      points: points,
      score: score,
      finished: position > 2,
    );
  }

  @override
  Stream<void> changes() => events.stream;
}

class _FakeTts implements TtsService {
  final spoken = <String>[];
  final languages = <String>[];
  bool hasVoice = true;

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    if (!hasVoice) throw StateError('No voice');
    spoken.add(text);
    languages.add(languageCode);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeProfiles implements LanguageProfileRepository {
  LanguageProfile? profile;

  @override
  Future<LanguageProfile?> load(String userId) async => profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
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
    test('ngôn ngữ và mức của trận; trận cũ là tiếng Anh, mức dễ', () {
      final old = ArenaMatch.fromJson(_matchJson());
      expect(old.setup.language, 'en');
      expect(old.setup.level, ArenaLevel.easy);
      final match = ArenaMatch.fromJson(
          {..._matchJson(), 'language': 'ru', 'level': 'extreme'});
      expect(match.setup.language, 'ru');
      expect(match.setup.level, ArenaLevel.extreme);
      final turn = ArenaTurn.fromJson(_turnJson(1));
      expect(turn.language, 'en');
      expect(turn.letter, isNull);
    });

    test('mức mặc định theo trình độ trong hồ sơ', () {
      expect(ArenaLevel.forProficiency('beginner'), ArenaLevel.easy);
      expect(ArenaLevel.forProficiency('intermediate'), ArenaLevel.medium);
      expect(ArenaLevel.forProficiency('advanced'), ArenaLevel.hard);
      expect(ArenaLevel.forProficiency(null), ArenaLevel.easy);
    });

    test('phần đọc thành tiếng bỏ phiên âm trong ngoặc', () {
      String spoken(String prompt) =>
          ArenaTurn.fromJson({..._turnJson(1), 'prompt': prompt}).spoken;
      expect(spoken('苹果 (píngguǒ)'), '苹果');
      expect(spoken('der Tisch'), 'der Tisch');
      expect(spoken('고양이'), '고양이');
    });

    test('trò ghép chữ chỉ có ở ngôn ngữ có bảng chữ cái', () {
      for (final code in ['zh', 'ja', 'ko', 'vi']) {
        expect(
          ArenaGame.values.where((game) => game.availableIn(code)),
          [
            ArenaGame.quiz,
            ArenaGame.pairs,
            ArenaGame.listen,
            ArenaGame.truefalse,
          ],
          reason: code,
        );
      }
      for (final code in ['th', 'id']) {
        expect(ArenaGame.values.any((game) => game.availableIn(code)), isFalse,
            reason: code);
      }
      expect(ArenaGame.values.every((game) => game.availableIn('ru')), isTrue);
      const japanese = ArenaSetup(language: 'ja', level: ArenaLevel.hard);
      expect(japanese.forGame(ArenaGame.chain).language, 'en');
      expect(japanese.forGame(ArenaGame.chain).level, ArenaLevel.hard);
      expect(japanese.forGame(ArenaGame.listen).language, 'ja');
    });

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
    late _FakeTts tts;
    ArenaSetup? setup;

    setUp(() {
      setup = null;
      gateway = _FakeArena();
      shop = _FakeShop(500);
      tts = _FakeTts();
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
          GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(
              body: SingleChildScrollView(child: HomeArenaCard()),
            ),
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
            arenaTtsProvider.overrideWithValue(tts),
            currentLanguageProfileUserIdProvider.overrideWithValue(null),
            languageProfileRepositoryProvider
                .overrideWithValue(_FakeProfiles()),
            if (setup case final chosen?)
              arenaSetupProvider.overrideWith((_) => chosen),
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

    testWidgets('nút Back của máy: không còn trang nào thì về Trang chủ',
        (tester) async {
      final router = await pump(tester);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await settle(tester);
      expect(router.state.matchedLocation, '/home');

      router.push('/solo-arena').ignore();
      await settle(tester);
      expect(find.byKey(const Key('arena-lobby')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byKey(const Key('arena-lobby')), findsNothing);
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
      expect(gateway.setups[0].language, gateway.setups[1].language);
      expect(gateway.setups[0].level, gateway.setups[1].level);
      expect(gateway.created[0].$3, arenaMaxBet);
      expect(find.byKey(const Key('arena-send-challenge')), findsNothing);
      // The one who invites waits in the room.
      expect(find.byKey(const Key('arena-room-cancel')), findsOneWidget);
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
      expect(
        tester.getTopLeft(find.byKey(const Key('arena-match-$_matchId'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('arena-language'))).dy),
        reason: 'An invite comes before the choices for a new match.',
      );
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

    const scramble = {
      'game': 'scramble',
      'direction': 'vi_en',
      'prompt': 'quả táo',
      'options': ['p', 'e', 'a', 'l', 'p'],
      'answer_text': 'apple',
    };
    const pairs = {
      'game': 'pairs',
      'prompt': 'sun|rain|cloud|wind',
      'options': ['mưa', 'gió', 'mặt trời', 'đám mây'],
      'answer_text': '2031',
    };

    Future<void> enter(WidgetTester tester, Map<String, dynamic> turn,
        {Size size = const Size(390, 1100)}) async {
      gateway
        ..position = 2
        ..extra = turn;
      await pump(tester, location: '/solo-arena/$_matchId', size: size);
      await settle(tester);
      expect(tester.takeException(), isNull);
    }

    Finder keyed(String key) => find.byKey(Key(key));

    testWidgets('xếp chữ: chạm, bỏ một chữ, rồi trả lời', (tester) async {
      await enter(tester, scramble, size: const Size(320, 900));
      for (final index in [2, 0, 1]) {
        await tester.tap(keyed('arena-letter-$index'));
        await tester.pump();
      }
      // Taking back the third letter frees it again.
      await tester.tap(keyed('arena-slot-2'));
      await tester.pump();
      await tester.tap(keyed('arena-submit'));
      expect(gateway.texts, isEmpty);
      for (final index in [4, 3, 1]) {
        await tester.tap(keyed('arena-letter-$index'));
        await tester.pump();
      }
      await tester.ensureVisible(keyed('arena-submit'));
      await tester.tap(keyed('arena-submit'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.texts, ['apple']);
      expect(gateway.answers, [(2, null)]);
      expect(keyed('arena-verdict'), findsOneWidget);
      await settle(tester);
    });

    testWidgets('xếp chữ: gõ bằng bàn phím', (tester) async {
      await enter(tester, scramble, size: const Size(1440, 900));
      for (final (key, letter) in [
        (LogicalKeyboardKey.keyA, 'a'),
        (LogicalKeyboardKey.keyZ, 'z'),
        (LogicalKeyboardKey.keyL, 'l'),
        (LogicalKeyboardKey.backspace, null),
        (LogicalKeyboardKey.keyP, 'p'),
        (LogicalKeyboardKey.keyP, 'p'),
        (LogicalKeyboardKey.keyL, 'l'),
        (LogicalKeyboardKey.enter, null),
        (LogicalKeyboardKey.keyE, 'e'),
        (LogicalKeyboardKey.enter, null),
      ]) {
        await tester.sendKeyEvent(key, character: letter);
        await tester.pump();
      }
      expect(gateway.texts, ['apple']);
      await settle(tester);
    });

    testWidgets('xếp chữ: 50:50 đặt sẵn nửa đầu và không gỡ ra được',
        (tester) async {
      await enter(tester, {...scramble, 'hint': 'app'});
      await tester.tap(keyed('arena-slot-0'), warnIfMissed: false);
      await tester.pump();
      for (final index in [3, 1]) {
        await tester.tap(keyed('arena-letter-$index'));
        await tester.pump();
      }
      await tester.tap(keyed('arena-submit'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.texts, ['apple']);
      await settle(tester);
    });

    testWidgets('ghép cặp: ghép, đổi ý rồi trả lời', (tester) async {
      await enter(tester, pairs, size: const Size(320, 900));
      Future<void> tap(String key) async {
        await tester.ensureVisible(keyed(key));
        await tester.tap(keyed(key));
        await tester.pump();
      }

      // The next free word is chosen by itself.
      for (final meaning in [2, 1, 3]) {
        await tap('arena-meaning-$meaning');
      }
      await tap('arena-word-1');
      await tap('arena-meaning-0');
      await tap('arena-meaning-1');
      await tap('arena-submit');
      expect(gateway.texts, ['2031']);
      await settle(tester);
    });

    testWidgets('nối từ và chữ còn thiếu gửi đúng ô đã chọn', (tester) async {
      await enter(tester, {
        'game': 'chain',
        'prompt': 'apple',
        'note': 'quả táo',
        'options': ['egg', 'sun', 'moon', 'rain'],
      });
      expect(find.text('quả táo'), findsOneWidget);
      expect(find.textContaining('“E”'), findsOneWidget);
      await tester.tap(keyed('arena-option-0'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.answers, [(2, 0)]);
      await settle(tester);
    });

    testWidgets('nghe chọn từ: tự đọc một lần, không hiện từ', (tester) async {
      await enter(tester, {'game': 'listen', 'prompt': 'thunder'});
      expect(tts.spoken, ['thunder']);
      expect(find.text('thunder'), findsNothing);
      await tester.tap(keyed('arena-listen'));
      await tester.pump();
      expect(tts.spoken, ['thunder', 'thunder']);
      await tester.tap(keyed('arena-option-0'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('thunder'), findsOneWidget);
      await settle(tester);
    });

    Future<void> pickLanguage(WidgetTester tester, String name) async {
      await tester.ensureVisible(keyed('arena-language'));
      await tester.tap(keyed('arena-language'));
      await settle(tester);
      await tester.tap(find.text(name).last);
      await settle(tester);
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.ensureVisible(keyed(key));
      await tester.tap(keyed(key));
      await settle(tester);
    }

    testWidgets('sảnh gửi ngôn ngữ và mức đã chọn', (tester) async {
      await pump(tester, size: const Size(390, 2600));
      await pickLanguage(tester, 'Tiếng Đức');
      await tapKey(tester, 'arena-level-mix');
      expect(
        tester.widget<Text>(keyed('arena-level-description')).data,
        ArenaLevel.mix.description,
      );
      expect(keyed('arena-games-missing'), findsNothing);
      await tapKey(tester, 'arena-game-scramble');
      await tapKey(tester, 'arena-practice');
      expect(gateway.games, [ArenaGame.scramble]);
      expect(gateway.setups.single.language, 'de');
      expect(gateway.setups.single.level, ArenaLevel.mix);
    });

    testWidgets('ngôn ngữ không ghép chữ: mờ trò không chơi được',
        (tester) async {
      await pump(tester, size: const Size(390, 2600));
      await tapKey(tester, 'arena-game-scramble');
      await pickLanguage(tester, 'Tiếng Nhật');
      expect(
        tester.widget<Text>(keyed('arena-games-missing')).data,
        'Xếp chữ và Chữ còn thiếu chưa có cho tiếng Nhật.',
      );
      double opacity(ArenaGame game) => tester
          .widget<Opacity>(find.ancestor(
              of: keyed('arena-game-${game.name}'),
              matching: find.byType(Opacity)))
          .opacity;
      for (final game in ArenaGame.playable) {
        expect(opacity(game), game.availableIn('ja') ? 1 : lessThan(1),
            reason: game.name);
      }
      // The game chosen before falls back to one that works.
      await tapKey(tester, 'arena-game-missing');
      await tapKey(tester, 'arena-practice');
      expect(gateway.games, [ArenaGame.quiz]);
      expect(gateway.setups.single.language, 'ja');
    });

    testWidgets('thách bạn: chọn trong hộp, gửi lại giữ nguyên lựa chọn',
        (tester) async {
      setup = const ArenaSetup(language: 'fr', level: ArenaLevel.hard);
      await pump(tester,
          size: const Size(390, 2600),
          friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
      await tapKey(tester, 'arena-challenge-lan');
      Finder inSheet(String key) =>
          find.descendant(of: find.byType(BottomSheet), matching: keyed(key));
      expect(inSheet('arena-game-chain'), findsNothing);
      await tester.tap(inSheet('arena-game-missing'));
      await tester.tap(inSheet('arena-level-extreme'));
      await settle(tester);
      gateway.nextError = TimeoutException('offline');
      await tapKey(tester, 'arena-send-challenge');
      await tapKey(tester, 'arena-send-challenge');
      expect(gateway.created, hasLength(2));
      expect(gateway.created[0], gateway.created[1]);
      expect(gateway.games, [ArenaGame.missing, ArenaGame.missing]);
      for (final sent in gateway.setups) {
        expect(sent.language, 'fr');
        expect(sent.level, ArenaLevel.extreme);
      }
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });

    testWidgets('đổi mức sau khi lỗi mạng là một trận khác', (tester) async {
      await pump(tester, size: const Size(390, 2600));
      gateway.nextError = TimeoutException('offline');
      await tapKey(tester, 'arena-practice');
      await tapKey(tester, 'arena-level-hard');
      await tapKey(tester, 'arena-practice');
      expect(gateway.created[0].$1, isNot(gateway.created[1].$1));
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });

    testWidgets('hộp ở Trang chủ: chọn ngôn ngữ và mức trước khi đấu máy',
        (tester) async {
      setup = const ArenaSetup(language: 'ja', level: ArenaLevel.medium);
      await pump(tester, location: '/home', size: const Size(390, 2600));
      // Japanese has no letter game, so this one opens in English.
      await tapKey(tester, 'home-arena-play-scramble');
      expect(find.text('Tiếng Anh'), findsOneWidget);
      await tester.tap(keyed('arena-language'));
      await settle(tester);
      expect(find.text('Tiếng Nhật'), findsNothing);
      await tester.tap(find.text('Tiếng Tây Ban Nha').last);
      await settle(tester);
      await tapKey(tester, 'arena-level-easy');
      await tapKey(tester, 'home-arena-bot-scramble');
      expect(gateway.setups.single.language, 'es');
      expect(gateway.setups.single.level, ArenaLevel.easy);
    });

    testWidgets('màn sẵn sàng ghi rõ ngôn ngữ và mức', (tester) async {
      gateway.fixedMatch = ArenaMatch.fromJson(
          {..._matchJson(), 'language': 'de', 'level': 'mix'});
      await pump(tester, location: '/solo-arena/$_matchId');
      expect(tester.widget<Text>(keyed('arena-ready-setup')).data,
          'Tiếng Đức · Trộn');
    });

    testWidgets('lời mời cho thấy ngôn ngữ và mức trước khi nhận',
        (tester) async {
      gateway.lobby = [
        ArenaMatch.fromJson({
          ..._matchJson(
              mode: 'friend',
              status: 'waiting',
              host: false,
              opponent: {'id': 'lan', 'name': 'Lan'}),
          'game': 'pairs',
          'language': 'ko',
          'level': 'extreme',
        }),
      ];
      await pump(tester, size: const Size(320, 2600));
      final tile = keyed('arena-match-$_matchId');
      for (final text in ['Tiếng Hàn', 'Cực khó']) {
        expect(
          find.descendant(of: tile, matching: find.textContaining(text)),
          findsWidgets,
          reason: text,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('tiêu đề câu hỏi theo ngôn ngữ của trận', (tester) async {
      await enter(tester, {
        ...scramble,
        'language': 'de',
        'prompt': 'cái bàn',
        'options': ['t', 'i', 's', 'c', 'h'],
        'answer_text': 'tisch',
      });
      expect(find.text('Xếp chữ thành từ tiếng Đức'), findsOneWidget);
    });

    testWidgets('nối từ dùng chữ do máy chủ cho', (tester) async {
      await enter(tester, {
        'game': 'chain',
        'language': 'fr',
        'letter': 'e',
        'prompt': 'café',
        'options': ['eau', 'sel', 'lit', 'mur'],
      });
      expect(find.textContaining('“E”'), findsOneWidget);
    });

    testWidgets('nghe chọn từ đọc đúng ngôn ngữ, bỏ phiên âm', (tester) async {
      await enter(tester, {
        'game': 'listen',
        'language': 'ja',
        'prompt': '冷蔵庫 (れいぞうこ)',
      });
      expect(tts.spoken, ['冷蔵庫']);
      expect(tts.languages, ['ja']);
      expect(find.text('冷蔵庫 (れいぞうこ)'), findsNothing);
    });

    testWidgets('máy không có giọng đọc thì hiện từ', (tester) async {
      tts.hasVoice = false;
      await enter(
          tester, {'game': 'listen', 'language': 'ko', 'prompt': '고양이'});
      expect(find.text('고양이'), findsOneWidget);
    });

    for (final width in const [320.0, 1440.0]) {
      testWidgets('chọn ngôn ngữ, mức và trò không tràn ở $width',
          (tester) async {
        setup = const ArenaSetup(language: 'ja', level: ArenaLevel.mix);
        await pump(tester,
            size: Size(width, 900),
            friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
        expect(tester.takeException(), isNull);
        final sources = keyed('arena-word-sources');
        await tester.scrollUntilVisible(sources, 300,
            scrollable: find.byType(Scrollable).first);
        expect(tester.takeException(), isNull);
        await tapKey(tester, 'arena-challenge-lan');
        expect(keyed('arena-send-challenge'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    test('mặc định theo hồ sơ học; hồ sơ tải lại không đổi lựa chọn', () async {
      final profiles = _FakeProfiles()
        ..profile = const LanguageProfile(
          userId: 'me',
          nativeLanguageCode: 'vi',
          learningLanguageCode: 'de',
          proficiencyLevel: 'intermediate',
        );
      final store = MemoryLanguageProfileStore();
      final container = ProviderContainer(overrides: [
        currentLanguageProfileUserIdProvider.overrideWithValue('me'),
        languageProfileStoreProvider.overrideWithValue(store),
        languageProfileRepositoryProvider.overrideWithValue(profiles),
      ]);
      addTearDown(container.dispose);
      container.listen(arenaSetupProvider, (_, __) {});
      await pumpEventQueue();
      expect(container.read(arenaSetupProvider).language, 'de');
      expect(container.read(arenaSetupProvider).level, ArenaLevel.medium);

      container.read(arenaSetupProvider.notifier).state =
          const ArenaSetup(language: 'ko', level: ArenaLevel.hard);
      profiles.profile = const LanguageProfile(
        userId: 'me',
        nativeLanguageCode: 'vi',
        learningLanguageCode: 'de',
        proficiencyLevel: 'intermediate',
      );
      await container.read(languageProfileProvider.notifier).refresh();
      await pumpEventQueue();
      expect(container.read(arenaSetupProvider).language, 'ko');
      expect(container.read(arenaSetupProvider).level, ArenaLevel.hard);

      // The app teaches Thai, the arena has no Thai words.
      profiles.profile = const LanguageProfile(
        userId: 'me',
        nativeLanguageCode: 'vi',
        learningLanguageCode: 'th',
        proficiencyLevel: 'intermediate',
      );
      await container.read(languageProfileProvider.notifier).refresh();
      await pumpEventQueue();
      expect(container.read(arenaSetupProvider).language, 'en');
    });

    testWidgets('sảnh gửi đúng trò đã chọn', (tester) async {
      await pump(tester);
      await tester.tap(keyed('arena-game-truefalse'));
      await tester.pump();
      await tester.tap(keyed('arena-practice'));
      await settle(tester);
      expect(gateway.games, [ArenaGame.truefalse]);
    });

    testWidgets('Nối từ không chọn được nữa, trận cũ đấu lại thành Đố nghĩa',
        (tester) async {
      expect(ArenaGame.playable, isNot(contains(ArenaGame.chain)));
      expect(ArenaGame.playable.toSet(),
          ArenaGame.values.toSet().difference({ArenaGame.chain}));
      gateway.lobby = [
        ArenaMatch.fromJson({..._matchJson(), 'game': 'chain'}),
      ];
      await pump(tester, size: const Size(390, 2600));
      expect(keyed('arena-game-chain'), findsNothing);
      // An open match keeps its name and can still be played.
      expect(find.text('Nối từ'), findsOneWidget);
      expect(find.text('Vào đấu'), findsOneWidget);

      gateway.fixedMatch = ArenaMatch.fromJson({
        ..._matchJson(
            status: 'completed',
            finished: true,
            opponentScore: 90,
            outcome: 'loss'),
        'game': 'chain',
        'language': 'fr',
        'level': 'hard',
      });
      await tester.tap(find.text('Vào đấu'));
      await settle(tester);
      await tapKey(tester, 'arena-again');
      expect(gateway.games, [ArenaGame.quiz]);
      expect(gateway.setups.single.language, 'fr');
      expect(gateway.setups.single.level, ArenaLevel.hard);
    });

    const trueFalse = {
      'game': 'truefalse',
      'language': 'ja',
      'prompt': '水 (みず)',
      'note': 'lửa',
      'options': ['true', 'false'],
      'meaning': 'nước',
      'skills': {'time': 1, 'shield': 1, 'double': 1},
    };

    testWidgets('đúng hay sai: trả lời đúng rồi hiện nghĩa thật',
        (tester) async {
      await enter(tester, trueFalse, size: const Size(320, 700));
      expect(tester.widget<Text>(keyed('arena-prompt')).data, '水 (みず)');
      expect(tester.widget<Text>(keyed('arena-note')).data, 'lửa');
      expect(find.textContaining('nước'), findsNothing);
      expect(find.bySemanticsLabel('Đúng'), findsOneWidget);
      expect(find.bySemanticsLabel('Sai'), findsOneWidget);
      expect(find.byIcon(Icons.thumb_up_alt_rounded), findsOneWidget);
      expect(find.byIcon(Icons.thumb_down_alt_rounded), findsOneWidget);
      // One of two options taken away would be the answer.
      expect(keyed('arena-skill-fifty'), findsNothing);
      expect(keyed('arena-skill-shield'), findsOneWidget);
      await tester.ensureVisible(keyed('arena-option-0'));
      await tester.tap(keyed('arena-option-0'));
      await tester.tap(keyed('arena-option-1'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.answers, [(2, 0)]);
      expect(tester.widget<Text>(keyed('arena-verdict')).data,
          'Chính xác! +100\n水 (みず) = nước');
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
      await settle(tester);
      await settle(tester);
    });

    testWidgets('số nhiều chỉ hiện khi đã trả lời, rồi có trong phần xem lại',
        (tester) async {
      await enter(
          tester,
          {
            'game': 'quiz',
            'language': 'de',
            'prompt': 'der Stuhl',
            'plurals': [
              {'word': 'der Stuhl', 'plural': 'die Stühle'},
            ],
          },
          size: const Size(390, 1100));
      expect(find.textContaining('Stühle'), findsNothing);
      await tester.ensureVisible(keyed('arena-option-0'));
      final below = tester.getTopLeft(keyed('arena-skill-fifty'));
      await tester.tap(keyed('arena-option-0'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<Text>(keyed('arena-plural')).data,
          'der Stuhl · Số nhiều: die Stühle');
      expect(tester.getTopLeft(keyed('arena-skill-fifty')), below);
      expect(tester.takeException(), isNull);
      await settle(tester);
      await settle(tester);
      await tester.scrollUntilVisible(
          find.text('das Buch · Số nhiều: die Bücher'), 200);
      expect(find.text('der Stuhl · Số nhiều: die Stühle'), findsOneWidget);
    });

    testWidgets('xếp chữ: chỗ cho số nhiều có sẵn, thanh kỹ năng đứng yên',
        (tester) async {
      // Wide, because the test font is: no line may wrap here.
      await enter(
          tester,
          {
            ...scramble,
            'plurals': [
              {'word': 'apple', 'plural': 'apples'},
            ],
          },
          size: const Size(700, 1100));
      final below = tester.getTopLeft(keyed('arena-skill-fifty'));
      for (final index in [0, 4, 3, 1, 2]) {
        await tester.tap(keyed('arena-letter-$index'));
        await tester.pump();
      }
      await tester.tap(keyed('arena-submit'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(keyed('arena-plural'), findsOneWidget);
      expect(tester.getTopLeft(keyed('arena-skill-fifty')), below);
      await settle(tester);
    });

    testWidgets('đúng hay sai: phím mũi tên, sai bị trừ điểm', (tester) async {
      gateway.score = 150;
      await enter(tester, trueFalse, size: const Size(1440, 900));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 100));
      expect(gateway.answers, [(2, 1)]);
      expect(tester.widget<Text>(keyed('arena-verdict')).data,
          'Chưa đúng, trừ 100 điểm\n水 (みず) = nước');
      expect(tester.widget<Text>(keyed('arena-score')).data, '50 điểm');
      expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await settle(tester);
      await settle(tester);
    });

    testWidgets('đúng hay sai: Khiên chặn điểm trừ, không cho chọn lại',
        (tester) async {
      gateway.score = 150;
      await enter(tester, trueFalse);
      await tapKey(tester, 'arena-skill-shield');
      await tester.tap(keyed('arena-option-1'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<Text>(keyed('arena-verdict')).data,
          startsWith('Chưa đúng, nhưng Khiên đã chặn điểm trừ'));
      expect(gateway.score, 150);
      await settle(tester);
      await settle(tester);
    });

    testWidgets('đúng hay sai: nói luật trừ điểm trước khi chơi, xem lại sau',
        (tester) async {
      gateway.fixedMatch =
          ArenaMatch.fromJson({..._matchJson(), 'game': 'truefalse'});
      await pump(tester, location: '/solo-arena/$_matchId');
      expect(find.textContaining('mỗi câu 8 giây'), findsOneWidget);
      expect(find.textContaining('nhầm bị trừ 100 điểm'), findsOneWidget);

      gateway.fixedMatch = ArenaMatch.fromJson({
        ..._matchJson(
            status: 'completed',
            answered: 2,
            finished: true,
            opponentScore: 90,
            outcome: 'loss',
            review: [
              {
                'position': 1,
                'prompt': '水',
                'answer': 'nước',
                'shown': 'lửa',
                'choice': 'true',
                'is_correct': false,
                'points': -100,
              },
              {
                'position': 2,
                'prompt': '山',
                'answer': 'núi',
                'shown': 'núi',
                'choice': null,
                'is_correct': false,
                'points': 0,
              },
            ]),
        'game': 'truefalse',
      });
      gateway.events.add(null);
      await settle(tester);
      expect(find.text('水 = nước'), findsOneWidget);
      expect(find.text('Câu hỏi: “lửa”\nBạn chọn: Đúng'), findsOneWidget);
      expect(find.text('−100'), findsOneWidget);
      expect(find.text('Câu hỏi: “núi”\nBạn chưa kịp trả lời'), findsOneWidget);
    });

    test('điểm trừ và nghĩa thật đọc được từ máy chủ', () {
      final verdict = ArenaVerdict.fromJson({
        'retry': false,
        'is_correct': false,
        'choice': 1,
        'correct_index': 0,
        'answer': null,
        'timed_out': false,
        'points': -100,
        'score': 0,
        'finished': false,
        'meaning': 'nước',
      });
      expect(verdict.points, -100);
      expect(verdict.meaning, 'nước');
      expect(verdict.timedOut, isFalse);
    });

    test('đúng hay sai cần đủ hai lựa chọn và một nghĩa', () {
      final json = {..._turnJson(1), ...trueFalse};
      expect(ArenaTurn.fromJson(json).canUse('shield'), isTrue);
      expect(
          ArenaTurn.fromJson({
            ...json,
            'skills': {'fifty': 3}
          }).canUse('fifty'),
          isFalse);
      expect(() => ArenaTurn.fromJson({...json, 'note': null}),
          throwsFormatException);
      expect(
          () => ArenaTurn.fromJson({
                ...json,
                'options': ['a', 'b', 'c', 'd']
              }),
          throwsFormatException);
    });

    ArenaMatch friendMatch({String status = 'in_progress', int answered = 0}) =>
        ArenaMatch.fromJson(_matchJson(
          mode: 'friend',
          status: status,
          answered: answered,
          opponent: {'id': 'lan', 'name': 'Lan'},
        ));

    testWidgets('sảnh: trận đang chạy thì vào lại được, lời mời thì hủy được',
        (tester) async {
      gateway.lobby = [friendMatch(answered: 1)];
      await pump(tester);
      expect(find.text('Câu 1/2'), findsOneWidget);
      expect(find.text('Vào đấu'), findsOneWidget);

      gateway.lobby = [friendMatch(status: 'waiting')];
      gateway.events.add(null);
      await settle(tester);
      expect(find.text('Đang chờ nhận lời'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await settle(tester);
      expect(gateway.left, [_matchId]);
    });

    testWidgets('rời trận tập giữa chừng: hỏi lại, rồi đóng trận',
        (tester) async {
      gateway.position = 2;
      await pump(tester, location: '/solo-arena/$_matchId');
      await settle(tester);
      await tester.tap(find.byTooltip('Rời trận'));
      await settle(tester);
      await tester.tap(find.text('Chơi tiếp'));
      await settle(tester);
      expect(gateway.left, isEmpty);

      final before = gateway.lobbyLoads;
      // The back button of the phone asks as well.
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(keyed('arena-leave'));
      await settle(tester);
      expect(gateway.left, [_matchId]);
      expect(keyed('arena-lobby'), findsOneWidget);
      expect(gateway.lobbyLoads, greaterThan(before));
    });

    testWidgets('trận tập chưa bắt đầu: Back đóng luôn, không hỏi',
        (tester) async {
      final router = await pump(tester);
      router.push('/solo-arena/$_matchId').ignore();
      await settle(tester);
      final before = gateway.lobbyLoads;
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(gateway.left, [_matchId]);
      expect(keyed('arena-lobby'), findsOneWidget);
      expect(gateway.lobbyLoads, greaterThan(before));
    });

    testWidgets('còn trận dở với bạn: nói rõ và mở lại trận đó',
        (tester) async {
      await pump(tester,
          size: const Size(390, 2600),
          friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
      await tapKey(tester, 'arena-challenge-lan');
      final loads = gateway.lobbyLoads;
      gateway.nextError = const PostgrestException(
          message: 'match_already_open',
          code: 'P0001',
          details: 'invite_received',
          hint: _matchId);
      await tapKey(tester, 'arena-send-challenge');
      expect(find.textContaining('đang mời bạn'), findsOneWidget);
      expect(keyed('arena-finish-first'), findsOneWidget);
      expect(gateway.lobbyLoads, greaterThan(loads));

      gateway.nextError = const PostgrestException(
          message: 'match_already_open',
          code: 'P0001',
          details: 'your_turn',
          hint: _matchId);
      await tapKey(tester, 'arena-send-challenge');
      expect(find.textContaining('đang ở trong một trận khác'), findsOneWidget);
      await tapKey(tester, 'arena-finish-first');
      expect(keyed('arena-start'), findsOneWidget);
    });

    test('máy chủ cũ không gửi chi tiết thì vẫn có thông báo', () {
      expect(
        serverErrorMessage(
            const PostgrestException(message: 'match_already_open')),
        'Hai bạn đang có một trận chưa kết thúc.',
      );
    });

    for (final (size, columns) in const [
      (Size(320, 2600), 2),
      (Size(390, 2600), 3),
      (Size(1200, 2600), 6),
    ]) {
      testWidgets('hộp ở Trang chủ ${size.width}: $columns cột, đấu với máy',
          (tester) async {
        await pump(tester, location: '/home', size: size);
        expect(tester.takeException(), isNull);
        Offset at(ArenaGame game) =>
            tester.getTopLeft(keyed('home-arena-play-${game.name}'));
        const games = ArenaGame.playable;
        expect(find.text('Đấu với máy'), findsNothing);
        expect(find.text('Đấu với bạn'), findsNothing);
        for (final game in games) {
          expect(find.text(game.label), findsOneWidget);
          expect(find.text(game.description), findsNothing);
        }
        for (var index = 1; index < games.length; index++) {
          final firstInRow = at(games[index - index % columns]);
          expect(at(games[index]).dy, firstInRow.dy);
          if (index % columns == 0) {
            expect(firstInRow.dx, at(games[0]).dx);
          } else {
            expect(at(games[index]).dx, greaterThan(at(games[index - 1]).dx));
          }
        }
        await tester.tap(keyed('home-arena-play-pairs'));
        await settle(tester);
        expect(gateway.created, isEmpty);
        expect(find.text('Đấu với máy'), findsOneWidget);
        expect(find.text('Đấu với bạn'), findsOneWidget);
        await tester.tap(keyed('home-arena-bot-pairs'));
        await settle(tester);
        expect(gateway.games, [ArenaGame.pairs]);
        expect(gateway.created.single.$2, isNull);
        expect(keyed('arena-start'), findsOneWidget);
      });
    }

    testWidgets('đóng lựa chọn đối thủ không tạo trận', (tester) async {
      await pump(tester, location: '/home', size: const Size(360, 800));
      await tester.tap(keyed('home-arena-play-quiz'));
      await settle(tester);
      await tester.tapAt(const Offset(12, 12));
      await settle(tester);
      expect(find.text('Đấu với máy'), findsNothing);
      expect(gateway.created, isEmpty);
    });

    testWidgets('hộp ở Trang chủ: chọn bạn rồi thách đấu', (tester) async {
      await pump(tester,
          location: '/home',
          size: const Size(390, 2200),
          friends: const [ArenaFriend(id: 'lan', name: 'Lan')]);
      await tester.tap(keyed('home-arena-play-scramble'));
      await settle(tester);
      await tester.tap(keyed('home-arena-friend-scramble'));
      await settle(tester);
      await tester.tap(keyed('home-arena-pick-lan'));
      await settle(tester);
      await tester.tap(keyed('arena-send-challenge'));
      await settle(tester);
      expect(gateway.created.single.$2, 'lan');
      expect(gateway.games, [ArenaGame.scramble]);
      expect(keyed('arena-room-cancel'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });

    testWidgets('hộp ở Trang chủ: chưa có bạn thì mời tìm bạn', (tester) async {
      final router =
          await pump(tester, location: '/home', size: const Size(390, 2200));
      await tester.tap(keyed('home-arena-play-quiz'));
      await settle(tester);
      await tester.tap(keyed('home-arena-friend-quiz'));
      await settle(tester);
      await tester.tap(find.text('Tìm bạn'));
      await settle(tester);
      expect(router.state.matchedLocation, '/friends');
      expect(gateway.created, isEmpty);
    });
  });
}
