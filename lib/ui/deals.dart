part of '../main.dart';

bool canReview(RowData d) =>
    d['status'] == 'completed' &&
    d['peer_closed'] != true &&
    !store
        .rows('reviews')
        .any((r) => r['deal'] == d['id'] && r['author'] == store.me);
String status(RowData d) {
  if (d['hold_review'] == 'pending') return 'Review requested';
  if (d['cancelling'] != null) return 'Cancellation requested';
  return switch (d['status']) {
    'pending' when d['agreed'].isEmpty => 'In discussion',
    'pending' =>
      d['agreed'].contains(store.me) ? 'Waiting for reply' : 'Waiting for you',
    'active' when actionFor(d, store.me) == DealAction.completion =>
      'Waiting for you',
    'active' =>
      d['finished'].contains(store.me)
          ? 'Waiting for completion'
          : 'In progress',
    'completed' => canReview(d) ? 'Leave a review' : 'Completed',
    _ => 'Cancelled',
  };
}

class OfferNotice extends StatelessWidget {
  const OfferNotice(this.deal, {super.key, this.canDismiss = false});
  final RowData deal;
  final bool canDismiss;

  @override
  Widget build(BuildContext context) {
    final notice = deal['offer_notice'];
    final owner = deal['helper'] == store.me
        ? 'You'
        : firstName(store.peer(deal));
    final original = deal['terms']['title'];
    final changed = notice['title'] != original;
    return panel(
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notifications_outlined,
            color: context.colors.onSurface,
            size: 19,
          ),
          hgap,
          Expanded(
            child: col([
              title('$owner updated the public offer', 13),
              const SizedBox(height: 4),
              txt(
                changed
                    ? 'The listing changed to “${notice['title']}”. This request is still for “$original”.'
                    : 'The edit left the terms of this request unchanged.',
                12,
              ),
              if (canDismiss)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: store.busy
                        ? null
                        : () => act(context, 'read_offer_notice', {
                            'id': notice['id'],
                          }),
                    child: const Text('Mark as read'),
                  ),
                ),
            ]),
          ),
        ],
      ),
      color: context.cool,
      radius: 14,
      pad: 12,
    );
  }
}

class Requests extends StatefulWidget {
  const Requests({super.key});
  @override
  State<Requests> createState() => _RequestsState();
}

class _RequestsState extends State<Requests> {
  int section = 0;
  @override
  Widget build(BuildContext c) {
    final all = store.rows('deals');
    final active = all
        .where((d) => ['pending', 'active'].contains(d['status']))
        .toList();
    final done = all.where((d) => !active.contains(d)).toList();
    final closed = section == 2;
    final waiting = active
        .where((d) => actionFor(d, store.me) != null)
        .toList();
    final items = closed
        ? done
        : section == 1
        ? waiting
        : active;
    Widget card(RowData d) {
      final p = store.peer(d), t = d['terms'];
      final first = items.isNotEmpty && items.first == d;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: panel(
          col([
            if (first) ...[
              Row(
                children: [
                  Expanded(
                    child: txt(
                      status(d),
                      14,
                      FontWeight.w600,
                      actionFor(d, store.me) != null
                          ? c.warningText
                          : c.colors.onTertiaryContainer,
                    ),
                  ),
                  for (final student in [store.profile(store.me), p])
                    avatar(
                      student,
                      size: 36,
                      padding: const EdgeInsets.only(left: 5),
                    ),
                ],
              ),
              gap,
              headline(t['title'], 29),
              gap,
              txt("${p['name']} · ${labels[t['mode']]}", 15),
              space,
              panel(
                Row(
                  children: [
                    Expanded(
                      child: title(closed ? 'View outcome' : 'Review deal', 14),
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
                pad: 12,
                color: c.cool,
              ),
            ] else
              Row(
                children: [
                  _leadingPhoto(p, 44),
                  Expanded(
                    child: col([
                      title(t['title'], 16),
                      sub(
                        "${firstName(p)} · ${labels[t['mode']]} · ${status(d)}",
                        13,
                      ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            if (d['offer_notice'] != null) ...[gap, OfferNotice(d)],
          ]),
          pad: first ? 20 : 15,
          radius: first ? 38 : 25,
          tap: () => go(c, DealPage(d['id'])),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => store.refresh(silent: true),
      child: scroll([
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.start,
          children: [
            headline('Requests', 36),
            TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: c.card,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => go(c, const ActionInbox()),
              icon: const Icon(Icons.inbox_outlined, size: 19),
              label: Text('Inbox (${store.pendingActions.length})'),
            ),
          ],
        ),
        gap,
        panel(
          Row(
            children: [
              for (final (i, list, label) in [
                (0, active, 'Active'),
                (1, waiting, 'Your turn'),
                (2, done, 'Done'),
              ])
                Expanded(
                  child: Semantics(
                    selected: section == i,
                    child: panel(
                      Center(
                        child: Badge(
                          isLabelVisible: list.any(
                            (d) => d['offer_notice'] != null,
                          ),
                          backgroundColor: orange,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: txt(
                              '$label (${list.length})',
                              13,
                              i == section ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      color: section == i ? c.card : c.cool,
                      pad: 12,
                      tap: () => setState(() => section = i),
                    ),
                  ),
                ),
            ],
          ),
          pad: 4,
          radius: 30,
          color: c.cool,
        ),
        space,
        if (items.isEmpty)
          empty(
            closed
                ? 'No finished deals'
                : section == 1
                ? 'Nothing waiting for you'
                : 'No active requests',
            'Find a skill in Explore to start a request.',
          ),
        for (final (i, d) in items.indexed) ...[
          if (i == 1) ...[gap, headline('Other deals', 24), gap],
          card(d),
        ],
        if (section == 0 && done.any(canReview)) ...[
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
    Widget side(bool work) {
      final label = work ? t['title'] as String : give as String;
      final art = label.toLowerCase();
      return Expanded(
        child: col([
          if (swap) ...[
            if (art.contains('poster'))
              illustration('poster', 70)
            else if (art.contains('video'))
              illustration('film', 70)
            else
              Icon(Icons.auto_awesome_outlined, size: 40, color: c.muted),
            gap,
          ],
          sub(
            (work == helper ? 'You' : name) +
                (work || t['mode'] != 'free'
                    ? (work == helper ? ' give' : ' gives')
                    : (work == helper ? ' receive' : ' receives')),
            13,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: style(15, w: FontWeight.w700),
          ),
          if (work || swap)
            sub(duration(work ? t['minutes'] : t['effort']), 13),
        ], center: true),
      );
    }

    return col([
      headline('Deal with $name', 31, TextAlign.center),
      Center(child: sub(labels[t['mode']]!, 14)),
      gap,
      panel(
        col([
          Row(
            children: [
              side(helper),
              emblem(Icons.swap_horiz_rounded, 33),
              side(!helper),
            ],
          ),
          if (swap) ...[
            gap,
            Center(child: title('Fair-swap check', 13)),
            Center(
              child: sub(
                fair
                    ? 'Similar effort'
                    : 'Different time estimates. Agree only if it feels fair.',
              ),
            ),
            gap,
            LinearProgressIndicator(
              borderRadius: BorderRadius.circular(6),
              value:
                  math.min(t['effort'], t['minutes']) /
                  math.max(t['effort'], t['minutes']),
              color: green,
              backgroundColor: c.success,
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
              'Minutes are reserved when both agree. Both confirm completion, or a reviewer can resolve a dispute.',
            ),
          ],
        ]),
      ),
      space,
      panel(
        col([
          sub('Task', 13),
          const SizedBox(height: 5),
          txt(t['description'], 15),
          gap,
          Divider(color: c.line),
          for (final (key, value) in [
            ('Deadline', deadlineLabel(t)),
            ('Where', t['place']),
          ]) ...[
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 76, child: sub(key, 13)),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: style(14, w: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ]),
      ),
    ]);
  }
}

class HoldReviewDialog extends StatefulWidget {
  const HoldReviewDialog({super.key});

  @override
  State<HoldReviewDialog> createState() => _HoldReviewDialogState();
}

class _HoldReviewDialogState extends State<HoldReviewDialog> {
  String reason = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: title('Request a Skill Hours review'),
    content: col([
      txt(
        'A reviewer can return the minutes to the requester or pay the helper. The minutes stay reserved while the deal is open.',
        13,
      ),
      gap,
      TextField(
        maxLines: 4,
        maxLength: 500,
        decoration: const InputDecoration(
          labelText: 'What happened?',
          alignLabelWithHint: true,
        ),
        onChanged: (value) => setState(() => reason = value.trim()),
      ),
      sub(
        'Both students see the review status. Only the review team sees your note.',
      ),
    ]),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: reason.length < 3
            ? null
            : () => Navigator.pop(context, reason),
        child: const Text('Submit request'),
      ),
    ],
  );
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
    final review = switch (d['hold_review']) {
      'pending' =>
        'A Skill Hours review was requested. You can still complete or cancel together while the minutes are reserved.',
      'release' =>
        'Review complete. The reserved minutes were returned to the requester.',
      'settle' =>
        'Review complete. The reserved minutes were paid to the helper.',
      _ => null,
    };
    Future<void> run(String op, [String? label]) async {
      // Keep the request the student saw, even if a refresh arrives during confirmation.
      final args = <String, dynamic>{
        'id': id,
        'revision': d['revision'],
        if (op == 'keep' || op == 'release')
          'cancellation_id': d['cancellation_id'],
      };
      if (label != null && !await confirm(c, '$label?', label)) return;
      if (c.mounted) await act(c, op, args);
    }

    return Scaffold(
      appBar: bar(
        'Review the deal',
        actions: [
          reportAction(c, p),
          if (!fromChat)
            IconButton(
              tooltip: d['peer_closed'] == true
                  ? 'View conversation'
                  : 'Message',
              onPressed: () => go(c, Chat(id, fromDeal: true)),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
        ],
      ),
      body: scroll([
        Center(child: sub('Version ${d['revision']} · ${status(d)}')),
        gap,
        if (review != null) ...[panel(txt(review, 13), color: c.cool), gap],
        if (d['offer_notice'] != null) ...[
          OfferNotice(d, canDismiss: true),
          gap,
        ],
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
                        color: votes.contains(person) ? green : c.muted,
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
            color: c.cool,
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
        if (!fromChat &&
            d['status'] != 'cancelled' &&
            d['peer_closed'] != true) ...[
          gap,
          button(
            'Message $name',
            () => go(c, Chat(id, fromDeal: true)),
            outline: true,
          ),
        ],
        if (active && d['terms']['mode'] == 'hours' && review == null)
          TextButton.icon(
            icon: const Icon(Icons.support_agent, size: 19),
            label: const Text('Request a Skill Hours review'),
            onPressed: store.busy
                ? null
                : () async {
                    final reason = await showDialog<String>(
                      context: c,
                      builder: (_) => const HoldReviewDialog(),
                    );
                    if (reason == null || !c.mounted) return;
                    final result = await act(c, 'request_hold_review', {
                      'id': id,
                      'revision': d['revision'],
                      'reason': reason,
                    });
                    if (c.mounted && result != null) {
                      toast(c, 'Skill Hours review requested.');
                    }
                  },
          ),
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
  Widget build(BuildContext c) => watch(() {
    if (store.deal(widget.d['id'])['peer_closed'] == true) {
      return Scaffold(
        appBar: bar('Deal completed'),
        body: scroll([
          title('This account is closed. Reviews are unavailable.'),
        ]),
      );
    }
    return reviewForm(c);
  });

  Widget reviewForm(BuildContext c) => Scaffold(
    appBar: bar('Deal completed'),
    body: scroll([
      Center(
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            avatar(store.peer(widget.d), size: 82),
            emblem(
              Icons.check,
              store.peer(widget.d)['photo_id'] == null ? 60 : 30,
            ),
          ],
        ),
      ),
      space,
      Center(
        child: headline(
          'How was working with ${firstName(store.peer(widget.d))}?',
          31,
          TextAlign.center,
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
              icon: Icon(
                i <= score ? Icons.star_rounded : Icons.star_outline_rounded,
                color: i <= score ? orange : c.muted,
                size: 32,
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
