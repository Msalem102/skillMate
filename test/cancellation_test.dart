import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  for (final (me, label, action) in [
    ('helper', 'Accept cancellation', 'release'),
    ('helper', 'Keep the deal', 'keep'),
    ('requester', 'Withdraw cancellation', 'keep'),
  ]) {
    testWidgets('$label sends the cancellation the student saw', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(500, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(store.clearSession);
      final deal = <String, dynamic>{
        'id': 'deal',
        'revision': 3,
        'status': 'active',
        'requester': 'requester',
        'helper': 'helper',
        'finished': [],
        'cancelling': 'requester',
        'cancellation_id': 'first',
        'terms': {
          'mode': 'hours',
          'minutes': 60,
          'effort': 60,
          'title': 'Logo design',
          'description': 'Club logo',
          'deadline': 'Friday',
          'place': 'Online',
        },
      };
      store.state = {
        'me': me,
        'profiles': [
          {'id': 'requester', 'name': 'Mohamed'},
          {'id': 'helper', 'name': 'Elif'},
        ],
        'deals': [deal],
      };
      await tester.pumpWidget(const MaterialApp(home: DealPage('deal')));
      await tester.pumpAndSettle();
      final sent = <Map>[];
      await http.runWithClient(
        () async {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          if (action == 'release') {
            // A new cancellation arrives while the original dialog is open.
            store.replaceSnapshot({
              ...store.state,
              'deals': [
                {...deal, 'cancellation_id': 'second'},
              ],
            });
            await tester.pumpAndSettle();
            await tester.tap(
              find.text('Cancel this deal and release any hold'),
            );
            await tester.pumpAndSettle();
          }
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body);
          if (body['action'] == 'state') {
            return http.Response(jsonEncode(store.state), 200);
          }
          sent.add(body);
          return http.Response('"deal"', 200);
        }),
      );
      expect(sent.single['action'], action);
      expect(sent.single['payload']['revision'], 3);
      expect(sent.single['payload']['cancellation_id'], 'first');
    });
  }
}
