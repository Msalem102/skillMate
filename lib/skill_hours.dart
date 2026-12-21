import 'store.dart';

enum HourEvent { earned, spent, reserved, returned, allocation }

typedef HourEntry = ({
  HourEvent event,
  int minutes,
  DateTime created,
  String? deal,
});

DateTime monthOf(DateTime date) => DateTime(date.year, date.month);

/// A statement records events in local calendar months. The current wallet
/// balance comes from the server and is independent of the selected month.
class SkillHoursStatement {
  final entries = <HourEntry>[];
  final totals = <HourEvent, int>{
    HourEvent.earned: 0,
    HourEvent.spent: 0,
    HourEvent.reserved: 0,
    HourEvent.returned: 0,
  };
  final months = <DateTime>{};

  SkillHoursStatement(
    Iterable<RowData> movements,
    String student, {
    DateTime? month,
  }) {
    for (final row in movements) {
      final payer = row['payer'] == student;
      final recipient = row['recipient'] == student;
      // The payer is also the recipient for holds and releases. Only a
      // settlement transfers time between students, including reviewer decisions.
      final event = switch (row['kind']) {
        'hold' when payer => HourEvent.reserved,
        'release' when payer => HourEvent.returned,
        'settle' when recipient => HourEvent.earned,
        'settle' when payer => HourEvent.spent,
        'allocation' when recipient => HourEvent.allocation,
        _ => null,
      };
      if (event == null) continue;
      final created = DateTime.parse(row['created']).toLocal();
      final period = monthOf(created);
      months.add(period);
      if (month != null && period != monthOf(month)) continue;

      final int minutes = row['minutes'];
      entries.add((
        event: event,
        minutes: minutes,
        created: created,
        deal: row['deal'],
      ));
      // Demo starting credit appears in activity but is never an earning.
      if (event != HourEvent.allocation) {
        totals[event] = totals[event]! + minutes;
      }
    }
  }
}
