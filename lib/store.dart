import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

part 'sync.dart';
part 'inbox.dart';

typedef RowData = Map<String, dynamic>;
const url = String.fromEnvironment('SUPABASE_URL');
const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
bool get local => store.client == null;
const fixtures = [
  'Mohamed Salem',
  'Elif Kaya',
  'Arda Tunç',
  'Zeynep Akın',
  'Can Demir',
  'Mina Yılmaz',
];
const categories = [
  'Design',
  'Coding',
  'Photo',
  'Languages',
  'Tutoring',
  'Video',
  'Music',
  'Writing',
  'Business',
  'Fitness',
  'Art',
  'Other',
];
const labels = {
  'swap': 'Swap',
  'hours': 'Skill Hours',
  'paid': 'Paid',
  'free': 'Free help',
};
String duration(int n) =>
    n < 60 ? '${n}m' : '${n ~/ 60}h${n % 60 == 0 ? '' : ' ${n % 60}m'}';
String money(int n) => '₺${(n / 100).toStringAsFixed(n % 100 == 0 ? 0 : 2)}';
String firstName(RowData p) => p['name'].toString().split(' ').first;
String humanError(Object e) {
  if (e is PostgrestException) {
    return e.code == 'P0001'
        ? e.message
        : 'Check the details and refresh before trying again.';
  }
  if (e is AuthException &&
      e.message.contains('Error sending confirmation email')) {
    return 'We couldn’t send your confirmation code. Please try again later.';
  }
  // The auth client can put the entire HTTP response in this error.
  if (e is AuthRetryableFetchException) {
    return 'Couldn’t reach the sign-in service. Please try again.';
  }
  if (e is AuthException) return e.message;
  if (e is String) return e;
  return 'Connection interrupted. Check the server and try again.';
}

final store = Campus();

class Campus extends ChangeNotifier {
  final session = ValueNotifier<int>(0);
  SupabaseClient? client;
  RowData state = {};
  int? student;
  int tick = 0;
  bool busy = false, offline = false;
  Timer? polling;
  dynamic get me => state['me'];
  bool get ready => state['wallet'] != null;
  // Share in-flight requests and recently displayed photos across screens.
  final _photos = <String, Future<Uint8List?>>{};
  Future<Uint8List?> profilePhoto(String id) {
    final cached = _photos.remove(id);
    if (cached != null) return _photos[id] = cached;
    if (_photos.length >= 48) _photos.remove(_photos.keys.first);
    return _photos[id] = _loadPhoto(id);
  }

  Future<Uint8List?> _loadPhoto(String id) async {
    final started = session.value;
    try {
      final result = await call('profile_photo', {'id': id});
      if (session.value != started) return null;
      if (result['data'] is String) return base64Decode(result['data']);
    } catch (_) {
      // A missing or temporarily unavailable picture leaves the name visible.
    }
    if (session.value == started) _photos.remove(id);
    return null;
  }

  Iterable<InboxItem> get pendingActions sync* {
    final String? student = me;
    if (student == null) return;
    for (final deal in rows('deals')) {
      final action = actionFor(deal, student);
      if (action != null) yield (deal: deal, action: action);
    }
  }

  bool get hasInboxUpdates => hasOfferNotices || pendingActions.isNotEmpty;
  bool get hasOfferNotices =>
      rows('deals').any((d) => d['offer_notice'] != null);
  List<RowData> rows(String k) => ((state[k] ?? []) as List).cast<RowData>();
  RowData profile(String id) =>
      rows('profiles').firstWhere((p) => p['id'] == id);
  RowData offer(String id) => rows('offers').firstWhere((p) => p['id'] == id);
  RowData? activeOffer(String id) => rows(
    'offers',
  ).where((o) => o['id'] == id && o['active'] == true).firstOrNull;
  RowData deal(String id) => rows('deals').firstWhere((p) => p['id'] == id);
  RowData peer(RowData d) =>
      profile(d['requester'] == me ? d['helper'] : d['requester']);
  List<RowData> thread(String id) =>
      rows('messages').where((m) => m['deal'] == id).toList();
  int unreadCount(RowData deal, [List<RowData>? loaded]) =>
      deal['unread'] ??
      (loaded ?? thread(deal['id']))
          .where((m) => m['author'] != me && !m['seen'])
          .length;
  bool get hasUnread => rows('deals').any((d) => unreadCount(d) > 0);
  bool saved(String id) => (state['saved'] ?? []).contains(id);
  List<RowData> reviews(String id) =>
      rows('reviews').where((r) => r['target'] == id).toList();
  double? averageRating(String id) {
    final r = reviews(id);
    if (r.isEmpty) return null;
    return r.fold<int>(0, (s, x) => s + (x['score'] as int)) / r.length;
  }

  String rating(String id) => averageRating(id)?.toStringAsFixed(1) ?? 'New';

  Future<dynamic> call(String action, RowData payload) async {
    if (!local) {
      return await client!
          .rpc('skillmate', params: {'action': action, 'payload': payload})
          .timeout(const Duration(seconds: 15));
    }
    final endpoint = kIsWeb
        ? Uri.base.resolve('/rpc')
        : Uri.parse(
            const String.fromEnvironment(
              'DEMO_RPC',
              defaultValue: 'http://127.0.0.1:8787/rpc',
            ),
          );
    final response = await http
        .post(
          endpoint,
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'action': action,
            'student': student,
            'payload': payload,
          }),
        )
        .timeout(const Duration(seconds: 12));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200) throw data['error'] as String;
    return data;
  }

  void replaceSnapshot(RowData next) {
    state = next;
    if (_photos.isNotEmpty) {
      final current = rows('profiles').map((p) => p['photo_id']).toSet();
      _photos.removeWhere((id, _) => !current.contains(id));
    }
    offline = false;
    notifyListeners();
  }

  bool restricted = false;
  bool refreshing = false;
  final _oldest = <String, int>{};
  bool hasOlder(String deal) =>
      state['page_size'] != null && _oldest[deal] != 0;

  Future<void> older(String id) async {
    final cache = state['generation'];
    final account = me;
    final before = _oldest[id] ?? thread(id).firstOrNull?['id'];
    final page = await call('thread', {'id': id, 'before': before}) as List;
    if (account != me || state['generation'] != cache) return;
    _oldest[id] = page.length < state['page_size'] ? 0 : page.last['id'];
    final merged = {
      for (final m in [...page, ...rows('messages')]) m['id']: m,
    }.values.toList()..sort((a, b) => a['id'].compareTo(b['id']));
    // Keep older messages if a simultaneous poll is merging into this cache.
    state['messages'] = merged;
    notifyListeners();
  }

  Future<void> refresh({bool silent = false}) async {
    final request = ++tick;
    try {
      refreshing = true;
      final next = await readChanges(state, call, () => request == tick);
      if (request != tick || next == null) return;
      if (next['generation'] != state['generation']) _oldest.clear();
      if (next['page_size'] != null) {
        final changed =
            offline ||
            next['generation'] != state['generation'] ||
            !mapEquals(next['wallet'] as Map?, state['wallet'] as Map?) ||
            collections.any((name) => !identical(next[name], state[name]));
        state = next;
        if (changed) replaceSnapshot(next);
      } else if (offline || jsonEncode(state) != jsonEncode(next)) {
        replaceSnapshot(next);
      }
    } catch (e) {
      if (request == tick &&
          humanError(e) == 'This account is suspended or closed.') {
        clearSession(blocked: true);
        return;
      }
      if (request == tick) {
        offline = true;
        notifyListeners();
      }
      if (!silent) rethrow;
    } finally {
      if (request == tick) refreshing = false;
    }
  }

  Future<void> enter([int? id]) async {
    student = id;
    await refresh();
    if (me == null) return;
    polling?.cancel();
    polling = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!busy && !refreshing && ready) refresh(silent: true);
    });
  }

  Future<void> leave() async {
    if (local) {
      clearSession();
    } else {
      // Gate clears the cached account on the signedOut event.
      await client!.auth.signOut(scope: SignOutScope.local);
      if (restricted) clearSession();
    }
  }

  void clearSession({bool blocked = false}) {
    restricted = blocked;
    polling?.cancel();
    tick++;
    _oldest.clear();
    _photos.clear();
    refreshing = false;
    state = {};
    student = null;
    offline = false;
    busy = false;
    session.value++;
    notifyListeners();
  }

  Future<String> change(String action, RowData args) async {
    if (busy) throw 'An update is already in progress.';
    final started = session.value;
    void checkSession() {
      if (session.value != started) throw 'Your session has ended.';
    }

    busy = true;
    notifyListeners();
    final payload = {...args, 'key': const Uuid().v4()};
    try {
      dynamic result;
      try {
        result = await call(action, payload);
      } on TimeoutException {
        checkSession();
        result = await call(action, payload);
      } on http.ClientException {
        checkSession();
        result = await call(action, payload);
      }
      checkSession();
      await refresh(silent: true);
      checkSession();
      return result as String;
    } catch (e) {
      if (session.value == started) await refresh(silent: true);
      rethrow;
    } finally {
      if (session.value == started) {
        busy = false;
        notifyListeners();
      }
    }
  }
}
