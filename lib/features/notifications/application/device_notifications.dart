/// Notifications shown by the phone itself, outside the app.
abstract interface class DeviceNotifications {
  /// False in a browser and on desktop, where the app offers no such setting.
  bool get isSupported;

  /// Emits the route of every notification the person opens, including the one
  /// that started the app.
  Stream<String> get openedRoutes;

  Future<bool> isAllowed();

  /// Asks through the system dialog. The phone may answer without showing it
  /// after an earlier refusal.
  Future<bool> requestPermission();

  /// False when Android may deliver a reminder up to an hour late to save
  /// battery, which is its default since version 14.
  Future<bool> canRemindOnTime();

  /// Opens the phone's own page for that permission.
  Future<void> requestRemindOnTime();

  /// Replaces every planned study reminder.
  Future<void> scheduleStudyReminders(
    List<({DateTime at, String title, String body})> reminders,
  );

  Future<void> cancelAll();
}
