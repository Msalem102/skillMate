part of '../main.dart';

bool canReview(RowData d) =>
    d['status'] == 'completed' &&
    !store
        .rows('reviews')
        .any((r) => r['deal'] == d['id'] && r['author'] == store.me);
String status(RowData d) {
  if (d['cancelling'] != null) return 'Cancellation requested';
  return switch (d['status']) {
    'pending' =>
      d['agreed'].contains(store.me) ? 'Waiting for reply' : 'Waiting for you',
    'active' =>
      d['finished'].contains(store.me)
          ? 'Waiting for completion'
          : 'In progress',
    'completed' => canReview(d) ? 'Leave a review' : 'Completed',
    _ => 'Cancelled',
  };
}

class Requests extends StatefulWidget {
  const Requests({super.key});
  @override
  State<Requests> createState() => _RequestsState();
}

class _RequestsState extends State<Requests> {
  bool closed = false;
  @override
  Widget build(BuildContext c) {
    final all = store.rows('deals');
    final active = all
        .where((d) => ['pending', 'active'].contains(d['status']))
        .toList();
    final done = all.where((d) => !active.contains(d)).toList();
    final items = closed ? done : active;
    Widget card(RowData d) {
      final p = store.peer(d), t = d['terms'];
      return Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: panel(
          col([
            Row(
              children: [
                avatar(p, 36),
                hgap,
                Expanded(
                  child: col([
                    txt(p['name'], 14, FontWeight.w600),
                    sub(t['title']),
                  ]),
                ),
                art('1_2076_Chevron.svg', h: 14),
              ],
            ),
            gap,
            Row(
              children: [
                badge(t['mode']),
                hgap,
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: txt(
                      status(d),
                      12,
                      FontWeight.w600,
                      d['status'] == 'completed'
                          ? blue
                          : d['status'] == 'active'
                          ? const Color(0xff0f6b4a)
                          : const Color(0xffa43712),
                    ),
                  ),
                ),
              ],
            ),
          ]),
          tap: () => go(c, DealPage(d['id'])),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => store.refresh(silent: true),
      child: scroll([
        title('My requests', 23),
        sub('Everything you asked for or offered', 13),
        space,
        panel(
          Row(
            children: [
              for (final b in [false, true])
                Expanded(
                  child: panel(
                    Center(
                      child: txt(
                        b
                            ? 'Done (${done.length})'
                            : 'Active (${active.length})',
                        13,
                        FontWeight.w600,
                        b == closed ? Colors.white : navy,
                      ),
                    ),
                    tap: () => setState(() => closed = b),
                    color: b == closed ? navy : Colors.white,
                    pad: 9,
                  ),
                ),
            ],
          ),
          pad: 4,
          radius: 26,
        ),
        space,
        if (items.isEmpty)
          empty(
            closed ? 'No finished deals' : 'No active requests',
            'Find a skill in Explore to start a request.',
          ),
        ...items.map(card),
        if (!closed && done.any(canReview)) ...[
          gap,
          title('Recently finished', 15),
          gap,
          ...done.where(canReview).map(card),
        ],
      ]),
    );
  }
}

class Summary extends StatelessWidget {
  const Summary(this.t, this.helper, this.name, {super.key});
  final RowData t;
  final bool helper;
  final String name;
  @override
  Widget build(BuildContext c) {
    final swap = t['mode'] == 'swap';
    final give = switch (t['mode']) {
      'swap' => t['give'],
      'hours' => '${duration(t['minutes'])} of credits',
      'paid' => money(t['price']),
      _ => 'Free help',
    };
    final fair =
        (t['effort'] - t['minutes']).abs() <=
        math.max(t['effort'], t['minutes']) * .25;
    Widget side(bool work) => Expanded(
      child: panel(
        col([
          sub(
            (work == helper ? 'You' : name) +
                (work || t['mode'] != 'free'
                    ? (work == helper ? ' give' : ' gives')
                    : (work == helper ? ' receive' : ' receives')),
          ),
          gap,
          title(work ? t['title'] : give, 14),
          if (work || swap) sub(duration(work ? t['minutes'] : t['effort'])),
        ]),
        pad: 12,
        color: work ? peach : mint,
        radius: 14,
      ),
    );
    return col([
      panel(
        col([
          Row(
            children: [
              Expanded(child: title('Deal with $name', 15)),
              badge(t['mode']),
            ],
          ),
          gap,
          Row(
            children: [
              side(helper),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: art('1_427_ExchangeSymbol.svg', w: 30, h: 30),
              ),
              side(!helper),
            ],
          ),
          if (swap) ...[
            gap,
            title('Fair-swap check', 13),
            sub(
              fair
                  ? 'Similar effort'
                  : 'Different time estimates. Agree only if it feels fair.',
            ),
            gap,
            LinearProgressIndicator(
              value:
                  math.min(t['effort'], t['minutes']) /
                  math.max(t['effort'], t['minutes']),
              color: green,
              backgroundColor: mint,
            ),
          ],
          if (t['mode'] == 'paid') ...[
            gap,
            sub(
              'Arrange payment directly. SkillMate does not collect or verify money.',
            ),
          ],
          if (t['mode'] == 'hours') ...[
            gap,
            sub(
              'Minutes are reserved when both agree and transferred after both confirm completion.',
            ),
          ],
        ]),
      ),
      space,
      title("What you're both agreeing to", 15),
      gap,
      for (final (k, v) in [
        ('Task', t['description']),
        ('Deadline', t['deadline']),
        ('Where', t['place']),
      ]) ...[
        panel(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 82, child: sub(k, 13)),
              Expanded(child: txt(v, 13, FontWeight.w500)),
            ],
          ),
          pad: 14,
          radius: 12,
        ),
        const SizedBox(height: 6),
      ],
    ]);
  }
}

class DealPage extends StatelessWidget {
  const DealPage(this.id, {super.key, this.fromChat = false});
  final String id;
  final bool fromChat;
  @override
  Widget build(BuildContext c) => watch(() {
    final d = store.deal(id), p = store.peer(d);
    final name = firstName(p),
        pending = d['status'] == 'pending',
        active = d['status'] == 'active',
        helper = d['helper'] == store.me;
    final votes = d[pending ? 'agreed' : 'finished'] as List;
    final cancel = d['cancelling'];
    Future<void> run(String op, [String? label]) async {
      if (label != null && !await confirm(c, '$label?', label)) return;
      if (c.mounted) await act(c, op, {'id': id, 'revision': d['revision']});
    }

    return Scaffold(
      appBar: bar(
        'Review the deal',
        actions: [
          if (!fromChat)
            IconButton(
              tooltip: 'Message',
              onPressed: () => go(c, Chat(id, fromDeal: true)),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
        ],
      ),
      body: scroll([
        Center(child: sub('Version ${d['revision']} · ${status(d)}')),
        gap,
        Summary(d['terms'], helper, name),
        gap,
        if (pending || active) ...[
          panel(
            col([
              for (final person in [p['id'], store.me])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Icon(
                        votes.contains(person)
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: votes.contains(person) ? green : muted,
                        size: 20,
                      ),
                      hgap,
                      Expanded(
                        child: txt(
                          '${person == store.me ? 'You' : name} · ${votes.contains(person)
                              ? pending
                                    ? 'agreed'
                                    : 'finished'
                              : pending
                              ? 'awaiting agreement'
                              : 'awaiting completion'}',
                          13,
                        ),
                      ),
                    ],
                  ),
                ),
            ]),
            color: ice,
          ),
          gap,
          if (cancel != null) ...[
            if (cancel != store.me)
              button(
                'Accept cancellation',
                () => run('release', 'Cancel this deal and release any hold'),
              ),
            TextButton(
              onPressed: () => run('keep'),
              child: Text(
                cancel == store.me ? 'Withdraw cancellation' : 'Keep the deal',
              ),
            ),
          ] else if (pending) ...[
            if (!votes.contains(store.me))
              button('I agree to this deal', () => run('agree')),
            TextButton(
              onPressed: () =>
                  go(c, Proposal(store.offer(d['offer']), existing: d)),
              child: const Text('Suggest changes'),
            ),
            TextButton(
              onPressed: () => run(
                'cancel',
                helper ? 'Decline request' : 'Withdraw request',
              ),
              child: Text(helper ? 'Decline request' : 'Withdraw request'),
            ),
          ] else ...[
            if (!votes.contains(store.me))
              button(
                'Confirm completion',
                () => run('finish', 'Confirm the work is complete'),
              ),
            TextButton(
              onPressed: () => run('ask_cancel', 'Request cancellation'),
              child: const Text('Request cancellation'),
            ),
          ],
        ] else if (canReview(d))
          button('Leave a review', () => go(c, Review(d))),
        if (!fromChat && d['status'] != 'cancelled') ...[
          gap,
          button(
            'Message $name',
            () => go(c, Chat(id, fromDeal: true)),
            outline: true,
          ),
        ],
      ]),
    );
  });
}

class Review extends StatefulWidget {
  const Review(this.d, {super.key});
  final RowData d;
  @override
  State<Review> createState() => _ReviewState();
}

class _ReviewState extends State<Review> with Inputs {
  int score = 0;
  final tags = <String>{};
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: bar('Deal completed'),
    body: scroll([
      Center(child: art('1_498_SuccessIcon.svg', w: 92, h: 92)),
      space,
      Center(
        child: title(
          'How was working with ${firstName(store.peer(widget.d))}?',
          19,
        ),
      ),
      gap,
      Center(child: sub('Your review helps other students know who to trust.')),
      space,
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i stars',
              onPressed: () => setState(() => score = i),
              icon: art(
                i <= score ? '1_498_Star.svg' : '1_498_Star1.svg',
                w: 32,
                h: 32,
              ),
            ),
        ],
      ),
      space,
      title('What went well?', 15),
      gap,
      Wrap(
        spacing: 6,
        runSpacing: 8,
        children: [
          for (final s in [
            'On time',
            'Good quality',
            'Friendly',
            'Clear communication',
            'Fair swap',
          ])
            pill(
              s,
              tags.contains(s),
              () => setState(() {
                if (!tags.remove(s)) tags.add(s);
              }),
            ),
        ],
      ),
      space,
      labelled(
        'Add a comment (optional)',
        field(input('comment'), 'How did it go?', lines: 4, limit: 360),
      ),
      button(
        'Post review',
        score == 0
            ? null
            : () async {
                final result = await act(c, 'review', {
                  'id': widget.d['id'],
                  'revision': widget.d['revision'],
                  'score': score,
                  'body': [
                    ...tags,
                    if (value('comment') != '') value('comment'),
                  ].join(' · '),
                });
                if (result != null && c.mounted) {
                  Navigator.pop(c);
                  toast(c, 'Review published.');
                }
              },
      ),
    ]),
  );
}
