import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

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
  SupabaseClient? client;
  RowData state = {};
  int? student;
  int tick = 0;
  bool busy = false, offline = false;
  Timer? polling;
  dynamic get me => state['me'];
  bool get ready => state['wallet'] != null;
  bool get hasOfferNotices =>
      rows('deals').any((d) => d['offer_notice'] != null);
  List<RowData> rows(String k) => ((state[k] ?? []) as List).cast<RowData>();
  RowData profile(String id) =>
      rows('profiles').firstWhere((p) => p['id'] == id);
  RowData offer(String id) => rows('offers').firstWhere((p) => p['id'] == id);
  RowData deal(String id) => rows('deals').firstWhere((p) => p['id'] == id);
  RowData peer(RowData d) =>
      profile(d['requester'] == me ? d['helper'] : d['requester']);
  List<RowData> thread(String id) =>
      rows('messages').where((m) => m['deal'] == id).toList();
  bool saved(String id) => (state['saved'] ?? []).contains(id);
  List<RowData> reviews(String id) =>
      rows('reviews').where((r) => r['target'] == id).toList();
  String rating(String id) {
    final r = reviews(id);
    return r.isEmpty
        ? 'New'
        : (r.fold<int>(0, (s, x) => s + (x['score'] as int)) / r.length)
              .toStringAsFixed(1);
  }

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
    offline = false;
    notifyListeners();
  }

  Future<void> refresh({bool silent = false}) async {
    final request = ++tick;
    try {
      final next = await call('state', {});
      if (request != tick) return;
      final changed = offline || jsonEncode(state) != jsonEncode(next);
      if (changed) replaceSnapshot(next);
    } catch (e) {
      if (request == tick) {
        offline = true;
        notifyListeners();
      }
      if (!silent) rethrow;
    }
  }

  Future<void> enter([int? id]) async {
    student = id;
    await refresh();
    if (me == null) return;
    polling?.cancel();
    polling = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!busy && ready) refresh(silent: true);
    });
  }

  Future<void> leave() async {
    if (local) {
      clearSession();
    } else {
      // Gate clears the cached account on the signedOut event.
      await client!.auth.signOut(scope: SignOutScope.local);
    }
  }

  void clearSession() {
    polling?.cancel();
    tick++;
    state = {};
    student = null;
    offline = false;
    notifyListeners();
  }

  Future<String> change(String action, RowData args) async {
    if (busy) throw 'An update is already in progress.';
    busy = true;
    notifyListeners();
    final payload = {...args, 'key': const Uuid().v4()};
    try {
      dynamic result;
      try {
        result = await call(action, payload);
      } on TimeoutException {
        result = await call(action, payload);
      } on http.ClientException {
        result = await call(action, payload);
      }
      await refresh(silent: true);
      return result as String;
    } catch (e) {
      await refresh(silent: true);
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
