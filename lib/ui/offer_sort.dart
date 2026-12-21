part of '../main.dart';

enum OfferSort {
  newest('Newest', Icons.history_rounded),
  rating('Top rated', Icons.star_outline_rounded),
  reviews('Most reviews', Icons.reviews_outlined),
  shortest('Shortest time', Icons.schedule_rounded),
  cheapest('Lowest price', Icons.arrow_downward_rounded),
  priciest('Highest price', Icons.arrow_upward_rounded);

  const OfferSort(this.label, this.icon);
  final String label;
  final IconData icon;

  List<RowData> sorted(Iterable<RowData> matches, Campus campus) {
    // Compute each student's score once, outside the sort comparisons.
    final scores = <String, num?>{};
    num? rank(RowData offer) {
      final String owner = offer['owner'];
      return switch (this) {
        newest => null,
        rating => scores.putIfAbsent(owner, () => campus.averageRating(owner)),
        reviews => scores.putIfAbsent(
          owner,
          () => campus.reviews(owner).length,
        ),
        shortest => offer['minutes'],
        cheapest || priciest =>
          offer['modes'].contains('paid') && (offer['price'] ?? 0) > 0
              ? offer['price']
              : null,
      };
    }

    final ascending = this == shortest || this == cheapest;
    final results = [
      for (final offer in matches)
        (
          offer: offer,
          rank: rank(offer),
          created:
              DateTime.tryParse(
                offer['created'] ?? '',
              )?.microsecondsSinceEpoch ??
              0,
        ),
    ];
    results.sort((a, b) {
      final x = a.rank, y = b.rank;
      // Unrated students and unpriced offers go last in either direction.
      if (x == null && y != null) return 1;
      if (x != null && y == null) return -1;
      if (x != null && y != null && x != y) {
        return ascending ? x.compareTo(y) : y.compareTo(x);
      }
      final recent = b.created.compareTo(a.created);
      if (recent != 0) return recent;
      return (b.offer['id'] as String).compareTo(a.offer['id']);
    });
    return [for (final result in results) result.offer];
  }
}

class _SortSheet extends StatelessWidget {
  const _SortSheet(this.current);
  final OfferSort current;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: col([
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: title('Sort offers', 20),
        ),
        for (final order in OfferSort.values)
          ListTile(
            leading: Icon(order.icon),
            title: Text(order.label),
            selected: current == order,
            trailing: current == order ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, order),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: sub(
            'Ratings and reviews belong to the student. Price sorting lists paid offers first.',
          ),
        ),
      ]),
    ),
  );
}
