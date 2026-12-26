import 'dart:async';

import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/friends/domain/entities/friend_entity.dart';
import 'package:capy_vocab/features/friends/domain/repositories/friends_repository.dart';
import 'package:capy_vocab/features/friends/presentation/providers/accepted_friends_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friend_activity_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friend_presence_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friends_provider.dart';
import 'package:capy_vocab/features/friends/presentation/screens/friends_leaderboard_screen.dart';
import 'package:capy_vocab/features/friends/presentation/widgets/friend_presence_dot.dart';
import 'package:capy_vocab/features/home/domain/yuzu_leaderboard_period.dart';
import 'package:capy_vocab/features/home/presentation/providers/period_yuzu_leaderboard_provider.dart';
import 'package:capy_vocab/features/home/presentation/widgets/mini_leaderboard_podium.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'friend_requests_workspace_test.dart' as f;

Future<void> pumpScreen(
  WidgetTester tester,
  f.WorkspaceFriendsRepository repository, {
  Size size = const Size(390, 1600),
  bool online = true,
  FriendChatAccess chat = const FriendChatAccess.unavailable(),
  void Function()? onRankingLoad,
  PeriodYuzuLeaderboard Function(YuzuLeaderboardPeriod period)? ranking,
  Future<FriendsRepository?>? pendingRepository,
  Future<Object?> Function()? presence,
  Future<Object?> Function()? activity,
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  addTearDown(repository.dispose);
  final router = GoRouter(
    initialLocation: '/friends',
    routes: [
      GoRoute(
        path: '/friends',
        builder: (_, __) => const FriendsLeaderboardScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        friendsEnabledProvider.overrideWithValue(true),
        operationalChatEnabledProvider.overrideWithValue(false),
        friendsOwnerProvider.overrideWith((_) => f.testOwner),
        friendsRepositoryProvider.overrideWith((ref, owner) async =>
            pendingRepository == null ? repository : await pendingRepository),
        friendsNetworkProvider.overrideWithValue(() async => online),
        friendChatAccessProvider.overrideWith((ref, owner) => chat),
        friendsPresenceLoaderProvider
            .overrideWithValue(presence ?? () async => const {}),
        friendActivityLoaderProvider
            .overrideWithValue(activity ?? () async => const []),
        periodYuzuLeaderboardProvider.overrideWith((ref, period) async {
          onRankingLoad?.call();
          if (ranking != null) return ranking(period);
          throw StateError('No ranking in this test.');
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  settle ? await tester.pumpAndSettle() : await tester.pump();
}

void main() {
  const accept = ValueKey('friend-accept-${f.peerId}');

  testWidgets('an incoming request is accepted on the Friends screen',
      (tester) async {
    final repository = f.WorkspaceFriendsRepository(
      incoming: [f.request(FriendListKind.incoming)],
    );
    var rankingLoads = 0;
    await pumpScreen(tester, repository, onRankingLoad: () => rankingLoads++);
    expect(rankingLoads, 1);
    expect(find.byKey(const Key('friend-incoming-badge')), findsOneWidget);
    expect(find.byKey(const ValueKey('accepted-friend-${f.peerId}')),
        findsNothing);

    await tester.tap(find.byKey(accept));
    await tester.pump();
    repository.cache[FriendListKind.incoming] = [];
    repository.cache[FriendListKind.accepted] = [
      f.request(FriendListKind.accepted),
    ];
    repository.responseBarrier!.complete(FriendMutationResult.accepted);
    await tester.pumpAndSettle();

    expect(repository.responses, [FriendDecision.accept]);
    expect(rankingLoads, 2);
    expect(find.byKey(accept), findsNothing);
    expect(find.text('Đã chấp nhận lời mời kết bạn.'), findsOneWidget);
    expect(find.byKey(const ValueKey('accepted-friend-${f.peerId}')),
        findsOneWidget);
  });

  testWidgets('a dot tells which friend is online and follows changes',
      (tester) async {
    Object? answer = {f.peerId: 'online'};
    var loads = 0;
    await pumpScreen(
      tester,
      f.WorkspaceFriendsRepository()
        ..cache[FriendListKind.accepted] = [f.request(FriendListKind.accepted)],
      presence: () async {
        loads++;
        return answer ?? (throw StateError('offline'));
      },
    );
    final dot = find.byKey(const ValueKey('friend-presence-${f.peerId}'));
    FriendPresence shown() => tester.widget<FriendPresenceDot>(dot).presence;
    expect(shown(), FriendPresence.online);
    expect(find.byTooltip('Đang online'), findsOneWidget);

    Future<void> next(Object? value) async {
      answer = value;
      await tester.pump(friendsPresenceInterval);
      await tester.pumpAndSettle();
    }

    await next({f.peerId: 'idle'});
    expect(shown(), FriendPresence.idle);
    await next(const <String, String>{});
    expect(shown(), FriendPresence.offline);
    // Without an answer nobody is called offline.
    await next(null);
    expect(dot, findsNothing);

    // Nothing is asked while the app is hidden, and at once when it is back.
    final binding = tester.binding;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    final before = loads;
    await tester.pump(friendsPresenceInterval * 3);
    expect(loads, before);
    answer = {f.peerId: 'online'};
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(loads, before + 1);
    expect(shown(), FriendPresence.online);
  });

  testWidgets('sent requests stay folded and nothing shows without requests',
      (tester) async {
    await pumpScreen(
      tester,
      f.WorkspaceFriendsRepository(
        outgoing: [f.request(FriendListKind.outgoing)],
      ),
    );
    expect(find.byKey(const Key('friend-incoming-badge')), findsNothing);
    expect(find.text('Đã gửi · đang chờ phản hồi'), findsNothing);
    await tester.tap(find.byKey(const Key('friend-outgoing-section')));
    await tester.pumpAndSettle();
    expect(find.text('Đã gửi · đang chờ phản hồi'), findsOneWidget);
    expect(find.byKey(accept), findsNothing);
  });

  testWidgets('offline load failure is reported once with a retry',
      (tester) async {
    await pumpScreen(tester, f.WorkspaceFriendsRepository(), online: false);
    expect(find.byKey(const Key('friends-load-error')), findsOneWidget);
    expect(find.textContaining('offline'), findsOneWidget);
  });

  testWidgets('an empty list is only announced once it is really known',
      (tester) async {
    const loading = Key('friends-list-loading');
    final repository = f.WorkspaceFriendsRepository();
    final pending = Completer<FriendsRepository?>();
    await pumpScreen(tester, repository,
        pendingRepository: pending.future, settle: false);
    expect(find.byKey(loading), findsOneWidget);
    expect(find.text('Chưa có bạn bè nào'), findsNothing);
    pending.complete(repository);
    await tester.pumpAndSettle();
    expect(find.byKey(loading), findsNothing);
    expect(find.text('Chưa có bạn bè nào'), findsOneWidget);
  });

  testWidgets('a failed first load never claims there are no friends',
      (tester) async {
    await pumpScreen(tester, f.WorkspaceFriendsRepository(), online: false);
    expect(find.byKey(const Key('friends-load-error')), findsOneWidget);
    expect(find.text('Chưa có bạn bè nào'), findsNothing);
  });

  testWidgets('a local store that cannot open is reported with a retry',
      (tester) async {
    await pumpScreen(tester, f.WorkspaceFriendsRepository(),
        pendingRepository: Future.error(StateError('disk'))..ignore());
    expect(find.byKey(const Key('friends-load-error')), findsOneWidget);
    expect(find.byKey(const Key('friends-list-loading')), findsNothing);
  });

  testWidgets('a friend row opens the shared contact and explains Chat',
      (tester) async {
    await pumpScreen(
      tester,
      f.WorkspaceFriendsRepository(
        accepted: [f.request(FriendListKind.accepted)],
      ),
      chat: const FriendChatAccess.ownLanguageProfileRequired(),
    );
    expect(find.byKey(const Key('accepted-friends-chat-gate')), findsOneWidget);
    expect(find.text('🔥 7'), findsOneWidget);
    expect(find.text('⭐ 42'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('accepted-friend-profile-${f.peerId}')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('320px with large text does not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpScreen(
      tester,
      f.WorkspaceFriendsRepository(
        incoming: [
          f.request(FriendListKind.incoming,
              displayName: 'Một cái tên rất dài'),
        ],
        outgoing: [f.request(FriendListKind.outgoing, id: f.peerTwoId)],
        accepted: [f.request(FriendListKind.accepted, id: f.conversationId)],
      ),
      size: const Size(320, 1800),
    );
    expect(find.text('Bảng Xếp Hạng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaderboard defaults to total and switches all earning periods',
      (tester) async {
    final repository = f.WorkspaceFriendsRepository();
    await pumpScreen(tester, repository,
        ranking: (period) => PeriodYuzuLeaderboard(entries: [
              MiniLeaderboardEntry(
                  userId: f.testOwner.userId,
                  displayName: 'Demo 1',
                  weeklyYuzu: switch (period) {
                    YuzuLeaderboardPeriod.total => 420,
                    YuzuLeaderboardPeriod.day => 123,
                    YuzuLeaderboardPeriod.week => 234,
                    YuzuLeaderboardPeriod.month => 456,
                  },
                  rankPosition: 1),
            ], updatedAt: DateTime.utc(2026, 9, 27)));
    final selector = find.byKey(const Key('home-leaderboard-period-selector'));
    expect(find.text('Tổng'), findsOneWidget);
    expect(find.text('420'), findsOneWidget);
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Tháng này'), findsOneWidget);
    expect(
      tester
          .widget<Container>(
              find.byKey(const Key('home-leaderboard-period-total')))
          .color,
      AppColors.yellow,
    );
    expect(
      tester
          .getTopLeft(find.byKey(const Key('home-leaderboard-period-total')))
          .dy,
      closeTo(tester.getBottomLeft(selector).dy - 8, 1),
    );
    expect(
      tester
          .getTopRight(find.byKey(const Key('home-leaderboard-period-day')))
          .dx,
      closeTo(tester.getTopRight(selector).dx, 1),
    );
    await tester.tap(find.text('Hôm nay'));
    await tester.pumpAndSettle();
    expect(find.text('123'), findsOneWidget);
    expect(find.text('Bạn (Demo 1)'), findsOneWidget);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Container>(
              find.byKey(const Key('home-leaderboard-period-day')))
          .color,
      AppColors.yellow,
    );
    await tester.tap(find.text('Tháng này'));
    await tester.pumpAndSettle();
    expect(find.text('456'), findsOneWidget);
    expect(find.text('123'), findsNothing);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tuần này'));
    await tester.pumpAndSettle();
    expect(find.text('234'), findsOneWidget);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tổng').last);
    await tester.pumpAndSettle();
    expect(find.text('420'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('friends are ordered by who used the app last', (tester) async {
    Object? answer = [f.peerTwoId, f.peerId];
    var asked = 0;
    await pumpScreen(
      tester,
      f.WorkspaceFriendsRepository(accepted: [
        f.request(FriendListKind.accepted),
        f.request(FriendListKind.accepted, id: f.peerTwoId),
      ]),
      activity: () async {
        asked++;
        return answer ?? (throw StateError('offline'));
      },
    );
    double top(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('accepted-friend-$id'))).dy;
    expect(top(f.peerId), lessThan(top(f.peerTwoId)));
    expect(asked, 0);

    final recent = find.byKey(const Key('friend-order-recentActivity'));
    await tester.tap(recent);
    await tester.pumpAndSettle();
    expect(top(f.peerTwoId), lessThan(top(f.peerId)));
    await tester.tap(find.byKey(const Key('friend-order-usual')));
    await tester.pumpAndSettle();
    expect(top(f.peerId), lessThan(top(f.peerTwoId)));

    // Without an answer everybody stays in the list, and it is said.
    answer = null;
    await tester.tap(recent);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('friend-order-failed')), findsOneWidget);
    expect(top(f.peerId), lessThan(top(f.peerTwoId)));
  });
}
