import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/skill_hours.dart';
import 'package:skillmate/store.dart';

RowData movement(
  String kind,
  int minutes,
  DateTime local,
  String? deal, {
  String payer = 'a',
  String recipient = 'a',
}) => {
  'kind': kind,
  'payer': kind == 'allocation' ? null : payer,
  'recipient': recipient,
  'minutes': minutes,
  'created': local.toUtc().toIso8601String(),
  'deal': deal,
};

final history = [
  movement('hold', 60, DateTime(2026, 2, 15, 12), 'guitar'),
  movement('release', 30, DateTime(2026, 2, 8, 16), 'math'),
  movement('hold', 30, DateTime(2026, 2, 7, 13), 'math'),
  movement('settle', 45, DateTime(2026, 2, 1, 0, 1), 'poster', recipient: 'b'),
  movement('hold', 45, DateTime(2026, 1, 31, 23, 59), 'poster'),
  movement('settle', 120, DateTime(2026, 1, 15, 17), 'coding', payer: 'b'),
  movement('allocation', 90, DateTime(2026, 1, 1, 10), null),
];

void main() {
  test(
    'holds, returns and demo credit do not inflate earnings or spending',
    () {
      final statement = SkillHoursStatement(history, 'a');
      expect(statement.entries.length, 7);
      expect(statement.totals, {
        HourEvent.earned: 120,
        HourEvent.spent: 45,
        HourEvent.reserved: 135,
        HourEvent.returned: 30,
      });
      expect(statement.entries.last.event, HourEvent.allocation);
      final peer = SkillHoursStatement(history, 'b');
      expect(peer.entries.length, 2);
      expect(peer.totals[HourEvent.earned], 45);
      expect(peer.totals[HourEvent.spent], 120);
      expect(peer.totals[HourEvent.returned], 0);
      expect(peer.totals[HourEvent.reserved], 0);
    },
  );

  test(
    'local month boundaries separate a reservation and its later payment',
    () {
      final january = SkillHoursStatement(
        history,
        'a',
        month: DateTime(2026, 1),
      );
      final february = SkillHoursStatement(
        history,
        'a',
        month: DateTime(2026, 2),
      );
      expect(january.months, {DateTime(2026, 1), DateTime(2026, 2)});
      expect(january.totals[HourEvent.reserved], 45);
      expect(january.totals[HourEvent.spent], 0);
      expect(february.totals[HourEvent.spent], 45);
      expect(february.totals[HourEvent.reserved], 90);
      expect(february.totals[HourEvent.returned], 30);
      expect(february.totals[HourEvent.earned], 0);
      expect(february.entries.length, 4);
      final otherYear = SkillHoursStatement(
        history,
        'a',
        month: DateTime(2025, 2),
      );
      expect(otherYear.entries, isEmpty);
      expect(otherYear.totals.values, everyElement(0));
    },
  );

  testWidgets(
    'a selected month filters activity, keeps live balances and opens the deal',
    (t) async {
      final fonts = FontLoader('Poppins');
      for (final weight in ['Regular', 'SemiBold', 'Bold']) {
        fonts.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
      }
      await t.runAsync(fonts.load);
      t.view.physicalSize = const Size(320, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(store.clearSession);
      store.state = {
        'me': 'a',
        'profiles': [
          for (final id in ['a', 'b'])
            {
              'id': id,
              'name': id == 'a' ? 'Mohamed Salem' : 'Elif Kaya',
              'color': 0,
            },
        ],
        'deals': [
          for (final (id, label, minutes) in [
            ('poster', 'Poster design', 45),
            ('guitar', 'Guitar lesson', 60),
            ('math', 'Calculus help', 30),
            ('coding', 'Flutter tutoring', 120),
          ])
            {
              'id': id,
              'requester': id == 'coding' ? 'b' : 'a',
              'helper': id == 'coding' ? 'a' : 'b',
              'status': id == 'math'
                  ? 'cancelled'
                  : id == 'guitar'
                  ? 'active'
                  : 'completed',
              'hold_review': id == 'math'
                  ? 'release'
                  : id == 'poster'
                  ? 'settle'
                  : null,
              'revision': 1,
              'agreed': ['a', 'b'],
              'finished': [],
              'terms': {
                'title': label,
                'mode': 'hours',
                'minutes': minutes,
                'effort': minutes,
                'description': label,
                'place': 'Online',
                'deadline': 'Friday',
              },
            },
        ],
        'wallet': {'available': 105, 'held': 60},
        'movements': history,
      };
      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(MaterialApp(theme: darkTheme, home: const Wallet()));
      await t.pumpAndSettle();
      expect(find.text('2h 15m'), findsOneWidget);
      expect(find.text('1h 45m'), findsOneWidget);
      await tap(find.text('All time'));
      await tap(find.text('January 2026'));
      expect(find.text('1h 45m'), findsOneWidget);
      expect(find.text('1h currently reserved'), findsOneWidget);
      expect(find.text('2h 15m'), findsNothing);
      expect(find.text('0m'), findsNWidgets(2));
      expect(find.text('Guitar lesson'), findsNothing);
      await tap(find.text('Poster design'));
      expect(find.byType(DealPage), findsOneWidget);
      expect(find.textContaining('paid to the helper'), findsOneWidget);
      await tap(find.byTooltip('Back'));
      expect(find.text('January 2026'), findsOneWidget);
      store.replaceSnapshot({
        ...store.state,
        'wallet': {'available': 165, 'held': 0},
        'movements': [
          movement('release', 60, DateTime(2026, 3, 1), 'guitar'),
          ...history,
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('January 2026'), findsOneWidget);
      expect(find.text('2h 45m'), findsOneWidget);
      expect(find.text('Guitar lesson'), findsNothing);
      await tap(find.text('January 2026'));
      await tap(find.text('March 2026'));
      expect(find.text('Guitar lesson'), findsOneWidget);
      expect(find.text('Returned'), findsNWidgets(2));
    },
  );

  testWidgets('an empty wallet shows zero totals and an explanation', (
    t,
  ) async {
    store.state = {
      'me': 'a',
      'wallet': {'available': 0, 'held': 0},
    };
    addTearDown(store.clearSession);
    await t.pumpWidget(MaterialApp(theme: lightTheme, home: const Wallet()));
    await t.pumpAndSettle();
    expect(find.text('0m'), findsNWidgets(5));
    expect(find.text('No activity yet'), findsOneWidget);
    await t.tap(find.byTooltip('How Skill Hours work'));
    await t.pumpAndSettle();
    expect(find.textContaining('both students confirm'), findsOneWidget);
  });
}
