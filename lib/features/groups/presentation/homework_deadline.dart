import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';

/// The end of the day [days] from now: "7 days" never means the middle of a
/// lesson.
DateTime homeworkDeadlineIn(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days, 23, 59);
}

String homeworkDeadlineText(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  final day = switch (local.weekday) {
    DateTime.monday => tr('Thứ Hai'),
    DateTime.tuesday => tr('Thứ Ba'),
    DateTime.wednesday => tr('Thứ Tư'),
    DateTime.thursday => tr('Thứ Năm'),
    DateTime.friday => tr('Thứ Sáu'),
    DateTime.saturday => tr('Thứ Bảy'),
    _ => tr('Chủ Nhật'),
  };
  return '${two(local.hour)}:${two(local.minute)} · $day, '
      '${two(local.day)}/${two(local.month)}/${local.year}';
}

/// When homework is due: a few usual days, or any day and time.
class HomeworkDeadlineField extends StatefulWidget {
  const HomeworkDeadlineField({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final DateTime initial;
  final ValueChanged<DateTime> onChanged;

  @override
  State<HomeworkDeadlineField> createState() => _HomeworkDeadlineFieldState();
}

class _HomeworkDeadlineFieldState extends State<HomeworkDeadlineField> {
  late DateTime _value = widget.initial.toLocal();
  String? _error;

  void _set(DateTime value) {
    if (!value.isAfter(DateTime.now())) {
      setState(() => _error = tr('Hạn nộp phải sau lúc này.'));
      return;
    }
    setState(() {
      _value = value;
      _error = null;
    });
    widget.onChanged(value);
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // The server takes sixty days; the last one stays free for the time.
    final last = DateTime(now.year, now.month, now.day + 59);
    final day = await showDatePicker(
      context: context,
      initialDate: _value.isBefore(today)
          ? today
          : _value.isAfter(last)
              ? last
              : _value,
      firstDate: today,
      lastDate: last,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_value),
    );
    if (time == null || !mounted) return;
    _set(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            child: InkWell(
              key: const Key('homework-deadline-pick'),
              borderRadius: BorderRadius.circular(12),
              onTap: _pick,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: tr('Hạn nộp'),
                  errorText: _error,
                  suffixIcon: const Icon(Icons.calendar_month_rounded),
                ),
                child: Text(
                  homeworkDeadlineText(_value),
                  key: const Key('homework-deadline-text'),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final days in const [1, 3, 7, 14])
                ChoiceChip(
                  key: Key('homework-deadline-$days'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  showCheckmark: false,
                  selected: _value == homeworkDeadlineIn(days),
                  selectedColor: AppColors.paleGold,
                  label: Text(tr('{0} ngày', [days])),
                  onSelected: (_) => _set(homeworkDeadlineIn(days)),
                ),
            ],
          ),
        ],
      );
}
