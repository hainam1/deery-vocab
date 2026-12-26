import 'dart:async';

import 'package:capy_vocab/features/home/data/remote/streak_flame_gateway.dart';
import 'package:capy_vocab/features/home/domain/daily_mission.dart';
import 'package:capy_vocab/features/home/presentation/providers/home_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/streak_flame_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

HomeState _home(String id) => HomeState(
    userId: id,
    displayName: id,
    yuzuBalance: 100,
    pendingYuzu: 0,
    streakDays: 7,
    updatedAt: DateTime.utc(2026, 10, 8, 7));

class _DeferredGateway implements StreakFlameGateway {
  final result = Completer<StreakFlameResult>();
  int calls = 0;
  @override
  Future<StreakFlameResult> light({required String ownerId}) {
    calls++;
    return result.future;
  }

  Set<String>? days;
  @override
  Future<Set<String>> recentDays({required String ownerId}) async =>
      ownerId == 'owner' && days != null ? days! : throw StateError('offline');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('blocks in-flight duplicates and persists the confirmed count',
      () async {
    final gateway = _DeferredGateway();
    final cache = SharedPreferencesHomeSummaryCache();
    final container = ProviderContainer(overrides: [
      homeProvider.overrideWith((ref) => Stream.value(_home('owner'))),
      streakFlameGatewayProvider.overrideWithValue(gateway),
      homeSummaryCacheProvider.overrideWithValue(cache),
    ]);
    addTearDown(container.dispose);
    final subscription = container.listen(streakFlameProvider, (_, __) {});
    addTearDown(subscription.close);
    await container.read(homeProvider.future);
    await container.read(streakFlameProvider.future);
    final controller = container.read(streakFlameProvider.notifier);
    final first = controller.light();
    expect(await controller.light(), isNull);
    expect(gateway.calls, 1);
    gateway.result.complete(StreakFlameResult(
        ownerId: 'owner',
        streakDays: 8,
        incremented: true,
        updatedAt: DateTime.utc(2026, 10, 8, 8)));
    expect((await first)?.streakDays, 8);
    expect((await cache.read('owner'))?.streakDays, 8);
    expect(await cache.read('other'), isNull);
  });

  test('discards a response after switching accounts', () async {
    final homes = StreamController<HomeState>.broadcast();
    final gateway = _DeferredGateway();
    final container = ProviderContainer(overrides: [
      homeProvider.overrideWith((ref) => homes.stream),
      streakFlameGatewayProvider.overrideWithValue(gateway),
    ]);
    addTearDown(() async {
      container.dispose();
      await homes.close();
    });
    final subscription = container.listen(streakFlameProvider, (_, __) {});
    addTearDown(subscription.close);
    final initialHome = container.read(homeProvider.future);
    homes.add(_home('owner'));
    await initialHome;
    await container.read(streakFlameProvider.future);
    final first = container.read(streakFlameProvider.notifier).light();
    final changed = Completer<void>();
    final homeSubscription = container.listen(homeProvider, (_, next) {
      if (next.asData?.value.userId == 'other' && !changed.isCompleted) {
        changed.complete();
      }
    });
    addTearDown(homeSubscription.close);
    homes.add(_home('other'));
    await changed.future;
    gateway.result.complete(StreakFlameResult(
        ownerId: 'owner',
        streakDays: 8,
        incremented: true,
        updatedAt: DateTime.utc(2026, 10, 8, 8)));
    expect(await first, isNull);
    expect(container.read(streakFlameProvider).valueOrNull, isNull);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  ProviderContainer litContainer(
    StreakFlameGateway gateway, {
    Stream<HomeState>? homes,
    DateTime? now,
  }) {
    final container = ProviderContainer(overrides: [
      homeProvider.overrideWith((ref) => homes ?? Stream.value(_home('owner'))),
      streakFlameGatewayProvider.overrideWithValue(gateway),
      flameClockProvider
          .overrideWithValue(() => now ?? DateTime.utc(2026, 10, 8, 8)),
    ]);
    addTearDown(container.dispose);
    container.listen(flameLitTodayProvider, (_, __) {});
    return container;
  }

  testWidgets('a day on the server lights it, also offline after a restart',
      (tester) async {
    final online = litContainer(_DeferredGateway()..days = {'2026-10-08'});
    expect(online.read(flameLitTodayProvider), isFalse);
    await settle(tester);
    expect(online.read(flameLitTodayProvider), isTrue);

    final offline = litContainer(_DeferredGateway());
    await settle(tester);
    expect(offline.read(flameLitTodayProvider), isTrue);
    online.dispose();
    offline.dispose();
    await settle(tester);
  });

  testWidgets('unknown or an older day keeps the button usable',
      (tester) async {
    for (final days in [
      null,
      <String>{},
      {'2026-10-07'}
    ]) {
      SharedPreferences.setMockInitialValues({});
      final container = litContainer(_DeferredGateway()..days = days);
      await settle(tester);
      expect(container.read(flameLitTodayProvider), isFalse, reason: '$days');
      container.dispose();
      await settle(tester);
    }
  });

  testWidgets('another account does not take over the lit flame',
      (tester) async {
    final homes = StreamController<HomeState>();
    addTearDown(homes.close);
    final container = litContainer(_DeferredGateway()..days = {'2026-10-08'},
        homes: homes.stream);
    homes.add(_home('owner'));
    await settle(tester);
    expect(container.read(flameLitTodayProvider), isTrue);
    homes.add(_home('other'));
    await settle(tester);
    expect(container.read(flameLitTodayProvider), isFalse);
    container.dispose();
    await settle(tester);
  });

  test('the day follows the account, not the device', () {
    // 17:00 UTC is midnight in Vietnam.
    expect(accountToday(null, DateTime.utc(2026, 12, 24, 16, 59)), (
      day: '2026-12-24',
      endsAt: DateTime.utc(2026, 12, 24, 17),
    ));
    expect(
        accountToday(null, DateTime.utc(2026, 12, 24, 17)).day, '2026-12-25');
    final mission = DailyMission(
      userId: '00000000-0000-4000-8000-000000000001',
      day: DateTime.utc(2026, 12, 24),
      timeZone: 'America/New_York',
      targetWords: 10,
      createdAt: DateTime.utc(2026, 12, 24, 6),
      startsAt: DateTime.utc(2026, 12, 24, 5),
      endsAt: DateTime.utc(2026, 12, 25, 5),
      nextDayEndsAt: DateTime.utc(2026, 12, 26, 5),
    );
    expect(accountToday(mission, DateTime.utc(2026, 12, 25, 4, 59)).day,
        '2026-12-24');
    // The mission of the new day may still be on its way.
    expect(accountToday(mission, DateTime.utc(2026, 12, 25, 5)),
        (day: '2026-12-25', endsAt: DateTime.utc(2026, 12, 26, 5)));
  });
}
