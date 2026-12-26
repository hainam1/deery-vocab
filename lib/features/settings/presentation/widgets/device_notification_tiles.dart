import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../notifications/presentation/providers/device_notification_provider.dart';
import 'settings_toggle.dart';

typedef SettingsIconBadgeBuilder = Widget Function({
  required IconData icon,
  required Color color,
});

/// Phone notifications and the daily study reminder. Shows nothing where the
/// app cannot post notifications, such as in a browser.
class DeviceNotificationTiles extends ConsumerStatefulWidget {
  const DeviceNotificationTiles({super.key, required this.iconBadge});

  final SettingsIconBadgeBuilder iconBadge;

  @override
  ConsumerState<DeviceNotificationTiles> createState() =>
      _DeviceNotificationTilesState();
}

class _DeviceNotificationTilesState
    extends ConsumerState<DeviceNotificationTiles> {
  bool _busy = false;

  DeviceNotificationController get _controller =>
      ref.read(deviceNotificationSettingsProvider.notifier);

  Future<void> _run(Future<String?> Function() action) async {
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } catch (error) {
      debugPrint('Notification setting failed (${error.runtimeType}).');
      message = tr('Chưa lưu được. Hãy kiểm tra mạng rồi thử lại.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) {
      showTopNotification(context, SnackBar(content: Text(message)));
    }
  }

  Future<void> _pickTime(String current) async {
    final parts = current.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
      helpText: tr('Chọn giờ nhắc học'),
    );
    if (picked == null || !mounted) return;
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(picked.hour)}:${two(picked.minute)}';
    await _run(() async {
      await _controller.setReminderTime(time);
      return tr('Deery sẽ nhắc bạn lúc {0} mỗi ngày.', [time]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(deviceNotificationSettingsProvider).valueOrNull;
    if (settings == null) return const SizedBox.shrink();
    final enabled = settings.enabled == true;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          ListTile(
            key: const Key('device-notifications-tile'),
            contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            leading: widget.iconBadge(
              icon: Icons.notifications_active_outlined,
              color: AppColors.coral,
            ),
            title: Text(tr('Thông báo trên máy'), style: _titleStyle),
            subtitle: Text(
              enabled ? tr('Đang bật') : tr('Đang tắt'),
              style: _subtitleStyle,
            ),
            trailing: SettingsToggle(
              key: const Key('device-notifications-switch'),
              value: enabled,
              semanticLabel: tr('Thông báo trên máy'),
              onChanged: _busy
                  ? null
                  : (value) => _run(() async {
                        final done = await _controller.setEnabled(value);
                        return done
                            ? null
                            : tr(
                                'Điện thoại đang chặn thông báo của app. Hãy cho phép trong Cài đặt của máy.');
                      }),
            ),
          ),
          if (enabled)
            ListTile(
              key: const Key('study-reminder-tile'),
              contentPadding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
              leading: widget.iconBadge(
                icon: Icons.alarm_rounded,
                color: AppColors.yellow,
              ),
              title: Text(tr('Nhắc học mỗi ngày'), style: _titleStyle),
              subtitle: Text(
                settings.remindersEnabled
                    ? tr('Lúc {0}. Chạm để đổi giờ', [settings.reminderTime])
                    : tr('Đang tắt'),
                style: _subtitleStyle,
              ),
              trailing: SettingsToggle(
                key: const Key('study-reminder-switch'),
                value: settings.remindersEnabled,
                semanticLabel: tr('Nhắc học mỗi ngày'),
                onChanged: _busy
                    ? null
                    : (value) => _run(() async {
                          await _controller.setRemindersEnabled(value);
                          return null;
                        }),
              ),
              onTap: _busy || !settings.remindersEnabled
                  ? null
                  : () => _pickTime(settings.reminderTime),
            ),
          if (enabled && settings.remindersEnabled && !settings.onTime)
            ListTile(
              key: const Key('reminder-on-time-tile'),
              contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              leading: widget.iconBadge(
                icon: Icons.timer_outlined,
                color: AppColors.lime,
              ),
              title: Text(tr('Cho phép nhắc đúng giờ'), style: _titleStyle),
              subtitle: Text(
                tr('Khi chưa cho phép, điện thoại có thể báo trễ tới 1 giờ'),
                style: _subtitleStyle,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _busy
                  ? null
                  : () => _run(() async {
                        await _controller.requestOnTime();
                        return null;
                      }),
            ),
          const Divider(height: 1, indent: 56, color: Color(0x241A1A1A)),
        ],
      ),
    );
  }
}

const _titleStyle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w900,
  color: AppColors.ink,
);

const _subtitleStyle = TextStyle(
  fontSize: 13.5,
  fontWeight: FontWeight.w700,
  color: AppColors.mutedInk,
);
