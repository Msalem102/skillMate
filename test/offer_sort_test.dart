import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

RowData offer(String id, String owner, int day, int minutes, int price) => {
  'id': id,
  'owner': owner,
  'title': id,
  'created': '2026-12-0${day}T12:00:00Z',
  'category': 'Design',
  'active': true,
  'minutes': minutes,
  'price': price,
  'modes': price == 0 ? ['hours'] : ['paid', 'hours'],
  'description': '',
  'art': '',
};

List<RowData> examples() => [
  offer('Poster', 'elif', 1, 30, 10000),
  offer('Logo', 'mina', 3, 20, 0),
  offer('Postcard', 'arda', 2, 45, 9500),
];

final reviews = [
  {'target': 'elif', 'score': 5},
  {'target': 'arda', 'score': 3},
  {'target': 'arda', 'score': 5},
];

void main() {
  test(
    'all orders keep unpriced and unrated students last and leave the source intact',
    () {
      final campus = Campus()..state = {'reviews': reviews};
      final offers = examples();
      Iterable<String> ids(OfferSort order) =>
          order.sorted(offers, campus).map((o) => o['id'] as String);

      expect(ids(OfferSort.newest), ['Logo', 'Postcard', 'Poster']);
      expect(ids(OfferSort.rating), ['Poster', 'Postcard', 'Logo']);
      expect(ids(OfferSort.reviews), ['Postcard', 'Poster', 'Logo']);
      expect(ids(OfferSort.shortest), ['Logo', 'Poster', 'Postcard']);
      expect(ids(OfferSort.cheapest), ['Postcard', 'Poster', 'Logo']);
      expect(ids(OfferSort.priciest), ['Poster', 'Postcard', 'Logo']);
      expect(offers.map((o) => o['id']), ['Poster', 'Logo', 'Postcard']);
    },
  );

  test(
    'ties use publication time, then a consistent ID order across refreshes',
    () {
      final offers = [
        offer('a', 'elif', 1, 20, 500),
        offer('b', 'elif', 2, 20, 500),
        offer('c', 'elif', 2, 20, 500),
      ];
      for (final order in OfferSort.values) {
        for (final source in [offers, offers.reversed]) {
          final result = order.sorted(source, Campus());
          expect(result.map((o) => o['id']), ['c', 'b', 'a']);
        }
      }
    },
  );

  testWidgets(
    'Explore sorts filtered and saved results, refreshes and resets',
    (tester) async {
      final fonts = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
      await tester.runAsync(fonts.load);
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      store.state = {
        'me': 'me',
        'profiles': [
          for (final name in ['me', 'elif', 'arda', 'mina'])
            {
              'id': name,
              'name': {
                'me': 'Mohamed Salem',
                'elif': 'Elif Kaya',
                'arda': 'Arda Tunç',
                'mina': 'Mina Yılmaz',
              }[name],
              'department': 'Engineering',
              'year': '2nd year',
              'completed': 0,
              'color': 0,
              'bio': '',
            },
        ],
        'wallet': {'available': 90, 'held': 0},
        'offers': [
          ...examples(),
          offer('My offer', 'me', 5, 5, 1000),
          {...offer('Archived', 'elif', 4, 5, 500), 'active': false},
        ],
        'reviews': reviews,
        'saved': ['Poster', 'Postcard'],
      };
      addTearDown(store.clearSession);
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> sortBy(String label) async {
        await tap(find.byTooltip('Sort offers'));
        await tap(find.widgetWithText(ListTile, label));
      }

      List<String> cards() => tester
          .widgetList<OfferCard>(find.byType(OfferCard))
          .map((card) => card.o['id'] as String)
          .toList();
      await tester.pumpWidget(const SkillMate());
      await tester.pumpAndSettle();
      expect(cards(), ['Logo', 'Postcard', 'Poster']);
      await sortBy('Shortest time');
      expect(
        tester.getSize(find.text('Skills on campus')).height,
        lessThan(32),
      );
      expect(cards().take(2), ['Logo', 'Poster']);
      expect(find.text('Estimated time · 20m'), findsOneWidget);
      await tap(find.byTooltip('Saved offers'));
      await tap(find.byTooltip('Filter students'));
      await tap(find.text('Design'));
      await tap(find.text('Paid'));
      await tester.ensureVisible(find.text('Apply filters'));
      await tester.pumpAndSettle();
      await tap(find.text('Apply filters'));
      await tester.enterText(find.byType(TextField), 'post');
      await tester.pumpAndSettle();
      await sortBy('Lowest price');
      expect(cards(), ['Postcard', 'Poster']);
      store.replaceSnapshot({
        ...store.state,
        'offers': [
          {...examples().first, 'price': 8000},
          ...examples().skip(1),
          offer('Unmatched', 'arda', 5, 20, 100),
        ],
      });
      await tester.pumpAndSettle();
      expect(cards(), ['Poster', 'Postcard']);
      await tap(find.text('Reset'));
      expect(find.text('Newest'), findsOneWidget);
      expect(cards().first, 'Unmatched');
      await sortBy('Top rated');
      expect(cards().first, 'Poster');
      await tap(find.byTooltip('Sort offers'));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Top rated'), findsOneWidget);
      expect(cards().first, 'Poster');
      await tester.enterText(find.byType(TextField), 'post');
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      await tap(find.byTooltip('Filter students'));
      await tester.ensureVisible(find.text('Apply filters'));
      await tester.pumpAndSettle();
      await tap(find.text('Apply filters'));
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('post'), findsOneWidget);
    },
  );
}
