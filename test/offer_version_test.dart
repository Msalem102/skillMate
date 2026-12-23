import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

Future<RowData> openProfile(WidgetTester tester, {required bool active}) async {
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
    'active': active,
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
  await tester.pumpWidget(const SkillMate());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  return offer;
}

void main() {
  for (final source in ['published', 'archived', 'editor']) {
    testWidgets('confirm or cancel deletion from the $source skill', (
      tester,
    ) async {
      await openProfile(tester, active: source != 'archived');
      if (source == 'editor') {
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(OfferForm), const Offset(0, -1200));
        await tester.pumpAndSettle();
      }
      final button = source == 'editor'
          ? find.text('Delete skill')
          : find.byTooltip('Delete skill');
      final sent = <Map>[];
      await http.runWithClient(
        () async {
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.textContaining('“Logo design”'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(sent, isEmpty);
          await tester.tap(button);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Delete permanently'));
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body);
          if (body['action'] == 'state') {
            return http.Response(
              jsonEncode({...store.state, 'offers': []}),
              200,
            );
          }
          sent.add(body);
          return http.Response('"listing"', 200);
        }),
      );
      expect(sent.single['action'], 'delete_offer');
      expect(sent.single['payload']['id'], 'listing');
      expect(sent.single['payload']['revision'], 4);
      expect(find.text('Logo design'), findsNothing);
      expect(find.text('My skills'), findsOneWidget);
      expect(find.text('Skill deleted.'), findsOneWidget);
    });
  }

  testWidgets('a skill with requests only offers archiving', (tester) async {
    await openProfile(tester, active: true);
    store.state['deals'] = [
      {'offer': 'listing', 'status': 'cancelled', 'unread': 0},
    ];
    await tester.tap(find.byTooltip('Delete skill'));
    await tester.pumpAndSettle();
    expect(find.text('This skill has request history'), findsOneWidget);
    expect(find.text('Archive skill'), findsOneWidget);
    expect(find.text('Delete permanently'), findsNothing);
  });

  for (final action in ['offer', 'archive', 'restore']) {
    testWidgets('$action uses the offer version the owner reviewed', (
      tester,
    ) async {
      final offer = await openProfile(tester, active: action != 'restore');
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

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
