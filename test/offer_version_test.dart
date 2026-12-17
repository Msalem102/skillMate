import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  for (final action in ['offer', 'archive', 'restore']) {
    testWidgets('$action uses the offer version the owner reviewed', (
      tester,
    ) async {
      final fonts = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
      await tester.runAsync(fonts.load);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(store.clearSession);
      final offer = <String, dynamic>{
        'id': 'listing',
        'owner': 'me',
        'active': action != 'restore',
        'revision': 4,
        'title': 'Logo design',
        'description': 'Student club logos',
        'category': 'Design',
        'modes': ['hours'],
        'minutes': 60,
        'price': 0,
        'wanted': '',
        'samples': 0,
      };
      store.state = {
        'me': 'me',
        'profiles': [
          {
            'id': 'me',
            'name': 'Mohamed Salem',
            'color': 0,
            'bio': '',
            'department': 'Engineering',
            'year': '2nd year',
            'completed': 0,
          },
        ],
        'offers': [offer],
        'wallet': {'available': 90, 'held': 0},
      };
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const SkillMate());
      await tester.pumpAndSettle();
      await tap('Profile');
      final sent = <Map>[];
      await http.runWithClient(
        () async {
          if (action == 'restore') {
            expect(find.text('Edit'), findsNothing);
            await tap('Restore');
            await tap('Back');
            expect(find.text('Archived skills'), findsOneWidget);
            expect(sent, isEmpty);
            await tap('Restore');
          } else {
            await tap('Edit');
            await tester.drag(find.byType(OfferForm), const Offset(0, -1200));
            await tester.pumpAndSettle();
            if (action == 'archive') await tap('Archive skill');
            // A background refresh must never silently upgrade the open form.
            store.replaceSnapshot({
              ...store.state,
              'offers': [
                {...offer, 'revision': 5, 'title': 'Newer title'},
              ],
            });
            await tester.pumpAndSettle();
          }
          await tap(switch (action) {
            'restore' => 'Publish again',
            'archive' => 'Archive',
            _ => 'Save changes',
          });
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body);
          if (body['action'] == 'state') {
            return http.Response(
              jsonEncode({
                ...store.state,
                if (action == 'restore')
                  'offers': [
                    {...offer, 'active': true, 'revision': 5},
                  ],
              }),
              200,
            );
          }
          sent.add(body);
          if (action == 'restore') return http.Response('"listing"', 200);
          return http.Response('{"error":"Offer changed. Reopen it."}', 400);
        }),
      );
      expect(sent.single['action'], action);
      expect(sent.single['payload']['id'], 'listing');
      expect(sent.single['payload']['revision'], 4);
      if (action == 'restore') {
        expect(sent.single['payload'].containsKey('images'), isFalse);
        expect(find.text('Archived skills'), findsNothing);
        expect(find.text('Edit'), findsOneWidget);
      } else {
        expect(find.text('Offer changed. Reopen it.'), findsOneWidget);
        expect(store.offer('listing')['title'], 'Newer title');
      }
    });
  }
}
