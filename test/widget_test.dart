import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  test('money and time retain units', () {
    expect(duration(90), '1h 30m');
    expect(duration(60), '1h');
    expect(duration(0), '0m');
    expect(money(32525), '₺325.25');
  });
  testWidgets('intro, both onboarding pages and local student picker', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const SkillMate());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Next'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('Get Started'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Mohamed Salem'), findsOneWidget);
  });

  testWidgets('requests receive changes while the tab stays open', (
    tester,
  ) async {
    final loader = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await tester.runAsync(loader.load);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    store.state = {
      'me': 'a',
      'profiles': [
        for (final id in ['a', 'b'])
          {
            'id': id,
            'name': id == 'a' ? 'Mohamed Salem' : 'Elif Kaya',
            'department': 'Engineering',
            'year': '2nd year',
            'completed': 0,
            'color': 0,
            'bio': '',
          },
      ],
      'wallet': {'available': 90, 'held': 0},
      'offers': [],
    };
    addTearDown(() {
      store.state = {};
    });
    await tester.pumpWidget(const SkillMate());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();
    expect(find.text('No active requests'), findsOneWidget);
    store.state['deals'] = [
      {
        'id': 'd',
        'requester': 'a',
        'helper': 'b',
        'terms': {'title': 'Poster & Logo Design', 'mode': 'hours'},
        'agreed': ['a'],
        'finished': [],
        'status': 'pending',
        'updated': '2026-12-13T13:00:00Z',
      },
    ];
    store.state['messages'] = [
      {
        'id': 1,
        'deal': 'd',
        'author': 'b',
        'body': 'Can you meet at the library?',
        'seen': false,
      },
    ];
    store.replaceSnapshot(store.state);
    await tester.pumpAndSettle();
    expect(find.text('Poster & Logo Design'), findsOneWidget);
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('Can you meet at the library?'), findsOneWidget);
  });
}
