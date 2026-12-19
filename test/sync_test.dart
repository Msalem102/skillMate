import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  test('a saved offer disappears on archive and returns on restore', () async {
    const id = 'poster';
    const offer = {'id': id, 'created': '1', 'active': true};
    var cache = <String, dynamic>{};
    Future<void> refresh(String generation, String since, bool active) async {
      cache = (await readChanges(
        cache,
        (_, payload) async => {
          'me': 'student',
          'generation': generation,
          'since': since,
          'page_size': 40,
          'offers': active ? [offer] : null,
          'saved': active ? [id] : null,
        },
        () => true,
      ))!;
    }

    await refresh('a', '1', true);
    expect(cache['saved'], [id]);
    await refresh('b', '2', false);
    expect(cache['saved'], isEmpty);
    expect(cache['offers'], isEmpty);
    await refresh('b', '3', true);
    expect(cache['saved'], [id]);
    expect(cache['offers'], [offer]);
  });

  test(
    'pages use stable keys, retain history and deduplicate a replay',
    () async {
      final page = <String, dynamic>{
        'me': 'me',
        'generation': 'a',
        'since': '3',
        'page_size': 2,
      };
      final recent = {'id': 3, 'body': 'new'};
      final cache = await readChanges({}, (action, payload) async {
        if (payload.containsKey('before')) {
          expect(payload['before'], {'offers': 'b'});
          return {
            ...page,
            'offers': [
              {'id': 'a', 'created': '1'},
            ],
          };
        }
        return {
          ...page,
          'offers': [
            {'id': 'c', 'created': '3'},
            {'id': 'b', 'created': '2'},
          ],
          'messages': [
            {'id': 2},
            {'id': 1},
          ],
        };
      }, () => true);
      expect(cache!['offers'].length, 3);
      final next = await readChanges(cache, (action, payload) async {
        expect(payload['since'], '3');
        return {
          ...page,
          'since': '4',
          'messages': [recent],
          'deals': [
            {'id': 'x', 'last_message': recent},
          ],
        };
      }, () => true);
      expect(next!['messages'].map((m) => m['id']), [1, 2, 3]);
      final reset = await readChanges(
        next,
        (a, p) async => {...page, 'generation': 'b'},
        () => true,
      );
      expect(reset!['offers'], isEmpty);
      expect(reset['messages'], isEmpty);
      expect(
        await readChanges(next, (a, p) async => page, () => false),
        isNull,
      );
    },
  );

  testWidgets(
    'a real PNG decodes and malformed legacy data shows a placeholder',
    (tester) async {
      const png =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      await tester.runAsync(() async {
        await validatePhoto(base64Decode(png));
        await expectLater(
          validatePhoto(utf8.encode('ordinary text')),
          throwsA(isA<String>()),
        );
      });
      await tester.pumpWidget(
        MaterialApp(home: galleryImage('YQ==YQ==YQ==YQ==YQ==')),
      );
      expect(find.byIcon(Icons.broken_image), findsOneWidget);
    },
  );

  testWidgets('a restricted session clears cached data and hides open routes', (
    tester,
  ) async {
    addTearDown(store.clearSession);
    store.state = {'me': 'student'};
    await tester.pumpWidget(const SkillMate());
    await tester.pumpAndSettle();
    await http.runWithClient(
      () async {
        await store.refresh();
        await tester.pumpAndSettle();
      },
      () => MockClient(
        (r) async => http.Response(
          '{"error":"This account is suspended or closed."}',
          400,
        ),
      ),
    );
    expect(find.text('This account is suspended or closed.'), findsOneWidget);
    expect(store.state, isEmpty);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(store.restricted, isFalse);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a report and a closure request require explicit submission', (
    tester,
  ) async {
    addTearDown(store.clearSession);
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                reportAction(context, {'name': 'Elif Kaya', 'id': 'helper'}),
                TextButton(
                  onPressed: () => requestClosure(context),
                  child: const Text('Closure'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await http.runWithClient(
      () async {
        await tap(find.byTooltip('Report member'));
        await tester.enterText(find.byType(TextField), 'Test report');
        await tap(find.text('Send report'));
        await tap(find.text('Closure'));
        await tap(find.text('Back'));
        expect(calls, ['report']);
        await tap(find.text('Closure'));
        await tap(find.text('Request closure'));
      },
      () => MockClient((r) async {
        final body = jsonDecode(r.body);
        if (body['action'] == 'state') return http.Response('{}', 200);
        if (body['action'] == 'report') {
          expect(body['payload']['subject'], 'helper');
          expect(body['payload']['reason'], 'Test report');
        }
        calls.add(body['action']);
        return http.Response('"ticket"', 200);
      }),
    );
    expect(calls, ['report', 'request_closure']);
  });
}
