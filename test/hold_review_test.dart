import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  const request = 'Request a Skill Hours review';
  for (final me in ['requester', 'helper']) {
    testWidgets(
      '$me can request help while normal deal actions remain available',
      (tester) async {
        final fonts = FontLoader('Poppins')
          ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
        await tester.runAsync(fonts.load);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(store.clearSession);
        final helper = me == 'helper';
        final deal = <String, dynamic>{
          'id': 'deal',
          'requester': 'requester',
          'helper': 'helper',
          'status': 'active',
          'revision': 2,
          'finished': [if (helper) 'helper'],
          if (!helper) 'cancelling': 'requester',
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
            {'id': 'requester', 'name': 'Mohamed Salem'},
            {'id': 'helper', 'name': 'Elif Kaya'},
          ],
          'deals': [deal],
        };
        await tester.pumpWidget(const MaterialApp(home: DealPage('deal')));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(DealPage), const Offset(0, -600));
        await tester.pumpAndSettle();
        final sent = <Map>[];
        await http.runWithClient(
          () async {
            await tester.tap(find.text(request));
            await tester.pumpAndSettle();
            final submit = find.widgetWithText(FilledButton, 'Submit request');
            expect(tester.widget<FilledButton>(submit).onPressed, isNull);
            await tester.enterText(
              find.byType(TextField),
              '  No response since Friday.  ',
            );
            await tester.pumpAndSettle();
            await tester.tap(submit);
            await tester.pumpAndSettle();
          },
          () => MockClient((req) async {
            final body = jsonDecode(req.body);
            if (body['action'] == 'state') {
              return http.Response(
                jsonEncode({
                  ...store.state,
                  'deals': [
                    {...deal, 'hold_review': 'pending'},
                  ],
                }),
                200,
              );
            }
            sent.add(body);
            return http.Response('"deal"', 200);
          }),
        );
        expect(sent.single['action'], 'request_hold_review');
        expect(sent.single['payload']['id'], 'deal');
        expect(sent.single['payload']['revision'], 2);
        expect(sent.single['payload']['reason'], 'No response since Friday.');
        expect(find.text(request), findsNothing);
        expect(
          find.text(helper ? 'Request cancellation' : 'Withdraw cancellation'),
          findsOneWidget,
        );
        await tester.drag(find.byType(DealPage), const Offset(0, 600));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('A Skill Hours review was requested'),
          findsOneWidget,
        );
        store.replaceSnapshot({
          ...store.state,
          'deals': [
            {
              ...deal,
              'cancelling': null,
              'status': helper ? 'completed' : 'cancelled',
              'hold_review': helper ? 'settle' : 'release',
            },
          ],
        });
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            helper ? 'paid to the helper' : 'returned to the requester',
          ),
          findsOneWidget,
        );
        expect(find.text(request), findsNothing);
      },
    );
  }
}
