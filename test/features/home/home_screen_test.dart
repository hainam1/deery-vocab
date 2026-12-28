import 'dart:async';

import 'package:capy_vocab/features/solo_arena/presentation/widgets/home_arena_card.dart';
import 'package:capy_vocab/features/home/presentation/providers/home_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/daily_lesson_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/daily_mission_provider.dart';
import 'package:capy_vocab/features/home/presentation/screens/home_screen.dart';
import 'package:capy_vocab/features/home/presentation/widgets/mini_leaderboard_podium.dart';
import 'package:capy_vocab/features/home/domain/daily_mission.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_session_controller.dart';
import 'package:capy_vocab/features/mini_games/presentation/providers/lesson_session_provider.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:capy_vocab/features/my_words/my_words.dart';
import 'package:capy_vocab/features/my_words/word_memory.dart';
import 'package:flutter/material.dart';
import 'package:capy_vocab/features/home/data/remote/streak_flame_gateway.dart';
import 'package:capy_vocab/features/home/presentation/providers/streak_flame_provider.dart';
import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:capy_vocab/features/pet_shop/data/shop_gateway.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/pet_shop/presentation/widgets/learning_map_art.dart';
import 'package:capy_vocab/features/scene_sound/scene_sound_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// With a space that does not break.
const _litLabel = 'Đã thắp hôm\u00a0nay';

void main() {
  final updatedAt = DateTime(2026, 9, 27, 8, 30);
  late HomeState dashboard;
  late DailyLessonOverview lessonOverview;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dashboard = HomeState(
      userId: 'owner-1',
      displayName: 'Demo 1',
      yuzuBalance: 420,
      pendingYuzu: 35,
      streakDays: 7,
      updatedAt: updatedAt,
    );
    lessonOverview = buildDailyLessonOverview(
      snapshots: const [],
      selection: HomeLessonMapSelection(
        period: LessonMapPeriod.week,
        anchorDay: DateTime.utc(2026, 9, 27),
      ),
      boundary: const AccountDayBoundary(Duration.zero),
      now: DateTime.utc(2026, 9, 27, 8, 30),
      dailyTarget: 10,
    );
  });

  testWidgets('renders H1 state without a manual coin reward action', (
    tester,
  ) async {
    final router = _router();
    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 3,
        lessonOverview: lessonOverview,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('420 xu vàng'), findsOneWidget);
    expect(find.text('35 xu vàng đang chờ đồng bộ'), findsOneWidget);
    expect(find.text('Chào Demo 1!'), findsOneWidget);
    expect(find.text('7 ngày liên tiếp'), findsNothing);
    expect(find.byKey(const Key('home-streak-summary')), findsOneWidget);
    expect(find.text('7 ngày học liên tục'), findsOneWidget);
    expect(find.byKey(const Key('home-unread-badge')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Thắp lửa'), findsOneWidget);
    expect(find.textContaining('Điểm danh'), findsNothing);
    // Learning and the map come first, then the games. The ranking is with the
    // friends, the scan button in the bar at the bottom only.
    final order = [
      for (final key in const [
        'home-daily-task-card',
        'home-lesson-map-grid',
        'home-fun',
        'home-arena-class',
      ])
        tester.getTopLeft(find.byKey(Key(key))).dy,
    ];
    expect(order, [...order]..sort());
    expect(find.byKey(const Key('home-mini-leaderboard')), findsNothing);

    final notificationButton =
        find.byKey(const Key('home-notification-button'));
    final semanticsHandle = tester.ensureSemantics();
    expect(
      tester.getSemantics(notificationButton).label,
      'Thông báo, 3 thông báo chưa đọc',
    );
    semanticsHandle.dispose();
    router.dispose();
  });

  testWidgets('pet card opens the arena and the shop at 320px', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview));
    await tester.pumpAndSettle();
    for (final (key, page) in [
      ('home-pet-arena', 'Arena'),
      ('home-pet-wardrobe', 'Shop'),
    ]) {
      router.go('/home');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(find.text(page), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('flame increases once and never opens capture', (tester) async {
    var openedScan = false;
    var openedLesson = false;
    final gateway = _TestFlameGateway();
    final router = _router(
        onScan: () => openedScan = true, onLesson: (_) => openedLesson = true);
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
        flameGateway: gateway,
        clock: () => DateTime.utc(2026, 10, 8, 1)));
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('home-light-the-flame-button'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('8 ngày học liên tục'), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('8 ngày học liên tục'), findsOneWidget);
    expect(find.text('9 ngày học liên tục'), findsNothing);
    expect(openedScan, isFalse);
    expect(openedLesson, isFalse);
    expect(gateway.calls, 1);
    expect(find.text('Thắp lửa'), findsNothing);
    expect(find.text(_litLabel), findsOneWidget);
  });

  testWidgets('a lit flame is grey until midnight of the account, then green',
      (tester) async {
    // The account lives in New York; midnight there is 05:00 UTC.
    var now = DateTime.utc(2026, 12, 25, 4, 30);
    const userId = '00000000-0000-4000-8000-000000000001';
    final gateway = _TestFlameGateway()..days = {'2026-12-23', '2026-12-24'};
    final router = _router();
    addTearDown(router.dispose);
    final day = DateTime.utc(2026, 12, 24);
    await tester.pumpWidget(_TestApp(
      router: router,
      dashboard: HomeState(
          userId: userId,
          displayName: 'Demo 1',
          yuzuBalance: 0,
          pendingYuzu: 0,
          streakDays: 7,
          updatedAt: updatedAt),
      unreadNotifications: 0,
      lessonOverview: lessonOverview,
      flameGateway: gateway,
      clock: () => now,
      mission: DailyMission(
        userId: userId,
        day: day,
        timeZone: 'America/New_York',
        targetWords: 10,
        createdAt: day,
        startsAt: DateTime.utc(2026, 12, 24, 5),
        endsAt: DateTime.utc(2026, 12, 25, 5),
        nextDayEndsAt: DateTime.utc(2026, 12, 26, 5),
      ),
    ));
    await tester.pumpAndSettle();
    StickerButton button() => tester.widget(find.descendant(
        of: find.byKey(const Key('home-light-the-flame-button')),
        matching: find.byType(StickerButton)));

    expect(button().onPressed, isNull);
    final label = tester.widget<Text>(find.text(_litLabel));
    expect(AppColors.contrast(label.style!.color!, button().surfaceColor),
        greaterThanOrEqualTo(4.5));
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Đã thắp hôm nay')),
      matchesSemantics(
          label: 'Đã thắp hôm nay',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false),
    );
    semantics.dispose();

    Future<void> wait(Duration time) async {
      now = now.add(time);
      await tester.pump(time);
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 2; i++) {
      await wait(const Duration(minutes: 10));
    }
    expect(find.text(_litLabel), findsOneWidget);
    await wait(const Duration(minutes: 10));
    expect(find.text(_litLabel), findsNothing);
    expect(find.text('Thắp lửa'), findsOneWidget);
    expect(button().surfaceColor, AppColors.duoGreen);
    expect(button().onPressed, isNotNull);

    // Lit on another device while this one was in the background.
    gateway.days = {'2026-12-24', '2026-12-25'};
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text(_litLabel), findsOneWidget);
  });

  testWidgets('the pet scene has two icon buttons without text',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview));
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    for (final (key, label) in [
      ('home-pet-arena', 'Đấu trường'),
      ('home-pet-wardrobe', 'Thay đồ'),
    ]) {
      final button = find.byKey(Key(key));
      expect(find.descendant(of: button, matching: find.byType(RichText)),
          findsOneWidget,
          reason: 'only the icon');
      expect(find.descendant(of: button, matching: find.text(label)),
          findsNothing);
      expect(find.descendant(of: button, matching: find.byTooltip(label)),
          findsOneWidget);
      expect(
          find.descendant(of: button, matching: find.bySemanticsLabel(label)),
          findsOneWidget);
      final size = tester.getSize(button);
      expect(size.width, inInclusiveRange(44, 48));
      expect(size.height, inInclusiveRange(44, 48));
    }
    semantics.dispose();
  });

  testWidgets('failed flame request preserves the streak and allows retry',
      (tester) async {
    final gateway = _TestFlameGateway()..fail = true;
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
        flameGateway: gateway));
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('home-light-the-flame-button'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('7 ngày học liên tục'), findsOneWidget);
    expect(find.text('Chưa thắp lửa được. Kiểm tra kết nối và thử lại.'),
        findsOneWidget);
    gateway.fail = false;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('8 ngày học liên tục'), findsOneWidget);
  });

  testWidgets('missing flame RPC reports backend rollout instead of connection',
      (tester) async {
    final gateway = _TestFlameGateway()
      ..error =
          const PostgrestException(message: 'Missing RPC', code: 'PGRST202');
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
        flameGateway: gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-light-the-flame-button')));
    await tester.pumpAndSettle();
    expect(find.text('7 ngày học liên tục'), findsOneWidget);
    expect(
        find.text(
            'Tính năng thắp lửa chưa được cập nhật trên máy chủ. Vui lòng thử lại sau.'),
        findsOneWidget);
  });

  testWidgets('keeps settings and class navigation working', (tester) async {
    var navigatedToSettings = false;
    final router = _router(
      onSettings: () => navigatedToSettings = true,
    );

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
      ),
    );
    await tester.pumpAndSettle();

    final settings = find.byKey(const Key('home-settings-button'));
    expect(tester.widget(settings), isA<StickerButton>());
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(navigatedToSettings, isTrue);
    router.dispose();
  });

  testWidgets('shows the cached timestamp when Home is offline',
      (tester) async {
    final router = _router();
    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard.copyWith(isOffline: true),
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-offline-notice')), findsOneWidget);
    expect(
      find.text('Đang offline · dữ liệu Home cập nhật lần cuối 27/09 08:30'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    router.dispose();
  });

  testWidgets('H1 layout does not overflow on a narrow phone viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _router();

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 125,
        lessonOverview: lessonOverview,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('99+'), findsOneWidget);
    expect(tester.takeException(), isNull);
    router.dispose();
  });

  testWidgets('renders H2 daily goal and opens capture for an empty day', (
    tester,
  ) async {
    var openedScan = false;
    final router = _router(onScan: () => openedScan = true);
    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-daily-task-card')), findsOneWidget);
    expect(find.byKey(const Key('home-daily-task-action')), findsNothing);
    expect(find.text('Mục tiêu: 10 từ'), findsNothing);
    await _expandDailyTask(tester);
    expect(find.text('Mục tiêu: 10 từ'), findsOneWidget);
    expect(find.text('0/10 từ hợp lệ'), findsOneWidget);
    expect(find.text('Còn thiếu: 10 từ'), findsOneWidget);
    expect(find.text('Chụp thêm ảnh để mở'), findsWidgets);
    expect(find.byKey(const Key('home-lesson-map-grid')), findsOneWidget);

    await tester.tap(find.text('Nhiệm vụ hôm nay'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-daily-task-action')), findsNothing);
    expect(find.text('Mục tiêu: 10 từ'), findsNothing);
    await _expandDailyTask(tester);

    await _expandDailyTask(tester);
    final dailyTaskAction = find.byKey(const Key('home-daily-task-action'));
    await tester.ensureVisible(dailyTaskAction);
    await tester.tap(dailyTaskAction);
    await tester.pumpAndSettle();
    expect(openedScan, isTrue);
    router.dispose();
  });

  testWidgets('H2C offers recovery actions and a day filter menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var openedScan = false;
    Uri? openedStorage;
    final overview = _overviewWithBlurryPhoto();
    final router = _router(
      onScan: () => openedScan = true,
      onStorage: (uri) => openedStorage = uri,
    );

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: overview,
      ),
    );
    await tester.pumpAndSettle();

    final filter = find.byKey(const Key('home-lesson-period-toggle'));
    await tester.ensureVisible(filter);
    expect(find.descendant(of: filter, matching: find.text('Lọc ngày')),
        findsOneWidget);
    expect(
        find.descendant(
            of: filter, matching: find.byIcon(Icons.calendar_month_rounded)),
        findsOneWidget);
    expect(tester.getSize(filter).height, greaterThanOrEqualTo(48));
    expect(find.byKey(const Key('home-lesson-period-previous')), findsNothing);
    expect(find.byKey(const Key('home-lesson-period-next')), findsNothing);
    expect(find.text('Đang ở hôm nay'), findsNothing);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text('7 ngày'), findsNothing);
    expect(find.text('1 tháng'), findsNothing);
    expect(find.byType(PopupMenuItem<String>), findsNothing);
    expect(
        find.byKey(const Key('home-map-date-filter-dialog')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    final retake = find.byKey(const Key('home-retake-photo-action'));
    await _expandDailyTask(tester);
    await tester.ensureVisible(retake);
    expect(tester.getSize(retake).height, 48);
    await tester.tap(retake);
    await tester.pumpAndSettle();
    expect(openedScan, isTrue);

    router.go('/home');
    await tester.pumpAndSettle();
    final choose = find.byKey(const Key('home-choose-same-day-action'));
    await _expandDailyTask(tester);
    await tester.ensureVisible(choose);
    expect(tester.getSize(choose).height, 48);
    await tester.tap(choose);
    await tester.pumpAndSettle();

    expect(openedStorage?.path, '/storage');
    expect(
      openedStorage?.queryParameters['from'],
      overview.todayNode.startsAt.millisecondsSinceEpoch.toString(),
    );
    expect(
      openedStorage?.queryParameters['to'],
      overview.todayNode.endsAt.millisecondsSinceEpoch.toString(),
    );
    router.dispose();
  });

  testWidgets('H2D Home remains usable at 320px and 200% Android text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final router = _router();

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 125,
        lessonOverview: _overviewWithBlurryPhoto(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-daily-task-card')), findsOneWidget);
    expect(find.byKey(const Key('home-lesson-period-previous')), findsNothing);
    expect(find.byKey(const Key('home-lesson-period-next')), findsNothing);
    await _expandDailyTask(tester);
    expect(find.byKey(const Key('home-retake-photo-action')), findsOneWidget);
    expect(
        find.byKey(const Key('home-choose-same-day-action')), findsOneWidget);
    expect(tester.takeException(), isNull);
    router.dispose();
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets(
        'Home scrolls the map above navigation at text scale $textScale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(_TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: lessonOverview,
      ));
      await tester.pumpAndSettle();
      await _expandDailyTask(tester);
      await _toggleMap(tester);
      final scrollable = find
          .descendant(
            of: find.byKey(const Key('home-scroll-view')),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final lastContent = find.byType(HomeArenaCard);
      expect(
          tester.getBottomLeft(lastContent).dy,
          lessThan(tester
              .getTopLeft(find.byKey(const Key('bottom-nav-responsive-frame')))
              .dy));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('H3D ready mission opens the owner-scoped lesson route', (
    tester,
  ) async {
    const userId = '00000000-0000-4000-8000-000000000001';
    final day = DateTime.utc(2026, 9, 27);
    final mission = DailyMission(
      userId: userId,
      day: day,
      timeZone: 'Asia/Bangkok',
      targetWords: 2,
      createdAt: day,
      startsAt: day,
      endsAt: day.add(const Duration(days: 1)),
      nextDayEndsAt: day.add(const Duration(days: 2)),
    );
    final node = DailyLessonNode(
      day: day,
      startsAt: mission.startsAt,
      endsAt: mission.endsAt,
      status: DailyLessonStatus.ready,
      targetWords: 2,
      validWords: 2,
      correctWords: 0,
      photoCount: 1,
      projectedYuzu: 100,
      exclusionReasons: const {},
      photoNoteIds: const ['photo-note-1'],
      hasSystemPending: false,
    );
    final overview = DailyLessonOverview(
      today: day,
      selection: HomeLessonMapSelection(
        period: LessonMapPeriod.week,
        anchorDay: day,
      ),
      nodes: [node],
      todayNode: node,
      dailyTarget: 2,
      usesDeviceTimeZoneFallback: false,
    );
    DailyLessonStartRequest? launch;
    final router = _router(
      onLesson: (request) => launch = request as DailyLessonStartRequest,
    );

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: overview,
        mission: mission,
      ),
    );
    await tester.pumpAndSettle();
    await _expandDailyTask(tester);
    final dailyTaskAction = find.byKey(const Key('home-daily-task-action'));
    await tester.ensureVisible(dailyTaskAction);
    await tester.tap(dailyTaskAction);
    await tester.pumpAndSettle();

    expect(launch, isNotNull);
    expect(launch!.userId, userId);
    expect(launch!.missionDate, day);
    expect(launch!.photoNoteIds, ['photo-note-1']);
    expect(launch!.nextDayEndsAt, mission.nextDayEndsAt);
    router.dispose();
  });

  for (final elsewhere in [false, true]) {
    testWidgets(
        elsewhere
            ? 'a lesson finished on another device opens as free practice'
            : 'a lesson without new photos takes the older words', (
      tester,
    ) async {
      const userId = '00000000-0000-4000-8000-000000000001';
      final day = DateTime.utc(2026, 9, 27);
      final mission = DailyMission(
        userId: userId,
        day: day,
        timeZone: 'Asia/Bangkok',
        targetWords: 2,
        createdAt: day,
        startsAt: day,
        endsAt: day.add(const Duration(days: 1)),
        nextDayEndsAt: day.add(const Duration(days: 2)),
      );
      final node = DailyLessonNode(
        day: day,
        startsAt: mission.startsAt,
        endsAt: mission.endsAt,
        status:
            elsewhere ? DailyLessonStatus.completed : DailyLessonStatus.ready,
        targetWords: 2,
        validWords: elsewhere ? 2 : 0,
        reviewWords: elsewhere ? 0 : 2,
        completedOnOtherDevice: elsewhere,
        correctWords: 0,
        photoCount: elsewhere ? 1 : 0,
        projectedYuzu: 100,
        exclusionReasons: const {},
        photoNoteIds: [if (elsewhere) 'photo-note-1'],
        hasSystemPending: false,
      );
      LessonStartRequest? launch;
      final router = _router(onLesson: (request) => launch = request);
      addTearDown(router.dispose);
      MyWord word(String word, Set<String> photos) => MyWord(
            word: word,
            language: 'en',
            photoNoteIds: const ['p1', 'p2'],
            lessonPhotoIds: photos,
          );
      await tester.pumpWidget(
        _TestApp(
          router: router,
          dashboard: dashboard,
          unreadNotifications: 0,
          lessonOverview: DailyLessonOverview(
            today: day,
            selection: HomeLessonMapSelection(
              period: LessonMapPeriod.week,
              anchorDay: day,
            ),
            nodes: [node],
            todayNode: node,
            dailyTarget: 2,
            usesDeviceTimeZoneFallback: false,
          ),
          mission: mission,
          wordsByNeed: (
            today: [
              word('cup', const {'p1'})
            ],
            due: [
              word('cup', const {'p1'})
            ],
            fresh: [word('no place', const {})],
            resting: [
              word('pen', const {'p2'})
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Flashcard · ôn hôm nay 1 từ'), findsOneWidget);
      await _expandDailyTask(tester);
      expect(find.byKey(const Key('home-review-word-count')),
          elsewhere ? findsNothing : findsOneWidget);
      expect(find.byKey(const Key('home-more-photos-action')),
          elsewhere ? findsNothing : findsOneWidget);
      final action = find.byKey(const Key('home-daily-task-action'));
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      if (elsewhere) {
        final review = launch! as ReviewLessonStartRequest;
        expect(review.photoNoteIds, ['photo-note-1']);
      } else {
        final daily = launch! as DailyLessonStartRequest;
        expect(daily.reviewWords.map((word) => word.word), ['cup', 'pen']);
        expect(daily.reviewWords.last.photoNoteIds, {'p2'});
      }
    });
  }

  testWidgets('H5 completed mission opens the one-third rewarded replay',
      (tester) async {
    const userId = '00000000-0000-4000-8000-000000000001';
    final day = DateTime.utc(2026, 10, 4);
    final mission = DailyMission(
      userId: userId,
      day: day,
      timeZone: 'Asia/Bangkok',
      targetWords: 10,
      createdAt: day,
      startsAt: DateTime.utc(2026, 10, 3, 17),
      endsAt: DateTime.utc(2026, 10, 4, 17),
      nextDayEndsAt: DateTime.utc(2026, 10, 5, 17),
    );
    final node = DailyLessonNode(
      day: day,
      startsAt: mission.startsAt,
      endsAt: mission.endsAt,
      status: DailyLessonStatus.completed,
      targetWords: 10,
      validWords: 10,
      correctWords: 10,
      photoCount: 1,
      projectedYuzu: 100,
      exclusionReasons: const {},
      photoNoteIds: const ['photo-note-1'],
      hasSystemPending: false,
    );
    final overview = DailyLessonOverview(
      today: day,
      selection: HomeLessonMapSelection(
        period: LessonMapPeriod.week,
        anchorDay: day,
      ),
      nodes: [node],
      todayNode: node,
      dailyTarget: 10,
      usesDeviceTimeZoneFallback: false,
    );
    LessonStartRequest? launch;
    final router = _router(onLesson: (request) => launch = request);

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard,
        unreadNotifications: 0,
        lessonOverview: overview,
        mission: mission,
      ),
    );
    await tester.pumpAndSettle();
    await _expandDailyTask(tester);
    expect(find.text('Chơi lại'), findsWidgets);
    final dailyTaskAction = find.byKey(const Key('home-daily-task-action'));
    await tester.ensureVisible(dailyTaskAction);
    await tester.tap(dailyTaskAction);
    await tester.pumpAndSettle();

    expect(launch, isA<RewardedReplayLessonStartRequest>());
    final replay = launch! as RewardedReplayLessonStartRequest;
    expect(replay.missionDate, day);
    expect(replay.targetWords, 10);
    router.dispose();
  });

  testWidgets('H4 keeps pending coins separate and exposes sync failure', (
    tester,
  ) async {
    final day = DateTime.utc(2026, 9, 27);
    final node = DailyLessonNode(
      day: day,
      startsAt: day,
      endsAt: day.add(const Duration(days: 1)),
      status: DailyLessonStatus.syncFailed,
      targetWords: 10,
      validWords: 10,
      correctWords: 10,
      photoCount: 1,
      projectedYuzu: 100,
      exclusionReasons: const {},
      photoNoteIds: const ['photo-note-1'],
      hasSystemPending: false,
      completionResultId: 'session-1:completion',
      lastSyncErrorCode: 'temporary_network',
    );
    final overview = DailyLessonOverview(
      today: day,
      selection: HomeLessonMapSelection(
        period: LessonMapPeriod.week,
        anchorDay: day,
      ),
      nodes: [node],
      todayNode: node,
      dailyTarget: 10,
      usesDeviceTimeZoneFallback: false,
    );
    final router = _router();

    await tester.pumpWidget(
      _TestApp(
        router: router,
        dashboard: dashboard.copyWith(pendingYuzu: 0),
        unreadNotifications: 0,
        lessonOverview: overview,
        localPendingYuzu: 100,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('420 xu vàng'), findsOneWidget);
    expect(find.text('100 xu vàng đang chờ đồng bộ'), findsOneWidget);
    expect(find.text('Đồng bộ lỗi'), findsWidgets);
    await _expandDailyTask(tester);
    expect(find.text('Thử đồng bộ lại'), findsOneWidget);
    router.dispose();
  });

  testWidgets('mini leaderboard sorts and limits entries to the top three', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MiniLeaderboardPodium(
            entries: [
              MiniLeaderboardEntry(
                userId: 'a',
                displayName: 'An',
                weeklyYuzu: 10,
                rankPosition: 3,
              ),
              MiniLeaderboardEntry(
                userId: 'b',
                displayName: 'Bình',
                weeklyYuzu: 30,
                rankPosition: 1,
              ),
              MiniLeaderboardEntry(
                userId: 'c',
                displayName: 'Chi',
                weeklyYuzu: 20,
                rankPosition: 2,
              ),
              MiniLeaderboardEntry(
                userId: 'd',
                displayName: 'Dũng',
                weeklyYuzu: 5,
                rankPosition: 4,
              ),
            ],
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('home-podium-rank-1')), findsOneWidget);
    expect(find.text('Bình'), findsOneWidget);
    expect(find.byKey(const Key('home-podium-rank-2')), findsOneWidget);
    expect(find.text('Chi'), findsOneWidget);
    expect(find.byKey(const Key('home-podium-rank-3')), findsOneWidget);
    expect(find.text('An'), findsOneWidget);
    expect(find.text('Dũng'), findsNothing);
  });

  testWidgets('podium fireworks keep moving, or stand still on request',
      (tester) async {
    Future<void> pump({required bool still}) => tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: still),
              child: Scaffold(
                body: MiniLeaderboardPodium(entries: [
                  MiniLeaderboardEntry(
                      userId: 'a',
                      displayName: 'An',
                      weeklyYuzu: 1,
                      rankPosition: 1),
                ]),
              ),
            ),
          ),
        );
    double loop() => (tester
            .widget<CustomPaint>(find.byKey(const Key('podium-fireworks')))
            .painter as dynamic)
        .loop
        .value as double;

    await pump(still: false);
    final seen = <double>{};
    for (var second = 0; second < 26; second++) {
      await tester.pump(const Duration(seconds: 1));
      seen.add(loop());
    }
    expect(seen.length, greaterThan(10));

    await pump(still: true);
    await tester.pumpAndSettle();
    expect(loop(), 0);
  });

  for (final higherScore in [0, 10]) {
    testWidgets('owner wins ties without overtaking score $higherScore',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MiniLeaderboardPodium(
              ownerId: 'z-owner',
              entries: [
                MiniLeaderboardEntry(
                  userId: 'a-friend',
                  displayName: 'Bạn bè',
                  weeklyYuzu: 0,
                  rankPosition: 1,
                ),
                MiniLeaderboardEntry(
                  userId: 'z-owner',
                  displayName: 'Demo 1',
                  weeklyYuzu: 0,
                  rankPosition: 1,
                ),
                if (higherScore > 0)
                  MiniLeaderboardEntry(
                    userId: 'b-leader',
                    displayName: 'Nhiều xu hơn',
                    weeklyYuzu: higherScore,
                    rankPosition: 1,
                  ),
              ],
              onTap: () {},
            ),
          ),
        ),
      );
      final ownerRank = higherScore > 0 ? 2 : 1;
      final friendRank = ownerRank + 1;
      expect(
        tester.getCenter(find.text('Bạn (Demo 1)')).dx,
        closeTo(
          tester.getCenter(find.byKey(Key('home-podium-rank-$ownerRank'))).dx,
          1,
        ),
      );
      expect(
        tester.getCenter(find.text('Bạn bè')).dx,
        closeTo(
          tester.getCenter(find.byKey(Key('home-podium-rank-$friendRank'))).dx,
          1,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('owner below the podium sees their place and what is missing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> pump({required bool everyone}) => tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                  textScaler: TextScaler.linear(2), disableAnimations: true),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: MiniLeaderboardPodium(
                    ownerId: 'e',
                    showEveryone: everyone,
                    entries: [
                      for (final (id, coins) in [
                        ('a', 900),
                        ('b', 700),
                        ('c', 500),
                        ('d', 300),
                        ('e', 120),
                      ])
                        MiniLeaderboardEntry(
                          userId: id,
                          displayName: 'Người bạn tên dài $id',
                          weeklyYuzu: coins,
                          rankPosition: 1,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    await pump(everyone: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-leaderboard-row-5')), findsOneWidget);
    expect(find.byKey(const Key('home-leaderboard-row-4')), findsNothing);
    expect(find.text('Thêm 380 xu để vào top 3'), findsOneWidget);
    await pump(everyone: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-leaderboard-row-4')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the learning map shows the equipped theme and links to the shop',
      (tester) async {
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_TestApp(
      router: router,
      dashboard: dashboard,
      unreadNotifications: 0,
      lessonOverview: lessonOverview,
      petLoadout: {...defaultLoadout, 'map': 'map_ocean'},
    ));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LearningMapArt>(find.byKey(const Key('home-map-background')))
          .mapId,
      'map_ocean',
    );
    expect(find.byKey(const Key('home-map-pet')), findsOneWidget);
    final change = find.byKey(const Key('home-map-change-theme'));
    expect(change, findsNothing);

    // Short at first: the last three days. The choice is remembered.
    final map = find.byKey(const Key('home-lesson-map-grid'));
    final short = tester.getSize(map).height;
    expect(find.text('Xem cả bản đồ'), findsOneWidget);
    await _toggleMap(tester);
    expect(tester.getSize(map).height, greaterThan(short));
    final saved = await SharedPreferences.getInstance();
    expect(saved.getBool('home_map_open_v1'), isTrue);
    expect(find.text('Thu gọn bản đồ'), findsOneWidget);
    await _toggleMap(tester);
    expect(tester.getSize(map).height, short);
    expect(saved.getBool('home_map_open_v1'), isFalse);
    await _toggleMap(tester);
    await tester.ensureVisible(change);
    await tester.tap(change);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.toString(),
        '/pet-shop?tab=map');
  });

  for (final (width, textScale, open) in [
    for (final width in [320.0, 1200.0])
      for (final textScale in [1.0, 2.0])
        for (final open in [true, false]) (width, textScale, open),
  ]) {
    testWidgets(
        'the sound buttons cover nothing at ${width.toInt()}px, '
        'text $textScale, ${open ? 'whole' : 'short'} map', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      SharedPreferences.setMockInitialValues({'home_map_open_v1': open});
      for (final period in [LessonMapPeriod.week, LessonMapPeriod.month]) {
        // The last days of a week and of a month's page stand at other
        // stops, with the pet beside them.
        for (final day in [21, 23, 26, 27]) {
          final now = DateTime.utc(2026, 9, day, 8);
          final router = _router();
          await tester.pumpWidget(_TestApp(
            key: UniqueKey(),
            router: router,
            dashboard: dashboard,
            unreadNotifications: 0,
            lessonOverview: buildDailyLessonOverview(
              snapshots: const [],
              selection: HomeLessonMapSelection(period: period, anchorDay: now),
              boundary: const AccountDayBoundary(Duration.zero),
              now: now,
              dailyTarget: 10,
            ),
          ));
          await tester.pumpAndSettle();
          Rect rect(Finder finder) => tester.getRect(finder);
          final reason = '$period $day';

          final sound = rect(find.byKey(const Key('home-map-sound')));
          final map = find.byKey(const Key('home-lesson-map-grid'));
          expect(rect(map).contains(sound.topLeft), isTrue, reason: reason);
          expect(rect(map).contains(sound.bottomRight), isTrue, reason: reason);
          final others = [
            find.descendant(of: map, matching: find.byType(StickerButton)),
            find.descendant(of: map, matching: find.byType(Text)),
            find.byKey(const Key('home-map-pet')),
            find.byIcon(Icons.location_on_rounded),
          ].expand((finder) => finder.evaluate()).where((element) =>
              element.findAncestorWidgetOfExactType<SceneSoundButton>() ==
              null);
          expect(others.length, greaterThan(3), reason: reason);
          for (final element in others) {
            expect(
                rect(find.byElementPredicate((it) => it == element))
                    .overlaps(sound),
                isFalse,
                reason: '$reason: ${element.widget}');
          }

          final petSound = rect(find.byKey(const Key('home-pet-sound')));
          final scene = rect(find.byKey(const Key('home-pet')));
          expect(scene.contains(petSound.topLeft), isTrue, reason: reason);
          expect(scene.contains(petSound.bottomRight), isTrue, reason: reason);
          for (final key in ['home-pet-arena', 'home-pet-wardrobe']) {
            expect(rect(find.byKey(Key(key))).overlaps(petSound), isFalse,
                reason: '$reason: $key');
          }

          final guide = rect(find.byKey(const Key('open-guide')));
          expect(guide.bottom, lessThan(scene.top));
          expect(rect(find.text('Trang chủ').first).overlaps(guide), isFalse);
          expect(tester.takeException(), isNull);
          router.dispose();
        }
      }
    });
  }

  testWidgets('a balance changed on another device reloads the pet and map',
      (tester) async {
    final router = _router();
    final wallet = StreamController<HomeState>();
    final shop = _TestShop(balance: 420);
    addTearDown(router.dispose);
    addTearDown(wallet.close);
    HomeState withBalance(int balance) => HomeState(
          userId: 'owner-1',
          displayName: 'Demo 1',
          yuzuBalance: balance,
          pendingYuzu: 0,
          streakDays: 7,
          updatedAt: updatedAt,
        );
    await tester.pumpWidget(_TestApp(
      router: router,
      dashboard: dashboard,
      dashboards: wallet.stream,
      shop: shop,
      unreadNotifications: 0,
      lessonOverview: lessonOverview,
    ));
    String map() => tester
        .widget<LearningMapArt>(find.byKey(const Key('home-map-background')))
        .mapId;

    wallet.add(withBalance(420));
    await tester.pumpAndSettle();
    expect((shop.loads, map()), (1, 'map_forest'));

    shop
      ..balance = 70
      ..map = 'map_dino';
    wallet.add(withBalance(70));
    await tester.pumpAndSettle();
    expect((shop.loads, map()), (2, 'map_dino'));
  });

  testWidgets('populated podium fits 320px with 200% text', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: MiniLeaderboardPodium(
                  ownerId: 'a',
                  entries: [
                    MiniLeaderboardEntry(
                      userId: 'a',
                      displayName: 'Demo 1',
                      weeklyYuzu: 100,
                      rankPosition: 1,
                    ),
                    MiniLeaderboardEntry(
                      userId: 'b',
                      displayName: 'Người bạn tên dài',
                      weeklyYuzu: 50,
                      rankPosition: 2,
                    ),
                  ],
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Bạn (Demo 1)'), findsOneWidget);
    expect(find.text('Chờ bạn'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _toggleMap(WidgetTester tester) async {
  final toggle = find.byKey(const Key('home-map-toggle'));
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

Future<void> _expandDailyTask(WidgetTester tester) async {
  if (find.byKey(const Key('home-daily-task-action')).evaluate().isNotEmpty) {
    return;
  }
  final toggle = find.byKey(const Key('home-daily-task-toggle'));
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

class _TestApp extends StatelessWidget {
  const _TestApp({
    super.key,
    required this.router,
    required this.dashboard,
    required this.unreadNotifications,
    required this.lessonOverview,
    this.mission,
    this.localPendingYuzu = 0,
    this.flameGateway,
    this.clock,
    this.petLoadout = defaultLoadout,
    this.dashboards,
    this.shop,
    this.wordsByNeed,
  });

  final GoRouter router;
  final HomeState dashboard;
  final int unreadNotifications;
  final DailyLessonOverview lessonOverview;
  final DailyMission? mission;
  final int localPendingYuzu;
  final StreakFlameGateway? flameGateway;
  final DateTime Function()? clock;
  final Map<String, String> petLoadout;
  final Stream<HomeState>? dashboards;
  final ({
    List<MyWord> today,
    List<MyWord> due,
    List<MyWord> fresh,
    List<MyWord> resting,
  })? wordsByNeed;

  /// Replaces [petLoadout] with the real shop controller.
  final ShopGateway? shop;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        streakFlameGatewayProvider
            .overrideWithValue(flameGateway ?? _TestFlameGateway()),
        if (clock != null) flameClockProvider.overrideWithValue(clock!),
        if (wordsByNeed case final words?)
          wordsByNeedProvider.overrideWith((ref) async => words),
        homeProvider
            .overrideWith((ref) => dashboards ?? Stream.value(dashboard)),
        if (shop case final shop?) ...[
          shopOwnerProvider.overrideWithValue(dashboard.userId),
          shopGatewayProvider.overrideWithValue(shop),
        ] else
          petLoadoutProvider.overrideWithValue(petLoadout),
        homeUnreadNotificationsProvider.overrideWith(
          (ref) => Stream.value(unreadNotifications),
        ),
        homeDailyLessonProvider.overrideWith(
          (ref) => Stream.value(lessonOverview),
        ),
        currentDailyMissionProvider.overrideWith((ref) => mission),
        dailyLessonSessionProvider.overrideWith((ref, key) async => null),
        lessonPendingYuzuProvider.overrideWith(
          (ref, userId) => Stream.value(localPendingYuzu),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    );
  }
}

class _TestShop extends Fake implements ShopGateway {
  _TestShop({required this.balance});

  int balance;
  String map = 'map_forest';
  int loads = 0;

  @override
  Future<ShopState> load(String ownerId) async {
    loads++;
    return ShopState.fromJson({
      'user_id': ownerId,
      'balance': balance,
      'loadout': {'map': map},
      'items': <Object>[],
    }, ownerId: ownerId);
  }
}

class _TestFlameGateway implements StreakFlameGateway {
  bool fail = false;
  Object? error;
  int calls = 0;
  bool _lit = false;

  /// What the server has, for example from a lesson or another device.
  Set<String> days = {};
  int loads = 0;

  @override
  Future<Set<String>> recentDays({required String ownerId}) async {
    loads++;
    if (fail) throw StateError('offline');
    return days;
  }

  @override
  Future<StreakFlameResult> light({required String ownerId}) async {
    calls++;
    if (error != null) throw error!;
    if (fail) throw StateError('offline');
    final incremented = !_lit;
    _lit = true;
    return StreakFlameResult(
        ownerId: ownerId,
        streakDays: 8,
        incremented: incremented,
        updatedAt: DateTime.utc(2026, 10, 8));
  }
}

GoRouter _router({
  VoidCallback? onSettings,
  VoidCallback? onScan,
  ValueChanged<Uri>? onStorage,
  ValueChanged<LessonStartRequest>? onLesson,
}) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) {
          onSettings?.call();
          return const Scaffold(body: Text('SettingsScreen'));
        },
      ),
      GoRoute(
        path: '/groups',
        builder: (context, state) => const Scaffold(body: Text('GroupsScreen')),
      ),
      GoRoute(
        path: '/storage',
        builder: (context, state) {
          onStorage?.call(state.uri);
          return const Scaffold(body: Text('Storage'));
        },
      ),
      GoRoute(
        path: '/lesson',
        builder: (context, state) {
          onLesson?.call(state.extra! as LessonStartRequest);
          return const Scaffold(body: Text('Lesson'));
        },
      ),
      GoRoute(
        path: '/pet-shop',
        builder: (context, state) => const Scaffold(body: Text('Shop')),
      ),
      GoRoute(
        path: '/solo-arena',
        builder: (context, state) => const Scaffold(body: Text('Arena')),
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) {
          onScan?.call();
          return const Scaffold(body: Text('Scan'));
        },
      ),
    ],
  );
}

DailyLessonOverview _overviewWithBlurryPhoto() {
  final day = DateTime.utc(2026, 9, 27);
  final node = DailyLessonNode(
    day: day,
    startsAt: day,
    endsAt: day.add(const Duration(days: 1)),
    status: DailyLessonStatus.noData,
    targetWords: 10,
    validWords: 2,
    correctWords: 0,
    photoCount: 1,
    projectedYuzu: 0,
    exclusionReasons: const {
      DailyLessonExclusionReason.blurryImage: 1,
    },
    photoNoteIds: const ['note-1'],
    hasSystemPending: false,
  );
  return DailyLessonOverview(
    today: day,
    selection: HomeLessonMapSelection(
      period: LessonMapPeriod.week,
      anchorDay: day,
    ),
    nodes: [node],
    todayNode: node,
    dailyTarget: 10,
    usesDeviceTimeZoneFallback: false,
  );
}
