import 'store.dart';

/// Each result pairs two specific offers. A student's unrelated listings
/// cannot supply the other half of a swap.
class SwapMatches {
  SwapMatches(Iterable<RowData> offers, String me) {
    final available = offers.where(
      (o) => o['active'] == true && (o['modes'] as List).contains('swap'),
    );
    final mine = [
      for (final offer in available)
        if (offer['owner'] == me) _Skill(offer),
    ];
    if (mine.isEmpty) return;
    hasSwapOffer = true;
    for (final offer in available) {
      if (offer['owner'] == me) continue;
      final peer = _Skill(offer);
      final pairs = [
        for (final own in mine)
          if (own.wants(peer) && peer.wants(own)) own.offer,
      ];
      if (pairs.isNotEmpty) byOffer[offer['id']] = pairs;
    }
  }

  bool hasSwapOffer = false;
  final byOffer = <String, List<RowData>>{};
}

class _Skill {
  _Skill(this.offer)
    : title = _words(offer['title']),
      category = _words(offer['category'] ?? ''),
      requests = (offer['wanted'] as String? ?? '')
          .split(_alternatives)
          .map(_words)
          .where((words) => words.isNotEmpty)
          .toList();

  final RowData offer;
  final Set<String> title, category;
  final List<Set<String>> requests;

  // A broad request like "coding" can use the category. For a specific
  // request like "web design", require the whole phrase's keywords.
  bool wants(_Skill other) => requests.any(
    (wanted) =>
        other.title.containsAll(wanted) ||
        (wanted.length == 1 && other.category.containsAll(wanted)),
  );
}

final _alternatives = RegExp(
  r'[,;،/|\n]+|\bor\b|\bveya\b',
  caseSensitive: false,
);
final _word = RegExp(r'[\p{L}\p{N}]+(?:\+\+|#)?', unicode: true);
const _ignore = {
  'a',
  'an',
  'the',
  'and',
  'for',
  'to',
  'in',
  'with',
  'of',
  'my',
  'i',
  'want',
  'need',
  'would',
  'like',
  'some',
  'looking',
  'please',
  'help',
  'learn',
  'learning',
  'beginner',
  'beginners',
  'basic',
  'basics',
  'tutor',
  'tutoring',
  'lesson',
  'lessons',
  'class',
  'classes',
  'practice',
};
const _aliases = {
  'speaking': 'conversation',
  'programming': 'coding',
  'edit': 'editing',
  'posters': 'poster',
  'logos': 'logo',
  'videos': 'video',
  'photos': 'photo',
  'photography': 'photo',
};

Set<String> _words(String text) {
  final normalized = text
      .replaceAll('İ', 'i')
      .toLowerCase()
      .replaceAll('ı', 'i');
  return {
    for (final match in _word.allMatches(normalized))
      if (!_ignore.contains(match[0])) _aliases[match[0]] ?? match[0]!,
  };
}
