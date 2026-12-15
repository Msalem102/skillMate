import 'dart:io';
import 'database.dart';
import 'package:postgres/postgres.dart';

int sequence = 100;
String key() =>
    '20000000-0000-4000-8000-${(++sequence).toString().padLeft(12, '0')}';
Future<dynamic> send(int n, String op, Map args) =>
    rpc(n, op, {'key': key(), ...args});
Future<String> request(int n, int offer, String mode) async =>
    await send(n, 'request', proposal(offer, mode)) as String;
Map proposal(int offer, String mode) => {
  'offer': '10000000-0000-4000-8000-00000000000$offer',
  'mode': mode,
  'description': 'Test project',
  'minutes': 60,
  'effort': 45,
  'give': 'Poster design',
  'price': 30000,
  'deadline': 'Friday',
  'place': 'Online',
  'approve': true,
};
void verify(bool ok, String message) {
  if (!ok) throw StateError(message);
  stdout.writeln('PASS $message');
}

Future<void> rejects(Future<dynamic> call, String reason) async {
  try {
    await call;
  } on ServerException catch (e) {
    verify(e.message.contains(reason), reason);
    return;
  }
  throw StateError('Expected rejection: $reason');
}

Future<int> balance(int n, [String part = 'available']) async =>
    (await rpc(n, 'state', {}))['wallet'][part];
Map ref(String id) => {'id': id, 'revision': 1};
Future<void> main() async {
  try {
    final a = await request(1, 1, 'hours'), b = await request(1, 2, 'hours');
    Future<bool> compete(int n, String id) async {
      try {
        await send(n, 'agree', ref(id));
        return true;
      } on ServerException catch (e) {
        if (!e.message.contains('Not enough')) rethrow;
        return false;
      }
    }

    final results = await Future.wait([compete(2, a), compete(3, b)]);
    verify(
      results.where((v) => v).length == 1 &&
          await balance(1) == 30 &&
          await balance(1, 'held') == 60,
      'two concurrent 60-minute holds against 90',
    );
    final win = results.first ? a : b,
        peer = results.first ? 2 : 3,
        outsider = 5 - peer;
    await rejects(
      send(outsider, 'message', {'id': win, 'body': 'private'}),
      'unavailable',
    );
    final state = await rpc(outsider, 'state', {});
    verify(
      !(state['deals'] as List).any((d) => d['id'] == win),
      'unrelated student cannot see deal',
    );
    await rejects(
      send(1, 'review', {...ref(win), 'score': 5, 'body': 'great'}),
      'no longer',
    );
    await send(1, 'finish', ref(win));
    verify(await balance(peer) == 0, 'one vote cannot settle');
    final last = {...ref(win), 'key': key()};
    await Future.wait([rpc(peer, 'finish', last), rpc(peer, 'finish', last)]);
    verify(
      await balance(peer) == 60 && await balance(1, 'held') == 0,
      'simultaneous duplicate completion pays once',
    );
    await send(1, 'review', {...ref(win), 'score': 5, 'body': 'helpful'});
    await rejects(
      send(1, 'review', {...ref(win), 'score': 4, 'body': ''}),
      'duplicate',
    );
    final next = await request(peer, 3, 'hours');
    await send(4, 'agree', ref(next));
    await send(4, 'finish', ref(next));
    await send(peer, 'finish', ref(next));
    verify(
      await balance(4) == 60 && await balance(peer) == 0,
      'earn and spend with a third person',
    );
    final cancelled = await request(4, 1, 'hours');
    await send(2, 'agree', ref(cancelled));
    await send(4, 'ask_cancel', ref(cancelled));
    await rejects(send(4, 'release', ref(cancelled)), 'no longer');
    await send(2, 'release', ref(cancelled));
    verify(
      await balance(4) == 60 && await balance(4, 'held') == 0,
      'mutual cancellation releases a hold',
    );
    final s = await request(1, 1, 'swap');
    await send(2, 'revise', {
      ...ref(s),
      ...proposal(1, 'swap'),
      'give': 'Book cover',
    });
    await rejects(send(1, 'agree', ref(s)), 'Terms changed');
    for (final (actor, op) in [(1, 'agree'), (1, 'finish'), (2, 'finish')]) {
      await send(actor, op, {'id': s, 'revision': 2});
    }
    final after = await rpc(1, 'state', {});
    verify(
      (after['deals'] as List).firstWhere((d) => d['id'] == s)['status'] ==
              'completed' &&
          await balance(1) == 30,
      'revised swap without wallet impact',
    );
    for (final m in ['free', 'paid']) {
      final t = await request(1, m == 'free' ? 3 : 1, m);
      final h = m == 'free' ? 4 : 2;
      await send(h, 'agree', ref(t));
      await send(1, 'finish', ref(t));
      await send(h, 'finish', ref(t));
    }
    verify(await balance(1) == 30, 'paid and free are ledger neutral');
    final ask = await send(1, 'request', {
      ...proposal(2, 'hours'),
      'approve': false,
      'description': 'Could we work offline?',
    });
    final inbox = await rpc(3, 'state', {});
    verify(
      (inbox['messages'] as List).any(
        (m) => m['deal'] == ask && m['body'] == 'Could we work offline?',
      ),
      'question delivered as a message',
    );
    final operation = key();
    await rpc(3, 'message', {
      'id': ask,
      'body': 'Friday works',
      'key': operation,
    });
    await rejects(
      rpc(3, 'message', {
        'id': ask,
        'body': 'Saturday works',
        'key': operation,
      }),
      'key reused',
    );
    await send(1, 'cancel', ref(ask));
    await rejects(
      send(1, 'message', {'id': ask, 'body': 'Late message'}),
      'closed',
    );
    final o = await send(1, 'offer', {
      'title': 'Guitar 101',
      'description': 'Beginners welcome',
      'category': 'Music',
      'modes': ['hours'],
      'minutes': 60,
      'price': 0,
      'wanted': '',
      'images': ['YQ==YQ==YQ==YQ==YQ=='],
    });
    verify(
      (await rpc(2, 'samples', {'id': o}) as List).length == 1,
      'read sample separately',
    );
    await send(2, 'save', {'id': o, 'value': true});
    verify(
      (await rpc(2, 'state', {}))['saved'].contains(o),
      'bookmark persists',
    );
    await rejects(send(3, 'archive', {'id': o}), 'unavailable');
    await send(1, 'archive', {'id': o});
    await rejects(
      pool.runTx((tx) async {
        await tx.execute('set local role authenticated');
        await tx.execute('select * from sm.wallets');
      }),
      'permission denied',
    );
    // Inject a failure after balance mutation, before the transfer commits.
    final fault = await request(4, 1, 'hours');
    await pool.execute(
      "alter table sm.movements add constraint test_failure check (kind <> 'hold') not valid",
    );
    await rejects(send(2, 'agree', ref(fault)), 'test_failure');
    await pool.execute('alter table sm.movements drop constraint test_failure');
    final snapshot = await rpc(4, 'state', {});
    final pending = (snapshot['deals'] as List).firstWhere(
      (d) => d['id'] == fault,
    );
    verify(
      pending['status'] == 'pending' &&
          pending['agreed'].length == 1 &&
          await balance(4) == 60 &&
          await balance(4, 'held') == 0,
      'forced ledger failure rolls back the debit and second vote',
    );
    final sums = await pool.execute(
      'select sum(available+held)::int from sm.wallets',
    );
    verify(sums.first.first == 90, 'no minutes created or lost');
    // A new personal account has no profile until the user saves the form.
    await pool.runTx((tx) async {
      final id = student(7);
      await tx.execute(
        "insert into auth.users values('$id','alex@example.com',now())",
      );
      await tx.execute('set local role authenticated');
      await tx.execute("select set_config('request.jwt.claim.sub','$id',true)");
      final before = await tx.execute(
        "select public.skillmate('state') = jsonb_build_object('me','$id'::uuid)",
      );
      verify(before.first.first == true, 'new account receives profile setup');
      await tx.execute(
        """select public.skillmate('profile',
          '{"key":"${key()}","name":"Alex","department":"Design","year":"1"}')""",
      );
      final after = await tx.execute(
        "select public.skillmate('state')->'wallet'->>'available'",
      );
      verify(
        after.first.first == '0',
        'saved profile opens with an empty wallet',
      );
    });
    await pool.execute(
      "update auth.users set email='member@example.com' where id='${student(6)}'",
    );
    verify(
      (await rpc(6, 'state', {}))['me'] == student(6),
      'confirmed personal email can access SkillMate',
    );
    await pool.execute(
      "update auth.users set email_confirmed_at=null where id='${student(6)}'",
    );
    await rejects(rpc(6, 'state', {}), 'verified email');
    await rejects(
      send(6, 'profile', {'name': 'Unconfirmed'}),
      'verified email',
    );
    await pool.execute(
      "update auth.users set email_confirmed_at=now(), email=null where id='${student(6)}'",
    );
    await rejects(rpc(6, 'state', {}), 'verified email');
  } finally {
    await pool.close();
  }
}
