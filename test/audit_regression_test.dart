import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

const offer = <String, dynamic>{
  'id': 'poster',
  'owner': 'b',
  'title': 'Poster design',
  'category': 'Design',
  'description': 'Campus event',
  'active': true,
  'revision': 1,
  'minutes': 60,
  'modes': ['free'],
  'price': 0,
  'samples': 0,
  'art': '',
  'wanted': '',
};
const deal = <String, dynamic>{
  'id': 'job',
  'offer': 'poster',
  'requester': 'a',
  'helper': 'b',
  'revision': 1,
  'updated': '2026-12-19T12:00:00Z',
  'status': 'completed',
  'finished': ['a', 'b'],
  'agreed': ['a', 'b'],
  'terms': {
    'title': 'Poster design',
    'mode': 'free',
    'effort': 60,
    'minutes': 60,
    'description': 'Campus event',
    'place': 'Online',
    'deadline': 'Friday',
  },
};
const incoming = <String, dynamic>{
  'id': 41,
  'author': 'b',
  'deal': 'job',
  'body': 'First draft',
  'seen': false,
  'created': '2026-12-19T12:00:00Z',
};

Future<void> setup(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 1200);
  t.view.devicePixelRatio = 1;
  final fonts = FontLoader('Poppins');
  for (final weight in ['Regular', 'SemiBold', 'Bold']) {
    fonts.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
  }
  await t.runAsync(fonts.load);
  addTearDown(store.clearSession);
  store.state = {
    'me': 'a',
    'wallet': {'available': 90, 'held': 0},
    'profiles': [
      for (final id in ['a', 'b'])
        {
          'id': id,
          'name': id == 'a' ? 'Test Student' : 'Elif Kaya',
          'department': 'Design',
          'bio': '',
          'color': 0,
          'year': '2',
          'completed': 1,
        },
    ],
    'deals': [deal],
    'offers': [offer],
  };
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  for (final screen in ['Wallet', 'Profile editor', 'Chat', 'Deal']) {
    testWidgets('end session while $screen is open', (t) async {
      await setup(t);
      await t.pumpWidget(const SkillMate());
      await t.pumpAndSettle();
      final page = switch (screen) {
        'Wallet' => const Wallet(),
        'Profile editor' => const ProfileForm(edit: true),
        'Chat' => const Chat('job'),
        _ => const DealPage('job'),
      };
      unawaited(go<void>(t.element(find.byType(Home)), page));
      await t.pumpAndSettle();
      expect(find.byWidget(page), findsOneWidget);
      store.clearSession();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byWidget(page, skipOffstage: false), findsNothing);
      expect(find.text('Test Student', skipOffstage: false), findsNothing);
      expect(find.text('Choose a student'), findsOneWidget);
      expect(Navigator.canPop(t.element(find.byType(Login))), isFalse);
    });
  }

  test('an old retry cannot submit as another student', () async {
    final campus = Campus()..student = 1;
    final calls = <int>[];
    await http.runWithClient(
      () async {
        await expectLater(
          campus.change('message', {'id': 'job', 'body': 'Draft'}),
          throwsA('Your session has ended.'),
        );
      },
      () => MockClient((request) async {
        calls.add(jsonDecode(request.body)['student']);
        campus.clearSession();
        campus.student = 2;
        throw TimeoutException('simulated account switch');
      }),
    );
    expect(calls, [1]);
  });

  testWidgets(
    'closure hides pending drafts and keeps reporting and chat history',
    (t) async {
      await setup(t);
      store.state['messages'] = [
        {...incoming, 'seen': true},
      ];
      await t.pumpWidget(const MaterialApp(home: DealPage('job')));
      await t.pumpAndSettle();
      await tap(t, find.text('Leave a review'));
      store.replaceSnapshot({
        ...store.state,
        'deals': [
          {...deal, 'peer_closed': true},
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('Post review'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Leave a review'), findsNothing);
      expect(find.text('Message Elif'), findsNothing);
      expect(find.byTooltip('Report member'), findsOneWidget);
      await tap(t, find.byTooltip('View conversation'));
      expect(find.byTooltip('Send message'), findsNothing);
      expect(find.text('First draft', findRichText: true), findsOneWidget);
    },
  );

  testWidgets(
    'an open offer disappears on archive, returns on restore and guards a draft',
    (t) async {
      await setup(t);
      await http.runWithClient(() async {
        await t.pumpWidget(const MaterialApp(home: OfferDetail('poster')));
        await t.pumpAndSettle();
        expect(find.text('Send request'), findsOneWidget);
        store.replaceSnapshot({
          ...store.state,
          'offers': [
            {...offer, 'active': false},
          ],
        });
        await t.pumpAndSettle();
        expect(find.text('Send request'), findsNothing);
        expect(find.byTooltip('Save offer'), findsNothing);
        store.replaceSnapshot({
          ...store.state,
          'offers': [
            {...offer, 'revision': 3},
          ],
        });
        await t.pumpAndSettle();
        await tap(t, find.text('Send request'));
        expect(find.text('Next: review the deal'), findsOneWidget);
        store.replaceSnapshot({...store.state, 'offers': <RowData>[]});
        await t.pumpAndSettle();
        expect(find.text('Next: review the deal'), findsNothing);
        expect(find.text('This offer is unavailable.'), findsOneWidget);
      }, () => MockClient((r) async => http.Response('[]', 200)));
    },
  );

  testWidgets('turning off Swap clears hidden text from a paid submission', (
    t,
  ) async {
    await setup(t);
    t.view.physicalSize = const Size(390, 2100);
    await t.pumpWidget(const MaterialApp(home: OfferForm()));
    await t.enterText(find.byType(TextField).first, 'Piano practice');
    await t.enterText(find.byType(TextField).at(1), 'A class for beginners');
    await t.enterText(find.byType(TextField).at(2), 'Guitar lessons');
    await tap(t, find.text('Paid'));
    await tap(t, find.text('Swap'));
    await t.enterText(find.byType(TextField).at(2), '43,50');
    final sent = <Map>[];
    await http.runWithClient(
      () async {
        await tap(t, find.text('Publish my skill'));
      },
      () => MockClient((r) async {
        final body = jsonDecode(r.body);
        if (body['action'] == 'state') {
          return http.Response(jsonEncode(store.state), 200);
        }
        sent.add(body['payload']);
        return http.Response('{"error":"Test complete"}', 400);
      }),
    );
    expect(sent.single['price'], 4350);
    expect(sent.single['wanted'], '');
  });

  testWidgets('legacy hidden swap terms cannot match search', (t) async {
    await setup(t);
    store.state['offers'] = [
      {...offer, 'wanted': 'Guitar lessons'},
    ];
    await t.pumpWidget(const SkillMate());
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Guitar');
    await t.pumpAndSettle();
    expect(find.text('No offers here yet'), findsOneWidget);
  });

  testWidgets('message badge uses full counts with a legacy fallback', (
    t,
  ) async {
    await setup(t);
    store.state['deals'] = [
      {...deal, 'unread': 1},
    ];
    store.state['messages'] = [
      {...incoming, 'author': 'a'},
    ];
    await t.pumpWidget(const SkillMate());
    await t.pumpAndSettle();
    bool dot() =>
        t.widgetList<Badge>(find.byType(Badge)).any((b) => b.isLabelVisible);
    expect(dot(), isTrue);
    store.replaceSnapshot({
      ...store.state,
      'deals': [
        {...deal, 'unread': 0},
      ],
    });
    await t.pumpAndSettle();
    expect(dot(), isFalse);
    store.replaceSnapshot({
      ...store.state,
      'deals': [deal],
      'messages': [incoming],
    });
    await t.pumpAndSettle();
    expect(dot(), isTrue);
  });

  testWidgets('retry read after a temporary failure and stop after success', (
    t,
  ) async {
    await setup(t);
    store.state['messages'] = [incoming];
    final attempts = <int>[];
    await http.runWithClient(
      () async {
        await t.pumpWidget(const MaterialApp(home: Chat('job')));
        await t.pump();
        expect(attempts, [41]);
        await t.pump(const Duration(seconds: 5));
        await t.pump();
        expect(attempts, [41, 41]);
        await t.pump(const Duration(seconds: 20));
        expect(attempts, [41, 41]);
      },
      () => MockClient((r) async {
        final body = jsonDecode(r.body);
        if (body['action'] == 'state') {
          return http.Response(jsonEncode(store.state), 200);
        }
        attempts.add(body['payload']['through']);
        if (attempts.length == 1) {
          return http.Response('{"error":"Temporary outage"}', 503);
        }
        return http.Response('"job"', 200);
      }),
    );
  });

  testWidgets(
    'read retries are limited, newer messages still work and leaving cancels retries',
    (t) async {
      await setup(t);
      store.state['messages'] = [incoming];
      final attempts = <int>[];
      await http.runWithClient(
        () async {
          await t.pumpWidget(const MaterialApp(home: Chat('job')));
          await t.pump();
          for (final seconds in [2, 4, 8, 20]) {
            await t.pump(Duration(seconds: seconds));
            await t.pump();
          }
          expect(attempts, [41, 41, 41, 41]);
          store.replaceSnapshot({
            ...store.state,
            'messages': [
              incoming,
              {...incoming, 'id': 42},
            ],
          });
          await t.pump();
          await t.pump();
          expect(attempts.last, 42);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 30));
          expect(attempts.length, 5);
        },
        () => MockClient((r) async {
          final body = jsonDecode(r.body);
          if (body['action'] == 'state') {
            return http.Response(jsonEncode(store.state), 200);
          }
          attempts.add(body['payload']['through']);
          return http.Response('{"error":"Temporary outage"}', 503);
        }),
      );
    },
  );
}
