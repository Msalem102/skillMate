import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

RowData deal(
  String title, {
  String peer = 'b',
  String mode = 'hours',
  int revision = 1,
  bool active = false,
  String? cancelling,
}) => {
  'id': title,
  'requester': peer,
  'helper': 'a',
  'revision': revision,
  'status': active ? 'active' : 'pending',
  'agreed': [peer, if (active) 'a'],
  'finished': [if (active && cancelling == null) peer],
  'cancelling': cancelling,
  'updated': '2026-12-20T12:00:00Z',
  'terms': {
    'title': title,
    'mode': mode,
    'minutes': 60,
    'effort': 60,
    'give': mode == 'swap' ? 'Piano lesson' : '',
    'description': 'Student project',
    'deadline': 'Friday',
    'place': 'Online',
  },
};

List<RowData> pending() => [
  deal('Poster design'),
  deal('Guitar lesson', revision: 3, peer: 'c', mode: 'swap'),
  deal('Calculus help', active: true, peer: 'd', mode: 'free'),
  deal('Flutter tutoring', active: true, cancelling: 'b'),
];

Future<void> openHome(WidgetTester tester, List<RowData> deals) async {
  tester.view.physicalSize = const Size(320, 844);
  tester.view.devicePixelRatio = 1;
  final fonts = FontLoader('Poppins');
  for (final weight in ['Regular', 'SemiBold', 'Bold']) {
    fonts.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
  }
  await tester.runAsync(fonts.load);
  addTearDown(store.clearSession);
  store.state = {
    'me': 'a',
    'wallet': {'available': 90, 'held': 0},
    'profiles': [
      for (final (id, name, color) in [
        ('a', 'Mohamed Salem', 0),
        ('b', 'Elif Kaya', 1),
        ('c', 'Arda Tunç', 2),
        ('d', 'Mina Yılmaz', 3),
      ])
        {
          'id': id,
          'name': name,
          'color': color,
          'department': 'Engineering',
          'year': '2nd year',
          'completed': 0,
          'bio': '',
        },
    ],
    'deals': deals,
  };
  await tester.pumpWidget(const SkillMate());
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  test(
    'agreement follows the current proposal, including a change from the helper',
    () {
      final request = deal('Design');
      expect(actionFor(request, 'a'), DealAction.request);
      expect(actionFor(request, 'b'), isNull);
      expect(actionFor(request, 'other'), isNull);
      expect(actionFor({...request, 'agreed': []}, 'a'), isNull);
      expect(actionFor({...request, 'agreed': []}, 'b'), isNull);
      final revised = {
        ...request,
        'revision': 2,
        'agreed': ['a'],
      };
      expect(actionFor(revised, 'b'), DealAction.revision);
      expect(actionFor(revised, 'a'), isNull);
      expect(actionFor({...revised, 'status': 'cancelled'}, 'b'), isNull);
      expect(actionFor({...revised, 'peer_closed': true}, 'b'), isNull);
    },
  );

  test(
    'only a partner’s confirmation prompts completion, unless cancellation is pending',
    () {
      final work = deal('Design', active: true);
      expect(actionFor({...work, 'finished': []}, 'a'), isNull);
      expect(actionFor(work, 'a'), DealAction.completion);
      expect(actionFor(work, 'b'), isNull);
      expect(
        actionFor({...work, 'hold_review': 'pending'}, 'a'),
        DealAction.completion,
      );
      final cancel = {...work, 'cancelling': 'b'};
      expect(actionFor(cancel, 'a'), DealAction.cancellation);
      expect(actionFor(cancel, 'b'), isNull);
      expect(actionFor({...work, 'cancelling': 'a'}, 'a'), isNull);
      expect(
        actionFor({...work, 'cancelling': 'a'}, 'b'),
        DealAction.cancellation,
      );
      for (final state in ['cancelled', 'completed']) {
        expect(actionFor({...cancel, 'status': state}, 'a'), isNull);
      }
    },
  );

  testWidgets(
    'bell and Requests share a live count and a single card per deal',
    (t) async {
      await openHome(t, pending());
      expect(find.text('4'), findsOneWidget);
      await tap(t, find.byTooltip('Action inbox'));
      expect(find.text('Waiting for you (4)'), findsOneWidget);
      for (final label in [
        'Review request',
        'Review changes',
        'Check completion',
        'Review cancellation',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      final updated = {
        ...pending()[1],
        'offer_notice': {'id': 'edit', 'title': 'Piano lesson'},
      };
      store.replaceSnapshot({
        ...store.state,
        'deals': [updated],
      });
      await t.pumpAndSettle();
      expect(find.text('Waiting for you (1)'), findsOneWidget);
      expect(find.text('Guitar lesson'), findsOneWidget);
      expect(find.byType(OfferNotice), findsOneWidget);
      await tap(t, find.byTooltip('Back'));
      await tap(t, find.text('Requests'));
      await tap(t, find.text('Inbox (1)'));
      expect(find.text('Review changes'), findsOneWidget);
      store.replaceSnapshot({
        ...store.state,
        'deals': [
          {...updated, 'status': 'cancelled'},
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('Offer updates'), findsOneWidget);
      expect(find.text('Review changes'), findsNothing);
      store.replaceSnapshot({...store.state, 'deals': []});
      await t.pumpAndSettle();
      expect(find.text('Nothing waiting for you'), findsOneWidget);
      await tap(t, find.byTooltip('Back'));
      expect(find.text('Inbox (0)'), findsOneWidget);
      await tap(t, find.text('Explore'));
      expect(
        t
            .widgetList<Badge>(find.byType(Badge))
            .any((badge) => badge.isLabelVisible),
        isFalse,
      );
    },
  );

  testWidgets(
    'opening a revised deal leaves the action pending until agreement succeeds',
    (t) async {
      final proposal = deal('Poster design', revision: 3);
      await openHome(t, [proposal]);
      final sent = <String>[];
      await http.runWithClient(
        () async {
          await tap(t, find.byTooltip('Action inbox'));
          await tap(t, find.text('Review changes'));
          expect(find.text('Review the deal'), findsOneWidget);
          expect(sent, isEmpty);
          expect(store.pendingActions.length, 1);
          await tap(t, find.text('I agree to this deal'));
          expect(sent, ['agree', 'state']);
          expect(store.offline, isFalse);
          expect(store.pendingActions, isEmpty);
          await tap(t, find.byTooltip('Back'));
          expect(find.text('Nothing waiting for you'), findsOneWidget);
        },
        () => MockClient((r) async {
          final body = jsonDecode(r.body);
          sent.add(body['action']);
          if (body['action'] == 'state') {
            return http.Response(
              jsonEncode({
                ...store.state,
                'deals': [
                  {
                    ...proposal,
                    'agreed': ['a', 'b'],
                    'status': 'active',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          expect(body['payload']['revision'], 3);
          expect(body['payload']['id'], 'Poster design');
          return http.Response('"Poster design"', 200);
        }),
      );
    },
  );
  testWidgets(
    'a new cancellation replaces an open completion prompt and clears on sign-out',
    (t) async {
      final work = deal('Calculus help', active: true);
      await openHome(t, [work]);
      await tap(t, find.byTooltip('Action inbox'));
      expect(find.text('Check completion'), findsOneWidget);
      store.replaceSnapshot({
        ...store.state,
        'deals': [
          {...work, 'cancelling': 'b', 'cancellation_id': 'new'},
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('Check completion'), findsNothing);
      expect(find.text('Waiting for you (1)'), findsOneWidget);
      await tap(t, find.text('Review cancellation'));
      expect(find.text('Accept cancellation'), findsOneWidget);
      expect(find.text('Confirm completion'), findsNothing);
      store.clearSession();
      await t.pumpAndSettle();
      expect(find.byType(ActionInbox, skipOffstage: false), findsNothing);
      expect(find.text('Calculus help', skipOffstage: false), findsNothing);
      expect(store.pendingActions, isEmpty);
    },
  );
}
