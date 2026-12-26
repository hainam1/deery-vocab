String _two(int value) => value.toString().padLeft(2, '0');

/// `24/12/2026`, in the time zone of this device.
String dayText(DateTime time) {
  final local = time.toLocal();
  return '${_two(local.day)}/${_two(local.month)}/${local.year}';
}

/// `24/12/2026 21:05`, in the time zone of this device.
String dayTimeText(DateTime time) {
  final local = time.toLocal();
  return '${dayText(local)} ${_two(local.hour)}:${_two(local.minute)}';
}
