import 'dart:io';
import 'database.dart';
import 'package:postgres/postgres.dart';

const tinyPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
const secondPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=';

int sequence = 100;
String key() =>
    '20000000-0000-4000-8000-${(++sequence).toString().padLeft(12, '0')}';
Future<dynamic> send(int n, String op, Map args) =>
    rpc(n, op, {'key': key(), ...args});
Future<String> request(int n, int offer, String mode) async =>
    await send(n, 'request', await proposal(n, offer, mode)) as String;

Future<Map> demoOffer(int n, int offer) async {
  final id = '10000000-0000-4000-8000-00000000000$offer';
  final state = await rpc(n, 'state', {});
  return (state['offers'] as List).singleWhere((o) => o['id'] == id);
}

// Simulate opening the editor again for an intentional, current change.
Future<void> editDemoOffer(int n, int offer, Map changes) async {
  final current = await demoOffer(n, offer);
  await send(n, 'offer', {
    ...current,
    ...changes,
    'revision': current['revision'],
  });
}

Future<Map> proposal(int n, int offer, String mode) async {
  final reviewed = await demoOffer(n, offer);
  return {
    'offer': reviewed['id'],
    'title': reviewed['title'],
    'mode': mode,
    'description': 'Test project',
    'minutes': 60,
    'effort': 45,
    'give': 'Poster design',
    'price': 30000,
    'deadline_at': '2099-04-24T13:00:00.000Z',
    'place': 'Online',
    'approve': true,
  };
}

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

Future<void> checkRenamedOffer() async {
  // Student 5 owns demo offer 4. Keep the draft while the owner renames it.
  final offer = await demoOffer(5, 4);
  await editDemoOffer(5, 4, {'title': 'Logo design'});
  final draft = await proposal(1, 4, 'hours');
  await editDemoOffer(5, 4, {'title': 'Video editing'});

  Future<Object?> snapshot() async => (await pool.execute('''
    select jsonb_build_array(
      (select jsonb_object_agg(id, agreed) from sm.deals),
      (select jsonb_object_agg(owner, to_jsonb(w)) from sm.wallets w),
      (select count(*) from sm.movements)
    )::text
  ''')).single.single;
  final before = await snapshot();
  const error =
      'Offer title changed. Refresh and review the offer before approving.';
  await rejects(send(1, 'request', draft), error);
  await rejects(send(1, 'request', {...draft}..remove('title')), error);
  verify(
    await snapshot() == before,
    'rejected requests leave deals, approvals, wallets and movements unchanged',
  );

  Future<Map> deal(String id) async {
    final state = await rpc(1, 'state', {});
    return (state['deals'] as List).singleWhere((d) => d['id'] == id);
  }

  final fresh = await proposal(1, 4, 'hours');
  final id = await send(1, 'request', fresh) as String;
  final pending = await deal(id);
  verify(
    pending['terms']['title'] == 'Video editing' &&
        pending['status'] == 'pending' &&
        pending['agreed'].single == student(1) &&
        await balance(1) == 90 &&
        await balance(1, 'held') == 0,
    'only the requester has approved the updated title and no minutes are held',
  );
  await send(5, 'agree', ref(id));
  final active = await deal(id);
  verify(
    active['status'] == 'active' &&
        active['agreed'].length == 2 &&
        active['agreed'].contains(student(5)) &&
        await balance(1) == 30 &&
        await balance(1, 'held') == 60,
    'both approvals reserve exactly 60 minutes',
  );
  await send(1, 'ask_cancel', ref(id));
  await send(5, 'release', await cancellationRef(5, id));

  final ask = await send(1, 'request', {...draft, 'approve': false}) as String;
  final question = await deal(ask);
  verify(
    question['agreed'].isEmpty && question['terms']['title'] == 'Video editing',
    'a question uses the current offer title without approving it',
  );
  await editDemoOffer(5, 4, {'title': offer['title']});
  await send(1, 'revise', {...fresh, ...ref(ask)});
  final revised = await deal(ask);
  verify(
    revised['revision'] == 2 && revised['terms']['title'] == 'Video editing',
    'revising an existing deal keeps its title after another rename',
  );
}

Future<void> checkRemovedMethod() async {
  final original = await demoOffer(2, 1);
  final hours = await proposal(1, 1, 'hours');
  final id = await send(1, 'request', hours) as String;
  final other = await request(1, 1, 'hours');
  await editDemoOffer(2, 1, {
    'modes': ['swap', 'paid'],
  });

  // The helper proposes Monday. The requester's Friday approval must expire.
  const revisedDeadline = '2099-04-27T15:30:00.000Z';
  await send(2, 'revise', {
    ...hours,
    ...ref(id),
    'deadline_at': revisedDeadline,
  });
  Future<Map> deal(String id) async {
    final state = await rpc(1, 'state', {});
    return (state['deals'] as List).singleWhere((d) => d['id'] == id);
  }

  final revised = await deal(id);
  verify(
    revised['revision'] == 2 &&
        revised['status'] == 'pending' &&
        revised['terms']['mode'] == 'hours' &&
        DateTime.parse(
              revised['terms']['deadline_at'],
            ).toUtc().toIso8601String() ==
            revisedDeadline &&
        revised['agreed'].single == student(2) &&
        await balance(1, 'held') == 0,
    'a deadline edit keeps removed Skill Hours and needs fresh approval',
  );
  const unavailable = 'This method is unavailable.';
  await rejects(send(1, 'request', hours), unavailable);
  await send(1, 'revise', {...hours, ...ref(other), 'mode': 'paid'});
  await rejects(
    send(1, 'revise', {...hours, 'id': other, 'revision': 2}),
    unavailable,
  );
  final switched = await deal(other);
  verify(
    switched['revision'] == 2 && switched['terms']['mode'] == 'paid',
    'switching to a listed method works but switching back to a removed one fails',
  );
  final monday = {'id': id, 'revision': 2};
  await send(1, 'agree', monday);
  verify(
    (await deal(id))['status'] == 'active' &&
        await balance(1) == 30 &&
        await balance(1, 'held') == 60,
    'approving the revised deadline reserves exactly 60 minutes',
  );
  await send(1, 'ask_cancel', monday);
  await send(2, 'release', await cancellationRef(2, id));
  await send(1, 'cancel', {'id': other, 'revision': 2});
  await editDemoOffer(2, 1, {'modes': original['modes']});
}

Future<void> main() async {
  try {
    await checkRemovedMethod();
    await checkOfferVersions();
    await checkRenamedOffer();
    await checkOfferNotices();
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
    final linkedOffer = await demoOffer(peer, peer - 1);
    final linkedVersion = {
      'id': linkedOffer['id'],
      'revision': linkedOffer['revision'],
    };
    await rejects(send(peer, 'delete_offer', linkedVersion), 'request history');
    verify(await balance(1, 'held') == 60, 'deletion cannot disrupt a hold');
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
    await rejects(send(peer, 'delete_offer', linkedVersion), 'request history');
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
    await checkCancellationReplies();
    final s = await request(1, 1, 'swap');
    await send(2, 'revise', {
      ...ref(s),
      ...await proposal(2, 1, 'swap'),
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
      ...await proposal(1, 2, 'hours'),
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
      'images': [tinyPng],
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
    final archive = {'id': o, 'revision': 1};
    await rejects(send(3, 'archive', archive), 'unavailable');
    await send(1, 'archive', archive);
    await rejects(send(1, 'delete_offer', archive), 'Offer changed');
    final ownerState = await rpc(1, 'state', {'version': 2});
    await send(1, 'delete_offer', {'id': o, 'revision': 2});
    final refreshed = await rpc(1, 'state', {
      'version': 2,
      'generation': ownerState['generation'],
      'since': ownerState['since'],
    });
    verify(
      refreshed['generation'] != ownerState['generation'] &&
          !(refreshed['offers'] as List).any((row) => row['id'] == o),
      'deleting an archived skill refreshes the owner’s private list',
    );
    await rejects(send(1, 'restore', {'id': o, 'revision': 2}), 'unavailable');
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
    await checkHoldReviews();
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

Future<void> checkOfferNotices() async {
  final original = await demoOffer(6, 5);
  final offer = {'title': 'Logo design', 'images': []};
  await editDemoOffer(6, 5, offer);
  final id = await request(1, 5, 'hours');
  Future<Map?> deal(int n) async {
    final state = await rpc(n, 'state', {});
    return (state['deals'] as List?)?.where((d) => d['id'] == id).firstOrNull;
  }

  Future<dynamic> notice(int n) async => (await deal(n))?['offer_notice'];
  await editDemoOffer(6, 5, offer);
  verify(
    await notice(1) == null && await notice(6) == null,
    'saving identical offer details sends no notices',
  );
  final withSample = {
    ...offer,
    'images': [tinyPng],
  };
  await editDemoOffer(6, 5, withSample);
  final sampleNotice = await notice(1);
  await editDemoOffer(6, 5, withSample);
  verify(
    sampleNotice['title'] == 'Logo design' &&
        (await notice(1))['id'] == sampleNotice['id'],
    'a sample change sends one notice even if saved again',
  );

  final renamed = {...offer, 'title': 'Video editing', 'minutes': 90};
  await editDemoOffer(6, 5, renamed);
  final requester = await notice(1), helper = await notice(6);
  final pending = (await deal(1))!;
  verify(
    requester['title'] == 'Video editing' &&
        helper['title'] == 'Video editing' &&
        requester['id'] != helper['id'] &&
        await deal(3) == null,
    'only the two participants get independent offer notices',
  );
  verify(
    pending['status'] == 'pending' &&
        pending['revision'] == 1 &&
        pending['terms']['title'] == 'Logo design' &&
        pending['terms']['minutes'] == 60 &&
        pending['agreed'].single == student(1) &&
        await balance(1) == 90 &&
        await balance(1, 'held') == 0,
    'editing a listing preserves the pending terms, vote and wallet',
  );
  await send(3, 'read_offer_notice', {'id': requester['id']});
  await send(6, 'read_offer_notice', {'id': helper['id']});
  verify(
    await notice(6) == null && (await notice(1))['id'] == requester['id'],
    'only the recipient can clear their own notice',
  );

  await editDemoOffer(6, 5, {'description': 'A new description'});
  await send(1, 'read_offer_notice', {'id': requester['id']});
  final latest = await notice(1);
  verify(
    latest['id'] != requester['id'] && await notice(6) != null,
    'a delayed read cannot clear a newer edit even with the same title',
  );
  await send(6, 'agree', ref(id));
  await editDemoOffer(6, 5, original);
  final active = (await deal(1))!;
  verify(
    active['status'] == 'active' &&
        active['terms']['title'] == 'Logo design' &&
        await balance(1, 'held') == 60 &&
        (await notice(1))['id'] == latest['id'],
    'original request can activate for 60 minutes and later edits skip active deals',
  );
  await send(1, 'ask_cancel', ref(id));
  await send(6, 'release', await cancellationRef(6, id));
}

Future<Map> cancellationRef(int n, String id) async {
  final state = await rpc(n, 'state', {});
  final deal = (state['deals'] as List).singleWhere((d) => d['id'] == id);
  return {
    'id': id,
    'revision': deal['revision'],
    'cancellation_id': deal['cancellation_id'],
  };
}

Future<void> checkCancellationReplies() async {
  final id = await request(4, 1, 'hours');
  await send(2, 'agree', ref(id));
  await send(2, 'ask_cancel', ref(id));
  await send(4, 'keep', await cancellationRef(4, id));
  verify(
    (await cancellationRef(2, id))['cancellation_id'] == null &&
        await balance(4, 'held') == 60,
    'declining the current cancellation clears it without releasing the hold',
  );
  await send(4, 'ask_cancel', ref(id));
  final first = await cancellationRef(2, id);
  await send(4, 'keep', await cancellationRef(4, id));
  await send(4, 'ask_cancel', ref(id));
  final second = await cancellationRef(2, id);

  // Delay the first acceptance until after the second request.
  const changed = 'Cancellation request changed';
  await rejects(send(2, 'release', first), changed);
  await rejects(send(2, 'keep', first), changed);
  await rejects(send(4, 'keep', first), changed);
  await rejects(send(2, 'release', ref(id)), changed);
  await rejects(send(4, 'keep', ref(id)), changed);
  await rejects(send(4, 'release', second), 'no longer');

  final state = await rpc(4, 'state', {});
  final active = (state['deals'] as List).singleWhere((d) => d['id'] == id);
  verify(
    first['cancellation_id'] != null &&
        second['cancellation_id'] != null &&
        first['cancellation_id'] != second['cancellation_id'] &&
        first['revision'] == second['revision'] &&
        active['status'] == 'active' &&
        active['cancelling'] == student(4) &&
        active['cancellation_id'] == second['cancellation_id'] &&
        state['wallet']['available'] == 0 &&
        state['wallet']['held'] == 60,
    'old replies leave the second cancellation and its 60-minute hold intact',
  );

  final accept = {...second, 'key': key()};
  await Future.wait([rpc(2, 'release', accept), rpc(2, 'release', accept)]);
  await rejects(send(2, 'release', second), 'no longer');
  final after = await rpc(4, 'state', {});
  final cancelled = (after['deals'] as List).singleWhere((d) => d['id'] == id);
  final releases = (after['movements'] as List).where(
    (m) => m['deal'] == id && m['kind'] == 'release',
  );
  verify(
    cancelled['status'] == 'cancelled' &&
        cancelled['cancelling'] == null &&
        cancelled['cancellation_id'] == null &&
        after['wallet']['available'] == 60 &&
        after['wallet']['held'] == 0 &&
        releases.single['minutes'] == 60,
    'accepting the current cancellation twice returns 60 minutes exactly once',
  );
}

Future<void> checkOfferVersions() async {
  const sample = tinyPng;
  const replacement = secondPng;
  final id = await send(1, 'offer', {
    'title': 'Logo design',
    'description': 'Student club logos',
    'category': 'Design',
    'modes': ['hours'],
    'minutes': 60,
    'price': 0,
    'wanted': '',
    'images': [sample],
  });
  Future<Map> read() async {
    final state = await rpc(1, 'state', {});
    return (state['offers'] as List).singleWhere((o) => o['id'] == id);
  }

  Future<bool> visible() async {
    final state = await rpc(2, 'state', {});
    return (state['offers'] as List).any((o) => o['id'] == id);
  }

  Future<List> images(int n) async => await rpc(n, 'samples', {'id': id});
  Map version(Map o) => {'id': id, 'revision': o['revision']};
  final first = await read();
  final oldSave = {...first, 'title': 'Old draft', 'images': []};
  await send(1, 'archive', version(first));
  await rejects(send(1, 'offer', oldSave), 'archived');
  final archived = await read();
  await rejects(
    send(1, 'offer', {...oldSave, ...version(archived)}),
    'archived',
  );
  verify(
    first['revision'] == 1 &&
        archived['revision'] == 2 &&
        !archived['active'] &&
        archived['title'] == 'Logo design' &&
        !await visible() &&
        (await images(2)).isEmpty &&
        (await images(1)).single == sample,
    'an old save after archive cannot republish the listing or clear its gallery',
  );

  const changed = 'Offer changed';
  await rejects(send(2, 'restore', version(archived)), 'unavailable');
  await rejects(send(1, 'restore', version(first)), changed);
  await send(1, 'restore', version(archived));
  final current = await read();
  verify(
    current['revision'] == 3 &&
        await visible() &&
        (await images(2)).single == sample,
    'explicit owner restore republishes the saved offer and its original sample',
  );
  await rejects(send(1, 'offer', oldSave), changed);
  await rejects(send(1, 'offer', {...current}..remove('revision')), changed);
  await rejects(send(1, 'archive', {'id': id}), changed);
  await rejects(send(2, 'offer', current), 'unavailable');

  final otherEditor = await read();
  final edit = {
    ...current,
    'title': 'Club logo',
    'images': [replacement],
    'key': key(),
  };
  await rpc(1, 'offer', edit);
  await rpc(1, 'offer', edit);
  await rejects(send(1, 'offer', {...otherEditor, 'images': []}), changed);
  await rejects(send(1, 'archive', version(otherEditor)), changed);
  final saved = await read();
  verify(
    saved['revision'] == 4 &&
        saved['title'] == 'Club logo' &&
        await visible() &&
        (await images(2)).single == replacement,
    'current edit succeeds once and stale edits and archives preserve the new title and gallery',
  );

  await send(1, 'offer', {...saved, 'images': []});
  await rejects(send(1, 'offer', saved), changed);
  final cleared = await read();
  verify(
    cleared['revision'] == 5 && (await images(1)).isEmpty,
    'a gallery-only edit advances the offer version',
  );
  Future<String?> compete(String title, String image) async {
    try {
      await send(1, 'offer', {
        ...cleared,
        'title': title,
        'images': [image],
      });
      return title;
    } on ServerException catch (e) {
      if (!e.message.contains(changed)) rethrow;
      return null;
    }
  }

  final results = await Future.wait([
    compete('Logo A', sample),
    compete('Logo B', replacement),
  ]);
  final winner = results.whereType<String>().single;
  final latest = await read();
  verify(
    latest['revision'] == 6 &&
        latest['title'] == winner &&
        (await images(1)).single == (winner == 'Logo A' ? sample : replacement),
    'concurrent edits keep exactly one matching title and gallery',
  );
  await send(2, 'save', {'id': id, 'value': true});
  await rejects(send(2, 'delete_offer', version(latest)), 'unavailable');
  await rejects(send(1, 'delete_offer', version(cleared)), changed);
  await rejects(send(1, 'delete_offer', {'id': id}), changed);
  verify(
    await visible() && (await images(1)).length == 1,
    'failed deletions preserve the listing and sample',
  );
  final before = await rpc(3, 'state', {'version': 2});
  final deletion = {...version(latest), 'key': key()};
  await rpc(1, 'delete_offer', deletion);
  final retry = await rpc(1, 'delete_offer', deletion);
  final after = await rpc(3, 'state', {'version': 2});
  verify(
    retry == id &&
        before['generation'] != after['generation'] &&
        !await visible() &&
        (await images(1)).isEmpty &&
        !((await rpc(2, 'state', {}))['saved'] ?? []).contains(id),
    'deleting a published skill clears samples and bookmarks, refreshes other students and tolerates retries',
  );
  await rejects(send(1, 'offer', latest), 'unavailable');
}

Future<void> checkHoldReviews() async {
  // Student 4 has 60 minutes at this point. Student 2 owns offer 1.
  Future<String> activate() async {
    final id = await request(4, 1, 'hours');
    await send(2, 'agree', ref(id));
    return id;
  }

  Future<Map> deal(int n, String id) async {
    final state = await rpc(n, 'state', {});
    return (state['deals'] as List).singleWhere((d) => d['id'] == id);
  }

  Future<dynamic> ask(int n, String id) => send(n, 'request_hold_review', {
    ...ref(id),
    'reason': 'No reply about the club poster.',
  });

  final queue = File('tool/review_holds.sql').readAsStringSync();
  Future<Map> openCase() async =>
      (await pool.execute(queue)).single.toColumnMap();
  Future<Map> record(String id) async => (await pool.execute(
    r'''select h.*, (select count(*) from sm.movements m
          where m.deal=h.deal and kind in ('release','settle')) as resolutions
        from sm.hold_reviews h where h.deal=$1''',
    parameters: [id],
  )).single.toColumnMap();
  Future<dynamic> decide(Map row, String outcome, String reason) =>
      pool.execute(
        r"select sm.resolve_hold($1,$2,$3,'Test supervisor',$4)",
        parameters: [row['deal_id'], row['reviewed_update'], outcome, reason],
      );

  final swap = await request(4, 1, 'swap');
  await send(2, 'agree', ref(swap));
  await rejects(ask(4, swap), 'Only reserved Skill Hours');
  final silent = await activate();
  await send(4, 'ask_cancel', ref(silent));
  await rejects(ask(3, silent), 'unavailable');
  await rejects(
    send(4, 'request_hold_review', {...ref(silent), 'reason': '\n\t  \n'}),
    'Describe',
  );
  await ask(4, silent);
  await rejects(ask(2, silent), 'already been requested');
  await rejects(
    send(4, 'resolve_hold', {...ref(silent), 'outcome': 'release'}),
    'no longer',
  );
  await rejects(
    pool.runTx((tx) async {
      await tx.execute('set local role authenticated');
      await tx.execute(
        "select sm.resolve_hold(null,null,'release','Fake','Refund')",
      );
    }),
    'permission denied',
  );
  final initial = await openCase();
  await rejects(
    decide(initial, 'release', '\t  \n'),
    'operator and the reason',
  );
  await rejects(decide(initial, 'other', 'Test'), 'Choose release or settle');
  final peerState = await rpc(2, 'state', {});
  verify(
    initial['deal_id'] == silent &&
        initial['requested_by'] == student(4) &&
        initial['held_since'] != null &&
        initial['minutes'] == 60 &&
        (initial['confirmed_by'] as List).isEmpty &&
        (await deal(2, silent))['hold_review'] == 'pending' &&
        !peerState.toString().contains('No reply about the club poster') &&
        await balance(4, 'held') == 60,
    'unanswered cancellation stays funded and the review reason stays private',
  );

  // Simulate a failure after the case decision and wallet writes.
  await pool.execute(
    "alter table sm.movements add constraint fail_review check (kind <> 'release') not valid",
  );
  await rejects(decide(initial, 'release', 'No work delivered'), 'fail_review');
  await pool.execute('alter table sm.movements drop constraint fail_review');
  verify(
    (await record(silent))['decision'] == null &&
        await balance(4, 'held') == 60,
    'a failed movement rolls back the operator decision and wallet changes',
  );
  await decide(initial, 'release', 'No work delivered');
  await rejects(decide(initial, 'release', 'Retry'), 'not active');
  final released = await record(silent);
  final closed = await deal(4, silent);
  verify(
    released['decision'] == 'release' &&
        released['operator_name'] == 'Test supervisor' &&
        released['operator_role'] == 'postgres' &&
        released['decision_reason'] == 'No work delivered' &&
        released['decided_at'] != null &&
        released['resolutions'] == 1 &&
        closed['status'] == 'cancelled' &&
        closed['hold_review'] == 'release' &&
        closed['cancelling'] == null &&
        closed['cancellation_id'] == null &&
        await balance(4) == 60 &&
        await balance(4, 'held') == 0,
    'supervised return closes the cancellation and records one 60-minute refund',
  );

  // The case and the ordinary cancellation compete for the same reservation.
  final race = await activate();
  await send(4, 'ask_cancel', ref(race));
  await ask(2, race);
  final pending = await openCase();
  final reply = await cancellationRef(2, race);
  Future<bool> attempt(Future<dynamic> action, String conflict) async {
    try {
      await action;
      return true;
    } on ServerException catch (e) {
      if (!e.message.contains(conflict)) rethrow;
      return false;
    }
  }

  final results = await Future.wait([
    attempt(decide(pending, 'release', 'No delivery confirmed'), 'not active'),
    attempt(send(2, 'release', reply), 'no longer'),
  ]);
  final winner = await record(race);
  verify(
    results.where((ok) => ok).length == 1 &&
        winner['resolutions'] == 1 &&
        winner['decision'] == 'release' &&
        winner['decided_at'] != null &&
        (winner['operator_name'] != null) == results.first &&
        await balance(4) == 60 &&
        await balance(4, 'held') == 0,
    'a concurrent student reply and operator decision close one case and move minutes once',
  );

  final delivered = await activate();
  await ask(2, delivered);
  final beforeVote = await openCase();
  await send(2, 'finish', ref(delivered));
  await rejects(
    decide(beforeVote, 'release', 'Outdated decision'),
    'Deal changed',
  );
  final vote = await openCase();
  await send(2, 'finish', ref(delivered));
  final reviewed = await openCase();
  verify(
    reviewed['confirmed_by'].single == student(2) &&
        reviewed['confirmation_times'][student(2)] != null &&
        reviewed['confirmation_times'][student(2)] ==
            vote['confirmation_times'][student(2)] &&
        await balance(4, 'held') == 60 &&
        await balance(2) == 0,
    'one completion vote keeps its original timestamp and cannot trigger an automatic payout',
  );
  await decide(reviewed, 'settle', 'Verified delivery of the finished poster');
  final completed = await deal(2, delivered);
  verify(
    completed['finished'].single == student(2) &&
        completed['status'] == 'completed' &&
        completed['hold_review'] == 'settle' &&
        (await record(delivered))['resolutions'] == 1 &&
        await balance(2) == 60 &&
        await balance(4, 'held') == 0 &&
        (await pool.execute(queue)).isEmpty,
    'reviewed delivery pays the helper once without inventing a second vote',
  );
}
