import 'package:flutter/material.dart';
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
    expect(find.text('Learn any skill.'), findsOneWidget);
    expect(find.text('Teach what you know.'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('Swap skills,'), findsOneWidget);
    expect(find.text('grow together.'), findsOneWidget);
    expect(find.text('I can teach guitar'), findsOneWidget);
    expect(find.text('I can teach Spanish'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Mohamed Salem'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('skip logo, swipe between intros and return on a small screen', (
    t,
  ) async {
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(const SkillMate());
    await t.pump(const Duration(milliseconds: 950));
    await t.tapAt(const Offset(160, 270));
    await t.pump();
    expect(find.text('SkillMate'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-280, 0));
    await t.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
    await t.tap(find.text('Back'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Next'), findsOneWidget);
    await t.tap(find.text('Skip'));
    await t.pumpAndSettle();
    expect(find.text('Elif Kaya'), findsOneWidget);
  });

  testWidgets('reduced motion settles without an orbit or a launch delay', (
    t,
  ) async {
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    bool? signIn;
    await t.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Welcome((value) => signIn = value),
        ),
      ),
    );
    expect(find.text('SkillMate'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
    await t.tap(find.text('Get Started'));
    expect(signIn, isFalse);
  });

  testWidgets(
    'confirmations stay on the original screen when navigating quickly',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      store.state = {
        'me': 'student',
        'profiles': [
          {
            'id': 'student',
            'name': 'Test Student',
            'department': 'Engineering',
            'year': '2nd year',
            'bio': '',
            'completed': 0,
          },
        ],
        'wallet': {'available': 90, 'held': 0},
        'offers': [],
      };
      addTearDown(store.clearSession);
      await tester.pumpWidget(const SkillMate());
      await tester.pumpAndSettle();
      for (final label in ['Profile', 'Offer']) {
        toast(tester.element(find.byType(Home)), 'Saved changes');
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
      }
      expect(find.byType(OfferForm), findsOneWidget);
    },
  );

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
