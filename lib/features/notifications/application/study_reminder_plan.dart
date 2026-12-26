/// Two weeks of reminders. They are planned again at every app start, so
/// someone who stays away longer than that is left alone.
const studyReminderDays = 14;

final _timePattern = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])$');

bool isReminderTime(String? value) =>
    value != null && _timePattern.hasMatch(value);

/// The local moments to remind at, one a day. Today is skipped once its time
/// has passed or when the person already studied.
List<DateTime> planStudyReminders({
  required DateTime now,
  required String time,
  required bool studiedToday,
}) {
  final match = _timePattern.firstMatch(time);
  if (match == null) throw ArgumentError.value(time, 'time', 'must be HH:mm');
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  return [
    for (var day = 0; day < studyReminderDays; day++)
      DateTime(now.year, now.month, now.day + day, hour, minute),
  ]
      .where((moment) => moment.isAfter(now))
      .where((moment) => !studiedToday || moment.day != now.day)
      .toList(growable: false);
}
