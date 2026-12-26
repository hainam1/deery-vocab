import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../notifications/presentation/providers/device_notification_provider.dart';
import '../../data/remote/streak_flame_gateway.dart';
import '../../domain/daily_mission.dart';
import 'daily_mission_provider.dart';
import 'home_provider.dart';

final streakFlameGatewayProvider = Provider<StreakFlameGateway>(
  (_) => SupabaseStreakFlameGateway(),
);

final streakFlameProvider = AsyncNotifierProvider.autoDispose<
    StreakFlameController, StreakFlameResult?>(StreakFlameController.new);

class StreakFlameController
    extends AutoDisposeAsyncNotifier<StreakFlameResult?> {
  @override
  StreakFlameResult? build() => null;

  Future<StreakFlameResult?> light() async {
    if (state.isLoading) return null;
    final home = ref.read(homeProvider).asData?.value;
    if (home == null) throw StateError('Home profile is unavailable');
    final lease = ref.keepAlive();
    final previous = state;
    state = const AsyncLoading<StreakFlameResult?>().copyWithPrevious(previous);
    try {
      final result = await ref
          .read(streakFlameGatewayProvider)
          .light(ownerId: home.userId);
      final latest = ref.read(homeProvider).asData?.value;
      if (latest?.userId != home.userId) {
        state = const AsyncData(null);
        return null;
      }
      state = AsyncData(result);
      try {
        if (!result.updatedAt.isBefore(latest!.updatedAt)) {
          await ref.read(homeSummaryCacheProvider).write(latest.copyWith(
                streakDays: result.streakDays,
                updatedAt: result.updatedAt,
              ));
        }
      } catch (_) {
        // The confirmed server count remains valid if caching is unavailable.
      }
      unawaited(
        ref
            .read(deviceNotificationSettingsProvider.notifier)
            .markStudiedToday()
            .catchError((Object error) =>
                debugPrint('Reminder update failed (${error.runtimeType}).')),
      );
      return result;
    } catch (error, stackTrace) {
      if (ref.read(homeProvider).asData?.value.userId != home.userId) {
        state = const AsyncData(null);
        return null;
      }
      state = AsyncError<StreakFlameResult?>(error, stackTrace)
          .copyWithPrevious(previous);
      rethrow;
    } finally {
      lease.close();
    }
  }
}

final flameClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Whether today already counts for the streak: a flame or an on-time lesson,
/// on any device. False while that is unknown, so the button stays usable.
final flameLitTodayProvider =
    NotifierProvider.autoDispose<FlameLitTodayController, bool>(
        FlameLitTodayController.new);

class FlameLitTodayController extends AutoDisposeNotifier<bool> {
  static const _cachePrefix = 'streak_days_v1_';

  /// A timer can stand still while the computer sleeps, so never wait long.
  static const _longestWait = Duration(minutes: 10);

  String? _owner;
  Set<String> _days = const {};
  Timer? _timer;

  @override
  bool build() {
    final owner =
        ref.watch(homeProvider.select((home) => home.asData?.value.userId));
    _owner = owner;
    _days = const {};
    ref.onDispose(() {
      _owner = null;
      _timer?.cancel();
    });
    if (owner == null) return false;

    // The profile row changes with every streak day, also from a lesson or
    // from another device.
    ref.listen(
      homeProvider.select((home) {
        final value = home.asData?.value;
        return (value?.updatedAt, value?.isOffline);
      }),
      (_, __) => unawaited(refresh()),
    );
    ref.listen(currentDailyMissionProvider, (_, __) => _show());
    ref.listen(streakFlameProvider, (_, next) {
      final result = next.valueOrNull;
      if (result != null && result.ownerId == _owner) {
        _add({accountToday(_mission, result.updatedAt).day});
      }
    });
    final lifecycle = AppLifecycleListener(onResume: () {
      _show();
      unawaited(refresh());
    });
    ref.onDispose(lifecycle.dispose);
    unawaited(_loadSaved(owner));
    unawaited(refresh());
    return false;
  }

  Future<void> _loadSaved(String owner) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getStringList('$_cachePrefix$owner');
      if (_owner == owner && saved != null) _add(saved.toSet());
    } catch (_) {
      // Only saves the wait for the server.
    }
  }

  Future<void> refresh() async {
    final owner = _owner;
    if (owner == null) return;
    try {
      final days =
          await ref.read(streakFlameGatewayProvider).recentDays(ownerId: owner);
      if (_owner == owner) _add(days);
    } catch (error) {
      // What is already known stays true: a day never leaves the streak.
      debugPrint('Streak days not loaded (${error.runtimeType}).');
    }
  }

  void _add(Set<String> days) {
    final owner = _owner;
    if (days.difference(_days).isNotEmpty) {
      final sorted = {..._days, ...days}.toList()..sort();
      final latest = sorted.reversed.take(3).toList();
      _days = latest.toSet();
      unawaited(SharedPreferences.getInstance()
          .then((it) => it.setStringList('$_cachePrefix$owner', latest))
          .catchError((Object _) => false));
    }
    _show();
  }

  DailyMission? get _mission {
    final mission = ref.read(currentDailyMissionProvider);
    return mission?.userId == _owner ? mission : null;
  }

  void _show() {
    if (_owner == null) return;
    final now = ref.read(flameClockProvider)();
    final today = accountToday(_mission, now);
    state = _days.contains(today.day);
    _timer?.cancel();
    final wait = today.endsAt.difference(now);
    _timer = Timer(wait < _longestWait ? wait : _longestWait, _show);
  }
}

/// The date at [instant] in the account's time zone, and when it ends.
///
/// The server puts both in the daily mission, which DailyMissionRuntime keeps
/// current. Without one the account counts in `Asia/Ho_Chi_Minh`, as in
/// `light_streak_flame()`; that zone has no summer time.
@visibleForTesting
({String day, DateTime endsAt}) accountToday(
  DailyMission? mission,
  DateTime instant,
) {
  final now = instant.toUtc();
  String iso(DateTime day) => day.toIso8601String().substring(0, 10);
  if (mission != null) {
    if (mission.contains(now)) {
      return (day: iso(mission.day), endsAt: mission.endsAt);
    }
    if (!now.isBefore(mission.endsAt) && now.isBefore(mission.nextDayEndsAt)) {
      return (
        day: iso(mission.day.add(const Duration(days: 1))),
        endsAt: mission.nextDayEndsAt,
      );
    }
  }
  const vietnam = Duration(hours: 7);
  final local = now.add(vietnam);
  final midnight = DateTime.utc(local.year, local.month, local.day + 1);
  return (day: iso(local), endsAt: midnight.subtract(vietnam));
}
