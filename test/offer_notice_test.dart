import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  for (final me in ['requester', 'helper']) {
    testWidgets('$me sees the offer edit and can clear their notice', (
      tester,
    ) async {
      final fonts = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
      await tester.runAsync(fonts.load);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(store.clearSession);
      final deal = <String, dynamic>{
        'id': 'deal',
        'requester': 'requester',
        'helper': 'helper',
        'revision': 1,
        'status': 'pending',
        'agreed': ['requester'],
        'updated': '2026-12-16T10:00:00Z',
        'terms': {
          'title': 'Logo design',
          'mode': 'hours',
          'minutes': 60,
          'effort': 60,
          'description': 'Design a logo for the student club',
          'deadline': 'Friday',
          'place': 'Online',
        },
      };
      store.state = {
        'me': me,
        'profiles': [
          for (final id in ['requester', 'helper'])
            {
              'id': id,
              'name': id == 'requester' ? 'Mohamed Salem' : 'Elif Kaya',
              'department': 'Engineering',
              'year': '2nd year',
              'completed': 0,
              'color': 0,
              'bio': '',
            },
        ],
        'wallet': {'available': 90, 'held': 0},
        'deals': [deal],
      };
      await tester.pumpWidget(const SkillMate());
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unread offer updates'), findsNothing);
      deal['offer_notice'] = {'id': 'edit', 'title': 'Video editing'};
      store.replaceSnapshot(store.state);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Unread offer updates'));
      await tester.pumpAndSettle();
      final owner = me == 'helper' ? 'You' : 'Elif';
      expect(find.text('$owner updated the public offer'), findsOneWidget);
      await tester.tap(find.textContaining('Video editing'));
      await tester.pumpAndSettle();
      expect(find.text('Review the deal'), findsOneWidget);
      expect(find.textContaining('still for “Logo design”'), findsOneWidget);
      final actions = <String>[];
      await http.runWithClient(
        () async {
          await tester.tap(find.text('Mark as read'));
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body);
          actions.add(body['action']);
          if (body['action'] == 'state') {
            return http.Response(
              jsonEncode({
                ...store.state,
                'deals': [
                  {...deal, 'offer_notice': null},
                ],
              }),
              200,
            );
          }
          expect(body['action'], 'read_offer_notice');
          expect(body['payload']['id'], 'edit');
          return http.Response('"edit"', 200);
        }),
      );
      expect(actions, ['read_offer_notice', 'state']);
      expect(store.hasOfferNotices, isFalse);
      expect(find.text('Mark as read'), findsNothing);
      expect(find.text('Logo design'), findsOneWidget);
    });
  }
}
