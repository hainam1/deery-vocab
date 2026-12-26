import 'dart:async';

import 'package:capy_vocab/features/notifications/application/device_notifications.dart';
import 'package:capy_vocab/features/notifications/application/study_reminder_plan.dart';
import 'package:capy_vocab/features/notifications/presentation/providers/device_notification_provider.dart';
import 'package:capy_vocab/features/notifications/presentation/widgets/device_notification_runtime.dart';
import 'package:capy_vocab/features/settings/presentation/widgets/device_notification_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _Phone phone;
  late _TimeStore times;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phone = _Phone();
    times = _TimeStore('07:15');
  });

  List<Override> overrides() => [
        deviceNotificationUserIdProvider.overrideWithValue('user-1'),
        deviceNotificationsProvider.overrideWithValue(phone),
        reminderTimeStoreProvider.overrideWithValue(times),
      ];

  ProviderContainer container() {
    final result = ProviderContainer(overrides: overrides());
    addTearDown(result.dispose);
    return result;
  }

  group('reminder plan', () {
    final now = DateTime(2026, 12, 30, 19);

    test('covers two weeks at the chosen time, across the new year', () {
      final plan =
          planStudyReminders(now: now, time: '20:30', studiedToday: false);
      expect(plan, hasLength(14));
      expect(plan.first, DateTime(2026, 12, 30, 20, 30));
      expect(plan.last, DateTime(2027, 1, 12, 20, 30));
    });

    test('skips today when the time has passed or the flame is lit', () {
      final tomorrow = DateTime(2026, 12, 31);
      for (final (time, studied) in [('18:00', false), ('20:30', true)]) {
        final plan =
            planStudyReminders(now: now, time: time, studiedToday: studied);
        expect(plan, hasLength(13));
        expect(plan.first.day, tomorrow.day);
      }
    });
  });

  test('turning on asks the phone and uses the study time from setup',
      () async {
    final scope = container();
    final before = await scope.read(deviceNotificationSettingsProvider.future);
    expect(before!.enabled, isNull);
    expect(phone.reminders, isEmpty);

    final controller = scope.read(deviceNotificationSettingsProvider.notifier);
    expect(await controller.setEnabled(true), isTrue);
    expect(phone.reminders, isNotEmpty);
    expect(
        phone.reminders.every((at) => at.hour == 7 && at.minute == 15), isTrue);

    await controller.setReminderTime('21:00');
    expect(times.value, '21:00');
    expect(phone.reminders.every((at) => at.hour == 21), isTrue);

    await controller.setRemindersEnabled(false);
    expect(phone.reminders, isEmpty);
  });

  test('a refusal, now or later in the phone settings, turns it off', () async {
    phone.allowed = false;
    final scope = container();
    final controller = scope.read(deviceNotificationSettingsProvider.notifier);
    expect(await controller.setEnabled(true), isFalse);

    phone.allowed = true;
    expect(await controller.setEnabled(true), isTrue);
    phone.allowed = false;
    await controller.refresh();
    expect(phone.reminders, isEmpty);

    phone.allowed = true;
    await controller.refresh();
    expect(phone.reminders, isNotEmpty, reason: 'the choice itself is kept');
  });

  test('lighting the flame removes the reminder of that day', () async {
    times.value = '23:59';
    final scope = container();
    final controller = scope.read(deviceNotificationSettingsProvider.notifier);
    await controller.setEnabled(true);
    await controller.markStudiedToday();
    expect(phone.reminders, hasLength(13));
  });

  testWidgets('asks once at Home and opens the page of a tapped reminder',
      (tester) async {
    final router = GoRouter(initialLocation: '/auth', routes: [
      for (final path in ['/auth', '/home', '/friends'])
        GoRoute(path: path, builder: (_, __) => Text(path)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: MaterialApp.router(
        routerConfig: router,
        builder: (_, child) =>
            DeviceNotificationRuntime(router: router, child: child!),
      ),
    ));
    await tester.pumpAndSettle();
    expect(phone.requests, 0, reason: 'not during sign-in');

    router.go('/home');
    await tester.pumpAndSettle();
    router.go('/friends');
    await tester.pumpAndSettle();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(phone.requests, 1);

    phone.opened.add('/friends');
    await tester.pumpAndSettle();
    expect(find.text('/friends'), findsOneWidget);
  });

  testWidgets('settings rows follow the phone and explain a refusal',
      (tester) async {
    phone.allowed = false;
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: MaterialApp(
        home: Scaffold(
          body: DeviceNotificationTiles(
            iconBadge: ({required icon, required color}) => Icon(icon),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study-reminder-tile')), findsNothing);

    await tester.tap(find.byKey(const Key('device-notifications-switch')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
        find.textContaining('Điện thoại đang chặn thông báo'), findsOneWidget);

    phone.allowed = true;
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('device-notifications-switch')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Lúc 07:15. Chạm để đổi giờ'), findsOneWidget);
  });

  testWidgets('offers on-time reminders only while the phone may be late',
      (tester) async {
    phone.onTime = false;
    final scope = container();
    await scope
        .read(deviceNotificationSettingsProvider.notifier)
        .setEnabled(true);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        home: DeviceNotificationTiles(
          iconBadge: ({required icon, required color}) => Icon(icon),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('reminder-on-time-tile')));
    await tester.pumpAndSettle();
    await scope.read(deviceNotificationSettingsProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminder-on-time-tile')), findsNothing);
  });

  testWidgets('a browser shows no phone settings', (tester) async {
    phone.isSupported = false;
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: MaterialApp(
        home: DeviceNotificationTiles(
          iconBadge: ({required icon, required color}) => Icon(icon),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  });
}

final class _TimeStore implements ReminderTimeStore {
  _TimeStore(this.value);
  String value;

  @override
  Future<String?> read(String userId) async => value;

  @override
  Future<void> write(String userId, String time) async => value = time;
}

final class _Phone implements DeviceNotifications {
  @override
  bool isSupported = true;
  bool allowed = true;
  bool onTime = true;
  int requests = 0;
  List<DateTime> reminders = [];
  final StreamController<String> opened = StreamController();

  @override
  Stream<String> get openedRoutes => opened.stream;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return allowed;
  }

  @override
  Future<bool> canRemindOnTime() async => onTime;

  @override
  Future<void> requestRemindOnTime() async => onTime = true;

  @override
  Future<void> scheduleStudyReminders(
    List<({DateTime at, String title, String body})> reminders,
  ) async =>
      this.reminders = [for (final reminder in reminders) reminder.at];

  @override
  Future<void> cancelAll() async => reminders = [];
}
