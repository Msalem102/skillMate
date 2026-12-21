import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

const offer = <String, dynamic>{
  'owner': 'b',
  'title': 'Piano lessons',
  'modes': ['free'],
  'minutes': 30,
};

Future<void> tap(WidgetTester t, String text) async {
  final target = find.text(text);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      160,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    store.state = {
      'me': 'a',
      'profiles': [
        {'id': 'b', 'name': 'Elif Kaya'},
      ],
    };
  });
  tearDown(store.clearSession);

  test('keeps old wording without guessing a date or time', () {
    final terms = {'deadline': 'Next Friday'};
    expect(deadlineLabel(terms), 'Next Friday');
    expect(DeadlineDraft(terms).instant, isNull);
  });

  test('requires both selections and rechecks the deadline at send time', () {
    final now = DateTime(2031, 2, 6, 8, 29);
    final draft = DeadlineDraft({});
    expect(draft.error(now), contains('both'));
    draft.day = now;
    expect(draft.error(now), contains('both'));
    draft.time = const TimeOfDay(hour: 8, minute: 30);
    expect(draft.error(now), isNull);
    expect(draft.error(DateTime(2031, 2, 6, 8, 30)), contains('future'));
    expect(draft.error(DateTime(2031, 2, 7)), contains('future'));
  });

  test('an offset timestamp round trips exactly through the local editor', () {
    final terms = {'deadline_at': '2032-03-01T00:15:00+03:00'};
    final due = DateTime.utc(2032, 2, 29, 21, 15);
    final draft = DeadlineDraft(terms);
    expect(draft.instant!.toUtc(), due);
    expect(draft.time, TimeOfDay.fromDateTime(due.toLocal()));
    expect(deadlineLabel(terms), contains('(UTC'));
    expect(
      deadlineLabel(terms),
      deadlineLabel({'deadline_at': due.toIso8601String()}),
    );
  });

  testWidgets('pickers support cancel, review and editing on a narrow screen', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 680);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(theme: darkTheme, home: const Proposal(offer)),
    );
    await t.enterText(find.byType(TextField).first, 'Practice scales');
    await tap(t, 'Pick date');
    await tap(t, 'Cancel');
    expect(find.text('Pick date'), findsOneWidget);
    await tap(t, 'Pick date');
    await tap(t, 'OK');
    await tap(t, 'Pick time');
    await tap(t, 'Cancel');
    expect(find.text('Pick time'), findsOneWidget);
    await tap(t, 'Pick time');
    await tap(t, 'OK');
    await tap(t, 'Next: review the deal');
    expect(find.textContaining('17:00 (UTC'), findsOneWidget);
    await tap(t, 'Edit details');
    await t.scrollUntilVisible(
      find.text('17:00'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('17:00'), findsOneWidget);
    expect(find.text('Pick date'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a revised deadline is prefilled and sent as a UTC instant', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    final due = DateTime(2099, 7, 15, 9, 5).toUtc().toIso8601String();
    final existing = {
      'id': 'lesson',
      'requester': 'a',
      'helper': 'b',
      'revision': 4,
      'terms': {
        'title': offer['title'],
        'description': 'Practice scales',
        'mode': 'free',
        'minutes': 30,
        'deadline_at': due,
        'place': 'Studio',
      },
    };
    final sent = <RowData>[];
    await http.runWithClient(
      () async {
        await t.pumpWidget(
          MaterialApp(home: Proposal(offer, existing: existing)),
        );
        expect(find.text('15 Jul 2099'), findsOneWidget);
        expect(find.text('09:05'), findsOneWidget);
        await tap(t, 'Next: review the deal');
        expect(find.textContaining('15 Jul 2099 · 09:05'), findsOneWidget);
        await tap(t, 'Send revised terms');
        expect(sent.single['action'], 'revise');
        expect(sent.single['payload']['deadline_at'], due);
        expect(sent.single['payload']['revision'], 4);
        expect(sent.single['payload'], isNot(contains('deadline')));
      },
      () => MockClient((r) async {
        final body = jsonDecode(r.body);
        if (body['action'] == 'state') {
          return http.Response(jsonEncode(store.state), 200);
        }
        sent.add(body);
        return http.Response('"lesson"', 200);
      }),
    );
  });
}
