import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/i18n/tr.dart';
import '../application/device_notifications.dart';
import '../application/study_reminder_plan.dart';

final class LocalDeviceNotifications implements DeviceNotifications {
  LocalDeviceNotifications([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _firstReminderId = 1;

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String> _opened = StreamController<String>();
  Future<void>? _ready;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Stream<String> get openedRoutes {
    // Reminders are an extra: a phone that cannot start them still opens the app.
    unawaited(_initialize().catchError((Object error) =>
        debugPrint('Phone notifications failed (${error.runtimeType}).')));
    return _opened.stream;
  }

  Future<void> _initialize() => _ready ??= () async {
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_stat_deery'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
            ),
          ),
          onDidReceiveNotificationResponse: (response) =>
              _open(response.payload),
        );
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          _open(launch!.notificationResponse?.payload);
        }
      }();

  void _open(String? route) {
    if (route != null && route.isNotEmpty) _opened.add(route);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> isAllowed() async {
    await _initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.areNotificationsEnabled() ?? false;
    }
    return (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  @override
  Future<bool> canRemindOnTime() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    await _initialize();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<void> requestRemindOnTime() async {
    await _initialize();
    await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<void> scheduleStudyReminders(
    List<({DateTime at, String title, String body})> reminders,
  ) async {
    await _initialize();
    for (var index = 0; index < studyReminderDays; index++) {
      await _plugin.cancel(id: _firstReminderId + index);
    }
    final mode = await canRemindOnTime()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    for (final (index, reminder) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: _firstReminderId + index,
        // One fixed moment each, so the device time zone table is not needed.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        androidScheduleMode: mode,
        title: reminder.title,
        body: reminder.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'study_reminder',
            tr('Nhắc học mỗi ngày'),
            styleInformation: BigTextStyleInformation(reminder.body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: '/home',
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _initialize();
    await _plugin.cancelAll();
  }
}
