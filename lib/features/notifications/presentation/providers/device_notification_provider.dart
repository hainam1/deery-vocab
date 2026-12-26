import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../application/device_notifications.dart';
import '../../application/study_reminder_plan.dart';
import '../../data/local_device_notifications.dart';

final deviceNotificationsProvider =
    Provider<DeviceNotifications>((_) => LocalDeviceNotifications());

final deviceNotificationUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authProvider.select((s) => s.asData?.value?.user.id)),
);

/// Reads and saves the study time chosen during setup.
abstract interface class ReminderTimeStore {
  Future<String?> read(String userId);
  Future<void> write(String userId, String time);
}

final class _SupabaseReminderTimeStore implements ReminderTimeStore {
  const _SupabaseReminderTimeStore();

  @override
  Future<String?> read(String userId) async {
    final row = await SupabaseService.client
        .from('user_settings')
        .select('reminder_time')
        .eq('user_id', userId)
        .maybeSingle();
    return row?['reminder_time'] as String?;
  }

  @override
  Future<void> write(String userId, String time) => SupabaseService.client
      .from('user_settings')
      .update({'reminder_time': time}).eq('user_id', userId);
}

final reminderTimeStoreProvider =
    Provider<ReminderTimeStore>((_) => const _SupabaseReminderTimeStore());

@immutable
class DeviceNotificationSettings {
  const DeviceNotificationSettings({
    required this.userId,
    required this.enabled,
    required this.remindersEnabled,
    required this.reminderTime,
    required this.onTime,
  });

  final String userId;

  /// Null until this account has been asked on this device.
  final bool? enabled;
  final bool remindersEnabled;
  final String reminderTime;

  /// False when the phone may deliver a reminder late.
  final bool onTime;

  DeviceNotificationSettings copyWith({
    bool? enabled,
    bool? remindersEnabled,
    String? reminderTime,
    bool? onTime,
  }) =>
      DeviceNotificationSettings(
        userId: userId,
        enabled: enabled ?? this.enabled,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        reminderTime: reminderTime ?? this.reminderTime,
        onTime: onTime ?? this.onTime,
      );
}

/// Null while signed out or where the phone cannot show notifications.
final deviceNotificationSettingsProvider = AsyncNotifierProvider<
    DeviceNotificationController,
    DeviceNotificationSettings?>(DeviceNotificationController.new);

class DeviceNotificationController
    extends AsyncNotifier<DeviceNotificationSettings?> {
  static const _defaultTime = '20:00';

  DeviceNotifications get _device => ref.read(deviceNotificationsProvider);

  static String _key(String name, String userId) =>
      'device_notifications.$name.$userId';

  @override
  Future<DeviceNotificationSettings?> build() async {
    final userId = ref.watch(deviceNotificationUserIdProvider);
    if (userId == null || !_device.isSupported) return null;

    final preferences = await SharedPreferences.getInstance();
    final enabled = preferences.getBool(_key('enabled', userId));
    var time = preferences.getString(_key('time', userId));
    try {
      final remote = await ref.read(reminderTimeStoreProvider).read(userId);
      if (isReminderTime(remote)) {
        time = remote;
        await preferences.setString(_key('time', userId), remote!);
      }
    } on Exception catch (error) {
      debugPrint('Reminder time is unavailable (${error.runtimeType}).');
    }
    final settings = DeviceNotificationSettings(
      userId: userId,
      enabled: await _effective(enabled),
      remindersEnabled: preferences.getBool(_key('reminders', userId)) ?? true,
      reminderTime: isReminderTime(time) ? time! : _defaultTime,
      onTime: await _device.canRemindOnTime(),
    );
    await _plan(settings);
    return settings;
  }

  /// Returns false when the phone refuses.
  Future<bool> setEnabled(bool enabled) async {
    final settings = await future;
    if (settings == null) return false;
    final allowed = enabled && await _device.requestPermission();
    await (await SharedPreferences.getInstance())
        .setBool(_key('enabled', settings.userId), allowed);
    await _apply(settings.copyWith(enabled: allowed));
    return allowed == enabled;
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    final settings = await future;
    if (settings == null) return;
    await (await SharedPreferences.getInstance())
        .setBool(_key('reminders', settings.userId), enabled);
    await _apply(settings.copyWith(remindersEnabled: enabled));
  }

  Future<void> setReminderTime(String time) async {
    final settings = await future;
    if (settings == null || !isReminderTime(time)) return;
    await ref.read(reminderTimeStoreProvider).write(settings.userId, time);
    await (await SharedPreferences.getInstance())
        .setString(_key('time', settings.userId), time);
    await _apply(settings.copyWith(reminderTime: time));
  }

  /// The answer arrives with [refresh] when the person comes back to the app.
  Future<void> requestOnTime() => _device.requestRemindOnTime();

  /// No reminder today once the flame is lit.
  Future<void> markStudiedToday() async {
    final settings = await future;
    if (settings == null) return;
    await (await SharedPreferences.getInstance())
        .setString(_key('studied', settings.userId), _today());
    await _plan(settings);
  }

  /// After time in the background: permission may have changed in the phone's
  /// own settings, and the two planned weeks have moved on.
  Future<void> refresh() async {
    final settings = await future;
    if (settings == null) return;
    final chosen = (await SharedPreferences.getInstance())
        .getBool(_key('enabled', settings.userId));
    await _apply(settings.copyWith(
      enabled: await _effective(chosen),
      onTime: await _device.canRemindOnTime(),
    ));
  }

  Future<bool?> _effective(bool? chosen) async =>
      chosen == true ? await _device.isAllowed() : chosen;

  Future<void> _apply(DeviceNotificationSettings settings) async {
    state = AsyncData(settings);
    await _plan(settings);
  }

  Future<void> _plan(DeviceNotificationSettings settings) async {
    if (settings.enabled != true || !settings.remindersEnabled) {
      await _device.scheduleStudyReminders(const []);
      return;
    }
    final preferences = await SharedPreferences.getInstance();
    final moments = planStudyReminders(
      now: DateTime.now(),
      time: settings.reminderTime,
      studiedToday:
          preferences.getString(_key('studied', settings.userId)) == _today(),
    );
    final bodies = [
      tr('Deery đang đợi bạn. Học vài từ rồi thắp lửa nhé!'),
      tr('Chụp một món đồ quanh bạn, Deery kể tên nó cho bạn.'),
      tr('Năm phút ôn từ hôm nay giúp bạn nhớ lâu hơn.'),
      tr('Đừng để chuỗi lửa tắt, vào học một chút nào!'),
    ];
    await _device.scheduleStudyReminders([
      for (final moment in moments)
        (
          at: moment,
          title: tr('Đến giờ học rồi! 🦌'),
          body: bodies[moment.day % bodies.length],
        ),
    ]);
  }

  static String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }
}
