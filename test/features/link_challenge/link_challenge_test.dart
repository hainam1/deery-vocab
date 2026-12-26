import 'package:capy_vocab/core/routes/app_router.dart';
import 'package:capy_vocab/features/link_challenge/data/link_challenge_gateway.dart';
import 'package:capy_vocab/features/link_challenge/data/visitor_attempts.dart';
import 'package:capy_vocab/features/link_challenge/domain/link_challenge.dart';
import 'package:capy_vocab/features/link_challenge/presentation/link_challenge_claim_runtime.dart';
import 'package:capy_vocab/features/link_challenge/presentation/link_challenge_provider.dart';
import 'package:capy_vocab/features/link_challenge/presentation/link_challenge_screen.dart';
import 'package:capy_vocab/features/link_challenge/presentation/my_challenges_screen.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:capy_vocab/shared/widgets/top_notification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _code = 'ab12cd34ef';

ChallengeAttempt _attempt(
        {int score = 0, int answered = 0, bool done = false}) =>
    ChallengeAttempt(
      id: 'attempt-1',
      score: score,
      correct: score ~/ 100,
      answered: answered,
      finished: done,
      guestNumber: 0,
      isGuest: true,
    );

class _FakeGateway implements LinkChallengeGateway {
  ChallengeAttempt? attempt;
  bool offline = false;
  final claimed = <String>[];
  Object? claimError;
  ArenaSetup setup = const ArenaSetup();
  final created = <ArenaSetup>[];
  List<LinkChallenge> links = const [];

  LinkChallenge _link({String? gift}) => LinkChallenge(
        code: _code,
        setup: setup,
        seconds: 60,
        questionCount: 10,
        expiresAt: DateTime.utc(2030),
        expired: false,
        isHost: false,
        hostId: null,
        hostName: 'Linh',
        hostLoadout: const {'pet': 'pet_capy', 'background': 'bg_meadow'},
        hostScore: 500,
        players: 3,
        top: const [
          ChallengePlayer(
              name: 'Linh',
              guestNumber: 1,
              score: 500,
              isHost: true,
              isMe: false),
          ChallengePlayer(
              name: null,
              guestNumber: 0,
              score: 300,
              isHost: false,
              isMe: false),
        ],
        rank: 1,
        attempt: attempt,
        gift: gift,
      );

  @override
  Future<LinkChallenge> open(String code, {String? attemptId}) async => _link();

  @override
  Future<ChallengeGame> start(String code) async => ChallengeGame(
        attempt: attempt = _attempt(),
        remaining: const Duration(seconds: 60),
        questions: [
          for (var i = 1; i <= 10; i++)
            ChallengeQuestion(
              position: i,
              prompt: 'word$i',
              options: ['a$i', 'b$i', 'c$i', 'd$i'],
            ),
        ],
      );

  @override
  Future<ChallengeVerdict> answer(String id, int position, int choice) async {
    if (offline) throw Exception('offline');
    attempt = _attempt(
      score: attempt!.score + (choice == 0 ? 100 : 0),
      answered: position,
      done: position == 10,
    );
    return ChallengeVerdict(
      attempt: attempt!,
      accepted: true,
      isCorrect: choice == 0,
      correctIndex: 0,
      points: choice == 0 ? 100 : 0,
    );
  }

  @override
  Future<LinkChallenge> finish(String attemptId) async {
    attempt = _attempt(
        score: attempt!.score, answered: attempt!.answered, done: true);
    return _link();
  }

  @override
  Future<LinkChallenge> claim(String attemptId) async {
    if (claimError != null) throw claimError!;
    claimed.add(attemptId);
    return _link(gift: 'pet_hamster');
  }

  @override
  Future<LinkChallenge> create({ArenaSetup setup = const ArenaSetup()}) async {
    created.add(setup);
    this.setup = setup;
    return _link();
  }

  @override
  Future<List<LinkChallenge>> mine() async => links;
  @override
  Future<void> befriend(String userId) => throw UnimplementedError();
}

final _owner = StateProvider<String?>((_) => null);

Future<_FakeGateway> _open(WidgetTester tester,
    {Size size = const Size(390, 844),
    ArenaSetup setup = const ArenaSetup()}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final gateway = _FakeGateway()..setup = setup;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        linkChallengeGatewayProvider.overrideWithValue(gateway),
        shopOwnerProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size, disableAnimations: true),
          child: const TopNotificationHost(
            child: LinkChallengeScreen(code: _code),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return gateway;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump();
}

void main() {
  test('chỉ trang chia sẻ mở được khi chưa đăng nhập', () {
    expect(isPublicPage('/quiz'), isTrue);
    expect(isPublicPage(challengeRoute(_code)), isTrue);
    for (final private in ['/home', '/challenge', '/chat', '/c', '/settings']) {
      expect(isPublicPage(private), isFalse, reason: private);
    }
  });

  for (final size in const [Size(390, 844), Size(1440, 900), Size(320, 568)]) {
    testWidgets('khách chơi đủ 10 câu rồi mới được mời đăng ký ở ${size.width}',
        (tester) async {
      await _open(tester, size: size);
      expect(find.text('Linh được 500 điểm. Cậu dám không?'), findsOneWidget);
      expect(find.byKey(const Key('link-challenge-sign-up')), findsNothing);
      await _tapKey(tester, 'link-challenge-start');
      expect(find.text('word1'), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        // Six right, four wrong.
        await _tapKey(tester, 'link-challenge-option-${i < 6 ? 0 : 1}');
        await tester.pump(const Duration(milliseconds: 600));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('link-challenge-result')), findsOneWidget);
      expect(find.text('Cậu vượt Linh 100 điểm!'), findsOneWidget);
      expect(find.byKey(const Key('link-challenge-sign-up')), findsOneWidget);
      expect(await const VisitorAttempts().pending(), 'attempt-1');
      expect(await const VisitorAttempts().of(_code), 'attempt-1');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hết 60 giây thì dừng và giữ điểm đang có', (tester) async {
    await _open(tester);
    await _tapKey(tester, 'link-challenge-start');
    await _tapKey(tester, 'link-challenge-option-0');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text('Còn kém Linh 400 điểm.'), findsOneWidget);
  });

  testWidgets('mất mạng thì trả lời lại được đúng câu đó', (tester) async {
    final gateway = await _open(tester);
    await _tapKey(tester, 'link-challenge-start');
    gateway.offline = true;
    await _tapKey(tester, 'link-challenge-option-0');
    expect(find.text('Chưa kết nối được. Kiểm tra mạng rồi thử lại.'),
        findsOneWidget);
    expect(find.text('word1'), findsOneWidget);
    gateway.offline = false;
    await _tapKey(tester, 'link-challenge-option-0');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('word2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
  });

  for (final (name, error, stillPending) in [
    ('thành công', null, false),
    (
      'bị từ chối',
      const PostgrestException(message: 'challenge_already_played'),
      false
    ),
    ('mất mạng', Exception('offline'), true),
  ]) {
    testWidgets('giữ điểm sau khi đăng ký: $name', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await const VisitorAttempts().save(_code, 'attempt-1');
      final gateway = _FakeGateway()..claimError = error;
      final container = ProviderContainer(overrides: [
        linkChallengeGatewayProvider.overrideWithValue(gateway),
        shopOwnerProvider.overrideWith((ref) => ref.watch(_owner)),
      ]);
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: TopNotificationHost(
              child: LinkChallengeClaimRuntime(child: SizedBox()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(gateway.claimed, isEmpty);
      container.read(_owner.notifier).state = 'new-user';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(gateway.claimed, error == null ? ['attempt-1'] : isEmpty);
      expect(await const VisitorAttempts().pending(),
          stillPending ? 'attempt-1' : isNull);
      await tester.pump(const Duration(seconds: 6));
    });
  }

  test('link ghi ngôn ngữ và mức; link cũ là tiếng Anh, mức dễ', () {
    final json = <String, Object?>{
      'code': _code,
      'seconds': 60,
      'questions': 10,
      'expires_at': '2030-01-01T00:00:00Z',
      'expired': false,
      'is_host': false,
      'host_loadout': <String, Object?>{},
      'players': 0,
      'top': <Object?>[],
    };
    final old = LinkChallenge.fromJson(json).setup;
    expect(old.language, 'en');
    expect(old.level, ArenaLevel.easy);
    final setup =
        LinkChallenge.fromJson({...json, 'language': 'ko', 'level': 'mix'})
            .setup;
    expect(setup.language, 'ko');
    expect(setup.level, ArenaLevel.mix);
  });

  testWidgets('người mở link thấy ngôn ngữ và mức trước khi chơi',
      (tester) async {
    await _open(tester,
        size: const Size(320, 700),
        setup: const ArenaSetup(language: 'de', level: ArenaLevel.extreme));
    expect(find.textContaining('tiếng Đức'), findsOneWidget);
    expect(find.textContaining('cực khó'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in const [320.0, 1440.0]) {
    testWidgets('tạo link gửi ngôn ngữ và mức đã chọn ở $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final gateway = _FakeGateway()
        ..setup = const ArenaSetup(language: 'ko', level: ArenaLevel.hard);
      gateway.links = [gateway._link()];
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const MyChallengesScreen()),
        GoRoute(
            path: '/c/:code',
            builder: (_, state) =>
                Text('link ${state.pathParameters['code']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          linkChallengeGatewayProvider.overrideWithValue(gateway),
          shopOwnerProvider.overrideWithValue('me'),
          arenaSetupProvider.overrideWith((_) => const ArenaSetup()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Tiếng Hàn · Khó'), findsOneWidget);

      await _tapKey(tester, 'arena-language');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếng Nhật').last);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'arena-level-medium');
      await _tapKey(tester, 'challenge-create');
      await tester.pumpAndSettle();
      expect(gateway.created.single.language, 'ja');
      expect(gateway.created.single.level, ArenaLevel.medium);
      expect(find.text('link $_code'), findsOneWidget);
    });
  }

  test('khách luôn có tên con vật, không bao giờ trống', () {
    expect(guestName(0), 'Gấu Trúc giấu tên');
    expect(guestName(999), isNotEmpty);
  });
}
