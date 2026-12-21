part of '../main.dart';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _clockTime(TimeOfDay time) =>
    '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

String _calendarDate(DateTime day) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

DateTime? _savedDeadline(RowData terms) =>
    DateTime.tryParse(terms['deadline_at'] ?? '')?.toLocal();

String deadlineLabel(RowData terms) {
  final due = _savedDeadline(terms);
  // Old terms can contain relative wording. Never infer an instant from it.
  if (due == null) return terms['deadline'] ?? 'Unspecified';
  final offset = due.timeZoneOffset.inMinutes;
  final zone =
      'UTC${offset < 0 ? '-' : '+'}${_twoDigits(offset.abs() ~/ 60)}:${_twoDigits(offset.abs() % 60)}';
  return '${_calendarDate(due)} · ${_clockTime(TimeOfDay.fromDateTime(due))} ($zone)';
}

class DeadlineDraft {
  DeadlineDraft(RowData terms) : original = _savedDeadline(terms) {
    day = original;
    if (original != null) time = TimeOfDay.fromDateTime(original!);
  }

  final DateTime? original;
  DateTime? day;
  TimeOfDay? time;

  DateTime? get instant {
    final date = day, clock = time;
    if (date == null || clock == null) return null;
    // Preserve the exact instant when an unchanged hour occurs twice at a
    // daylight saving transition. Reject skipped times instead of moving them.
    if (original != null &&
        DateUtils.isSameDay(original, date) &&
        TimeOfDay.fromDateTime(original!) == clock) {
      return original;
    }
    final due = DateTime(
      date.year,
      date.month,
      date.day,
      clock.hour,
      clock.minute,
    );
    if (!DateUtils.isSameDay(date, due) ||
        TimeOfDay.fromDateTime(due) != clock) {
      return null;
    }
    return due;
  }

  String? error(DateTime now) {
    if (day == null || time == null) {
      return 'Choose both a deadline date and time.';
    }
    final due = instant;
    if (due == null) {
      return 'That time does not exist on this date. Choose another time.';
    }
    if (!due.isAfter(now)) return 'Choose a future deadline.';
    return null;
  }
}

class _DeadlineFields extends StatelessWidget {
  const _DeadlineFields(this.draft, this.previous, this.changed);
  final DeadlineDraft draft;
  final String? previous;
  final VoidCallback changed;

  Future<void> pickDate(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = draft.day;
    final date = await showDatePicker(
      context: context,
      helpText: 'Deadline date',
      firstDate: today,
      initialDate: selected == null || selected.isBefore(today)
          ? DateUtils.addDaysToDate(today, 1)
          : selected,
      lastDate: DateTime(9999, 12, 31),
    );
    if (!context.mounted || date == null) return;
    draft.day = date;
    changed();
  }

  Future<void> pickTime(BuildContext context) async {
    final time = await showTimePicker(
      context: context,
      helpText: 'Deadline time',
      initialTime: draft.time ?? const TimeOfDay(hour: 17, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!context.mounted || time == null) return;
    draft.time = time;
    changed();
  }

  @override
  Widget build(BuildContext context) {
    Widget picker(String label, IconData icon, VoidCallback tap) =>
        OutlinedButton(
          onPressed: tap,
          style: OutlinedButton.styleFrom(
            backgroundColor: context.card,
            side: BorderSide(color: context.line),
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 7),
              Flexible(child: txt(label, 13, FontWeight.w500)),
            ],
          ),
        );
    return labelled(
      'Deadline',
      col([
        if (draft.original == null && previous != null) ...[
          sub('Previous deadline: $previous'),
          gap,
        ],
        Row(
          children: [
            Expanded(
              flex: 6,
              child: picker(
                draft.day == null ? 'Pick date' : _calendarDate(draft.day!),
                Icons.calendar_today_outlined,
                () => pickDate(context),
              ),
            ),
            hgap,
            Expanded(
              flex: 5,
              child: picker(
                draft.time == null ? 'Pick time' : _clockTime(draft.time!),
                Icons.schedule,
                () => pickTime(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        sub('Use your local time. Each student sees their own time zone.'),
      ]),
    );
  }
}
