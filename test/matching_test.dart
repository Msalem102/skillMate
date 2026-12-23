import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/matching.dart';
import 'package:skillmate/store.dart';

RowData listing(String id, String owner, String title, String wanted) => {
  'id': id,
  'owner': owner,
  'title': title,
  'wanted': wanted,
  'modes': ['paid', 'swap'],
  'price': 12000,
  'minutes': owner == 'me' ? 45 : 75,
  'art': '',
  'category': owner == 'me' ? 'Video' : 'Design',
  'description': 'A sample offer',
  'active': true,
  'revision': 1,
  'samples': 0,
};

final video = listing(
  'v',
  'me',
  'Video Editing (Reels)',
  'Poster design, Photography',
);
final design = listing(
  'd',
  'elif',
  'Poster & Logo Design',
  'Video editing, English speaking',
);

void main() {
  test(
    'the same two listings match in both directions, including multiple wishes',
    () {
      final offers = [video, design];
      expect(SwapMatches(offers, 'me').byOffer, {
        'd': [video],
      });
      expect(SwapMatches(offers, 'elif').byOffer, {
        'v': [design],
      });
      final other = listing('e', 'me', 'English conversation', 'Logo design');
      expect(SwapMatches([...offers, other], 'me').byOffer, {
        'd': [video, other],
      });
    },
  );

  test(
    'one-way, self, archived, non-swap and unrelated offers never make a pair',
    () {
      for (final changes in <RowData>[
        {'owner': 'me'},
        {'active': false},
        {
          'modes': ['paid', 'hours'],
        },
        {'wanted': 'Photo editing'},
        {'wanted': 'Help with lessons'},
        {'wanted': ''},
        {'title': 'Web design'},
        {'title': 'Posters for sale'},
      ]) {
        expect(
          SwapMatches([
            video,
            {...design, ...changes},
          ], 'me').byOffer,
          isEmpty,
          reason: '$changes',
        );
      }
      final unrelated = listing('e', 'me', 'Piano', 'Poster design');
      expect(
        SwapMatches([
          {...video, 'wanted': 'Swimming'},
          unrelated,
          design,
        ], 'me').byOffer,
        isEmpty,
      );
      expect(
        SwapMatches([
          {...video, 'active': false},
          design,
        ], 'me').byOffer,
        isEmpty,
      );
      expect(
        SwapMatches([
          {
            ...video,
            'modes': ['hours'],
          },
          design,
        ], 'me').hasSwapOffer,
        isFalse,
      );
    },
  );

  test(
    'keywords respect word boundaries, technical names and non-English text',
    () {
      bool matches(String title, String request) => SwapMatches([
        {...video, 'title': title, 'category': 'Coding'},
        {...design, 'wanted': request},
      ], 'me').byOffer.isNotEmpty;
      expect(matches('JavaScript', 'Java'), isFalse);
      expect(matches('C++ tutoring', 'C#'), isFalse);
      expect(matches('C++ tutoring', 'C++'), isTrue);
      expect(matches('Python for Beginners', 'Coding'), isTrue);
      expect(
        matches('Python for Beginners', 'I need help with Python'),
        isTrue,
      );
      expect(matches('İngilizce', 'matematik veya ingilizce'), isTrue);
      expect(matches('تصميم شعار', 'تصميم شعار'), isTrue);
    },
  );

  Future<void> open(WidgetTester t, List<RowData> offers) async {
    final fonts = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await t.runAsync(fonts.load);
    t.view.physicalSize = const Size(320, 740);
    t.view.devicePixelRatio = 1;
    store.state = {
      'me': 'me',
      'profiles': [
        for (final (id, name) in [
          ('me', 'Mohamed Salem'),
          ('elif', 'Elif Kaya'),
        ])
          {
            'id': id,
            'name': name,
            'year': '2',
            'department': 'Engineering',
            'color': 0,
            'bio': '',
            'completed': 0,
          },
      ],
      'wallet': {'available': 90, 'held': 0},
      'offers': offers,
    };
    addTearDown(store.clearSession);
    await t.pumpWidget(const SkillMate());
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    if (target.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        target,
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets('featured swap opens an editable draft with the right listing', (
    t,
  ) async {
    await open(t, [video, design]);
    await tap(t, find.text('All skills'));
    expect(find.text('View swap'), findsNothing);
    expect(find.text('New on campus'), findsOneWidget);
    await tap(t, find.text('For you'));
    await tap(t, find.text('View swap'));
    await tap(t, find.text('Propose swap'));
    final draft = t.widget<Proposal>(find.byType(Proposal));
    expect(draft.initial, 'swap');
    expect(draft.swapOffer, video);
    expect(draft.offer, design);
    expect(store.rows('deals'), isEmpty);
  });

  testWidgets(
    'when multiple skills fit, the student chooses which to propose',
    (t) async {
      final other = listing('e', 'me', 'English conversation', 'Logo design');
      await open(t, [video, design, other]);
      await tap(t, find.text('Choose a skill'));
      expect(find.text('Propose swap'), findsNWidgets(2));
      await tap(t, find.text('Propose swap').last);
      expect(t.widget<Proposal>(find.byType(Proposal)).swapOffer, other);
    },
  );

  testWidgets('Matches filters, reflects refreshed listings and resets', (
    t,
  ) async {
    await open(t, [video, design]);
    await tap(t, find.text('Matches (1)'));
    expect(find.text('Elif Kaya'), findsOneWidget);
    expect(find.text('You offer · 45m'), findsOneWidget);
    await tap(t, find.byTooltip('Saved offers'));
    expect(find.text('No matches with these filters'), findsOneWidget);
    store.replaceSnapshot({
      ...store.state,
      'saved': ['d'],
    });
    await t.pumpAndSettle();
    expect(find.text('Elif Kaya'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'unrelated');
    await t.pumpAndSettle();
    expect(find.text('No matches with these filters'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    store.replaceSnapshot({
      ...store.state,
      'offers': [
        video,
        {...design, 'active': false},
      ],
    });
    await t.pumpAndSettle();
    expect(find.text('No mutual matches yet'), findsOneWidget);
    await tap(t, find.text('Reset'));
    expect(find.text('Skills on campus'), findsOneWidget);
  });

  testWidgets(
    'a swap draft suggests the matching skill and effort, then rejects stale offers',
    (t) async {
      await open(t, [video, design]);
      await tap(t, find.text('Matches (1)'));
      await tap(t, find.text('Propose swap'));
      expect(find.text('Request from Elif'), findsOneWidget);
      expect(store.rows('deals'), isEmpty);
      await t.scrollUntilVisible(
        find.text('45'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.widgetWithText(TextField, 'Video Editing (Reels)'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, '45'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('75'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.widgetWithText(TextField, '75'), findsOneWidget);
      store.replaceSnapshot({
        ...store.state,
        'offers': [
          {...video, 'revision': 2},
          design,
        ],
      });
      await t.pumpAndSettle();
      expect(find.text('Your offer has changed.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );

  testWidgets('students without a swap can start one from Matches', (t) async {
    await open(t, [design]);
    await tap(t, find.text('Matches'));
    await tap(t, find.text('Offer a skill'));
    expect(find.byType(OfferForm), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
