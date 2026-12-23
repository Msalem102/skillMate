part of '../main.dart';

extension _HourStyle on HourEvent {
  String get label => switch (this) {
    HourEvent.earned => 'Earned',
    HourEvent.spent => 'Spent',
    HourEvent.reserved => 'Reserved',
    HourEvent.returned => 'Returned',
    HourEvent.allocation => 'Demo allocation',
  };

  IconData get icon => switch (this) {
    HourEvent.earned => Icons.south_west_rounded,
    HourEvent.spent => Icons.north_east_rounded,
    HourEvent.reserved => Icons.lock_outline_rounded,
    HourEvent.returned => Icons.undo_rounded,
    HourEvent.allocation => Icons.card_giftcard_rounded,
  };

  Color get color => switch (this) {
    HourEvent.earned => green,
    HourEvent.spent => orange,
    HourEvent.reserved => const Color(0xffac9982),
    HourEvent.returned => const Color(0xff85948a),
    HourEvent.allocation => muted,
  };
}

class Wallet extends StatefulWidget {
  const Wallet({super.key});
  @override
  State<Wallet> createState() => _WalletState();
}

class _WalletState extends State<Wallet> {
  DateTime? month;

  String periodLabel(DateTime? period) => period == null
      ? 'All time'
      : MaterialLocalizations.of(context).formatMonthYear(period);

  void showPeriods(Set<DateTime> months) {
    final options = {monthOf(DateTime.now()), ...months}.toList()
      ..sort((a, b) => b.compareTo(a));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: title('Choose a period', 20),
            ),
            for (final period in [null, ...options])
              ListTile(
                title: Text(periodLabel(period)),
                selected: month == period,
                trailing: month == period ? const Icon(Icons.check) : null,
                onTap: () {
                  setState(() => month = period);
                  Navigator.pop(sheet);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => watch(() {
    final wallet = store.state['wallet'];
    final statement = SkillHoursStatement(
      store.rows('movements'),
      store.me,
      month: month,
    );
    final deals = {for (final d in store.rows('deals')) d['id']: d};
    return Scaffold(
      appBar: bar(
        'Skill Hours',
        actions: [
          IconButton(
            tooltip: 'How Skill Hours work',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => showDialog<void>(
              context: c,
              builder: (dialog) => AlertDialog(
                title: title('How Skill Hours work'),
                content: const SingleChildScrollView(
                  child: Text(
                    'Earn time by helping someone. Spend it with any student.\n\n'
                    'When a deal starts, the requested time is reserved. Once both students confirm completion, it moves to the helper. Cancelling returns it to the requester. A reviewer can also decide the outcome of a dispute.\n\n'
                    'Each event counts in the month it happened. Demo starting credit appears in activity only.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: scroll([
        panel(
          col([
            emblem(Icons.schedule_rounded),
            gap,
            sub('Available to spend', 15),
            gap,
            headline(duration(wallet['available']), 52, TextAlign.center),
            txt('${duration(wallet['held'])} currently reserved', 14),
          ], center: true),
          radius: 42,
          pad: 24,
        ),
        gap,
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.start,
          children: [
            headline('Statistics', 25),
            Tooltip(
              message: 'Choose a period',
              child: TextButton.icon(
                onPressed: () => showPeriods(statement.months),
                icon: const Icon(Icons.expand_more_rounded, size: 20),
                iconAlignment: IconAlignment.end,
                label: Text(periodLabel(month)),
              ),
            ),
          ],
        ),
        _HourTotals(statement.totals),
        space,
        headline('Activity', 25),
        gap,
        if (statement.entries.isEmpty)
          month == null
              ? empty('No activity yet', 'Offer a skill to start earning time.')
              : empty(
                  'No activity this month',
                  'Choose another period to see more.',
                ),
        for (final entry in statement.entries) ...[
          _HourActivity(entry, deals[entry.deal]),
          gap,
        ],
      ]),
    );
  });
}

class _HourTotals extends StatelessWidget {
  const _HourTotals(this.totals);
  final Map<HourEvent, int> totals;

  @override
  Widget build(BuildContext c) {
    final largest = totals.values.reduce(math.max);
    return panel(
      col([
        for (final item in totals.entries) ...[
          Row(
            children: [
              Icon(item.key.icon, color: item.key.color, size: 18),
              hgap,
              Expanded(child: txt(item.key.label, 14, FontWeight.w500)),
              title(duration(item.value), 15),
            ],
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: largest == 0 ? 0 : item.value / largest,
              color: item.key == HourEvent.earned
                  ? c.colors.primary
                  : item.key.color,
              backgroundColor: c.line,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          gap,
        ],
        sub('Reserved includes time later spent or returned.'),
      ]),
    );
  }
}

class _HourActivity extends StatelessWidget {
  const _HourActivity(this.entry, this.deal);
  final HourEntry entry;
  final RowData? deal;

  @override
  Widget build(BuildContext c) {
    final date = MaterialLocalizations.of(c).formatShortDate(entry.created);
    final time = TimeOfDay.fromDateTime(entry.created).format(c);
    return panel(
      Row(
        children: [
          Icon(entry.event.icon, color: entry.event.color, size: 20),
          hgap,
          Expanded(
            child: col([
              title(entry.event.label, 15),
              if (deal != null) sub(deal!['terms']['title']),
              sub('$date · $time', 11),
            ]),
          ),
          hgap,
          title(duration(entry.minutes), 15),
          if (deal != null) Icon(Icons.chevron_right, color: c.muted, size: 20),
        ],
      ),
      tap: deal == null ? null : () => go(c, DealPage(deal!['id'])),
    );
  }
}
