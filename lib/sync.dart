part of 'store.dart';

// Cursors refer to immutable keys. The server orders each page by that key.
// The UI sorts the merged results by presentation order instead.
const collections = [
  'profiles',
  'offers',
  'deals',
  'movements',
  'reviews',
  'saved',
  'messages',
];

Object _key(String name, dynamic row) => name == 'saved' ? row : row['id'];

Future<RowData?> readChanges(
  RowData cached,
  Future<dynamic> Function(String, RowData) call,
  bool Function() current,
) async {
  final request = <String, dynamic>{
    'version': 2,
    if (cached['generation'] != null) ...{
      'generation': cached['generation'],
      'since': cached['since'],
    },
  };
  final first = await call('state', request) as RowData;
  if (!current()) return null;
  // A previous server or an account awaiting its first profile.
  if (first['page_size'] == null) return first;
  final incremental =
      first['me'] == cached['me'] &&
      first['generation'] == cached['generation'];
  final result = <String, dynamic>{...first};
  final changes = <String, List<dynamic>>{};
  var page = first;
  while (true) {
    final before = <String, dynamic>{};
    for (final name in collections) {
      final items = page[name] as List?;
      if (items == null || items.isEmpty) continue;
      (changes[name] ??= []).addAll(items);
      // The first sync loads recent messages only. Older history is per chat.
      if (items.length == first['page_size'] &&
          (name != 'messages' || incremental)) {
        before[name] = _key(name, items.last);
      }
    }
    if (before.isEmpty) break;
    page =
        await call('state', {
              'version': 2,
              'generation': first['generation'],
              if (incremental) 'since': cached['since'],
              'before': before,
            })
            as RowData;
    if (!current()) return null;
    if (page['generation'] != first['generation'] ||
        page['me'] != first['me']) {
      throw 'Listings changed during refresh. Please refresh again.';
    }
  }
  for (final deal in changes['deals'] ?? []) {
    if (deal['last_message'] != null) {
      (changes['messages'] ??= []).add(deal['last_message']);
    }
  }
  for (final name in collections) {
    final previous = incremental ? cached[name] as List? : null;
    if (!changes.containsKey(name)) {
      result[name] = previous ?? [];
      continue;
    }
    final merged = {
      for (final row in [...?previous, ...changes[name]!]) _key(name, row): row,
    }.values.toList();
    switch (name) {
      case 'messages':
        merged.sort((a, b) => a['id'].compareTo(b['id']));
      case 'movements':
        merged.sort((a, b) => b['id'].compareTo(a['id']));
      case 'deals':
      case 'reviews':
      case 'offers':
        final field = name == 'deals' ? 'updated' : 'created';
        merged.sort((a, b) => b[field].compareTo(a[field]));
    }
    result[name] = merged;
  }
  return result;
}
