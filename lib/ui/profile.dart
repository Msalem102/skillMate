part of '../main.dart';

Widget stats(RowData p) {
  final id = p['id'];
  return panel(
    col([
      Row(
        children: [
          avatar(p, 65),
          hgap,
          Expanded(
            child: col([
              title(p['name'], 19),
              sub("${p['department']} · ${p['year']}"),
              if (local) sub('Demo student'),
            ]),
          ),
        ],
      ),
      if (p['bio'] != '') ...[gap, sub(p['bio'], 13)],
      gap,
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final (a, b) in [
            ('deals', p['completed'].toString()),
            ('rating', store.rating(id)),
            ('reviews', store.reviews(id).length.toString()),
          ])
            col([title(b, 16), sub(a)], center: true),
        ],
      ),
    ]),
  );
}

class Profile extends StatelessWidget {
  const Profile(this.tab, {super.key});
  final ValueChanged<int> tab;

  Future<void> restore(BuildContext c, RowData offer) async {
    final publish = await confirm(
      c,
      'Publish “${offer['title']}” and its work samples again?',
      'Publish again',
    );
    if (!publish || !c.mounted) return;
    final id = await act(c, 'restore', {
      'id': offer['id'],
      'revision': offer['revision'],
    });
    if (id != null && c.mounted) {
      toast(c, 'Your skill is published again.');
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = store.profile(store.me);
    final wallet = store.state['wallet'];
    final mine = store.rows('offers').where((o) => o['owner'] == store.me);
    final archived = mine.where((o) => !o['active']);
    return scroll([
      Row(
        children: [
          Expanded(child: title('My profile', 23)),
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => go(c, const ProfileForm(edit: true)),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      gap,
      stats(p),
      gap,
      panel(
        Row(
          children: [
            const Icon(Icons.schedule, color: Colors.white),
            hgap,
            Expanded(
              child: col([
                txt('Skill Hours', 16, FontWeight.w600, Colors.white),
                txt(
                  '${duration(wallet['available'])} available · ${duration(wallet['held'])} reserved',
                  12,
                  FontWeight.w400,
                  Colors.white,
                ),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Colors.white),
          ],
        ),
        color: navy,
        tap: () => go(c, const Wallet()),
      ),
      space,
      title('My skills', 16),
      gap,
      for (final o in mine.where((o) => o['active'])) ...[
        panel(
          Row(
            children: [
              thumb(o, width: 56, height: 62),
              hgap,
              Expanded(
                child: col([
                  txt(o['title'], 14, FontWeight.w600),
                  const SizedBox(height: 5),
                  methods(o),
                ]),
              ),
              txt('Edit', 13, FontWeight.w600, blue),
            ],
          ),
          pad: 12,
          tap: () => go(c, OfferForm(existing: o)),
        ),
        gap,
      ],
      button(
        '+ Add another skill',
        () => go(c, const OfferForm()),
        outline: true,
      ),
      if (archived.isNotEmpty) ...[
        space,
        title('Archived skills', 16),
        sub('Hidden from Explore. Existing deals stay available.'),
        for (final o in archived) ...[
          gap,
          panel(
            Row(
              children: [
                const Icon(Icons.archive_outlined, color: muted, size: 20),
                hgap,
                Expanded(child: txt(o['title'], 14, FontWeight.w600)),
                TextButton(
                  onPressed: store.busy ? null : () => restore(c, o),
                  child: const Text('Restore'),
                ),
              ],
            ),
            pad: 12,
          ),
        ],
      ],
      space,
      for (final (s, i) in [
        ('My requests', 1),
        ('Messages', 3),
        ('Privacy & safety', 4),
      ]) ...[
        panel(
          Row(
            children: [
              Expanded(child: txt(s)),
              art('1_2076_Chevron.svg', h: 15),
            ],
          ),
          radius: 12,
          tap: () => i < 4
              ? tab(i)
              : showDialog(
                  context: c,
                  builder: (d) => AlertDialog(
                    title: title(s),
                    content: const Text(
                      'Other members can see your name, department, offers, samples and reviews. Deals and messages are private to participants. Authorized reviewers may inspect them to resolve reports and disputes. Keep private details out of public posts. Meet on campus in public spaces. SkillMate does not process money or guarantee payment.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(d);
                          requestClosure(c);
                        },
                        child: const Text('Request account closure'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 6),
      ],
      gap,
      button(
        local ? 'Switch student' : 'Sign out',
        store.busy ? null : () => store.leave(),
        outline: true,
      ),
    ]);
  }
}

class Wallet extends StatelessWidget {
  const Wallet({super.key});
  @override
  Widget build(BuildContext c) => watch(() {
    final wallet = store.state['wallet'];
    return Scaffold(
      appBar: bar('Skill Hours'),
      body: scroll([
        panel(
          col([
            txt('Available to spend', 14, FontWeight.w500, Colors.white),
            txt(
              duration(wallet['available']),
              35,
              FontWeight.w700,
              Colors.white,
            ),
            txt(
              '${duration(wallet['held'])} reserved in active deals',
              13,
              FontWeight.w400,
              Colors.white,
            ),
          ]),
          color: navy,
        ),
        gap,
        panel(
          txt(
            'Earn time by helping someone. Spend it with any student. Normally, both students confirm completion. In a dispute, a reviewer can pay the helper or return the minutes.',
            13,
          ),
          color: mint,
        ),
        space,
        title('Activity'),
        gap,
        if (store.rows('movements').isEmpty)
          empty('No activity yet', 'Offer a skill to start earning time.'),
        for (final m in store.rows('movements')) ...[
          Builder(
            builder: (c) {
              final d = m['deal'] == null ? null : store.deal(m['deal']);
              final label = switch (m['kind']) {
                'allocation' => 'Demo allocation',
                'hold' => 'Reserved',
                'release' => 'Returned',
                _ => m['recipient'] == store.me ? 'Earned' : 'Spent',
              };
              return panel(
                Row(
                  children: [
                    Expanded(
                      child: col([
                        title(label, 15),
                        if (d != null) sub(d['terms']['title']),
                        sub(dateLabel(m['created'])),
                      ]),
                    ),
                    title(duration(m['minutes']), 16),
                  ],
                ),
                tap: d == null ? null : () => go(c, DealPage(d['id'])),
              );
            },
          ),
          gap,
        ],
      ]),
    );
  });
}

Widget unavailableOffer({bool changed = false}) => Scaffold(
  appBar: bar('Offer'),
  body: scroll([
    title(changed ? 'This offer has changed.' : 'This offer is unavailable.'),
    gap,
    sub(
      changed
          ? 'Go back and check the updated details before requesting.'
          : 'Existing deals are still in Requests.',
    ),
  ]),
);

class OfferDetail extends StatelessWidget {
  const OfferDetail(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) => watch(() {
    final offer = store.activeOffer(id);
    if (offer == null) return unavailableOffer();
    return _PublishedOffer(offer, key: ValueKey((id, offer['revision'])));
  });
}

class _PublishedOffer extends StatefulWidget {
  const _PublishedOffer(this.offer, {super.key});
  final RowData offer;
  @override
  State<_PublishedOffer> createState() => _PublishedOfferState();
}

class _PublishedOfferState extends State<_PublishedOffer> {
  RowData get o => widget.offer;
  late final Future<List> photos = store
      .call('samples', {'id': o['id']})
      .then((v) => v as List);
  @override
  Widget build(BuildContext c) {
    final p = store.profile(o['owner']), name = firstName(p);
    return Scaffold(
      appBar: bar(
        "$name's profile",
        actions: [
          if (p['id'] != store.me) reportAction(c, p),
          watch(
            () => IconButton(
              tooltip: 'Save offer',
              onPressed: () => act(c, 'save', {
                'id': o['id'],
                'value': !store.saved(o['id']),
              }),
              icon: Icon(
                store.saved(o['id']) ? Icons.favorite : Icons.favorite_outline,
                color: navy,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: button('Message', () async {
                  final prior = store
                      .rows('deals')
                      .where(
                        (d) =>
                            d['offer'] == o['id'] && d['status'] != 'cancelled',
                      )
                      .firstOrNull;
                  if (prior != null) {
                    go(c, Chat(prior['id']));
                  } else {
                    go(c, Proposal(o, question: true));
                  }
                }, outline: true),
              ),
              hgap,
              Expanded(
                flex: 3,
                child: button('Send request', () => go(c, Proposal(o))),
              ),
            ],
          ),
        ),
      ),
      body: scroll([
        stats(p),
        space,
        title(o['title']),
        gap,
        txt(o['description'], 13, FontWeight.w400, muted),
        gap,
        sub('Estimated time · ${duration(o['minutes'])}'),
        space,
        title('Ways to work with $name', 15),
        gap,
        for (final m in o['modes']) ...[
          panel(
            Row(
              children: [
                badge(m),
                hgap,
                Expanded(
                  child: txt(switch (m) {
                    'swap' => 'Would like help with ${o['wanted']}.',
                    'hours' => '${duration(o['minutes'])} from your wallet',
                    'paid' => 'From ${money(o['price'])} · arranged directly',
                    _ => 'No payment or swap needed',
                  }, 12),
                ),
              ],
            ),
            pad: 12,
            tap: () => go(c, Proposal(o, initial: m)),
          ),
          const SizedBox(height: 6),
        ],
        if (o['samples'] > 0 || o['art'] != '') ...[
          space,
          title('Previous work', 15),
          gap,
          FutureBuilder<List>(
            future: photos,
            builder: (_, s) {
              if (s.hasError) return sub('Samples are unavailable.');
              final images = <Widget>[
                for (final data in s.data ?? []) galleryImage(data),
                if (o['art'] == 'poster') ...[
                  art('1_281_ThumbPoster110X921.png', w: 110, h: 92),
                  art('1_281_ThumbnailLogo.svg', w: 110, h: 92),
                  art('1_281_ThumbnailSocial.svg', w: 110, h: 92),
                ] else if (o['art'] != '')
                  thumb(o),
              ];
              return SizedBox(
                height: 94,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final image in images)
                      GestureDetector(
                        onTap: () => showDialog(
                          context: c,
                          builder: (ctx) => Dialog(
                            child: Stack(
                              children: [
                                SizedBox(
                                  width: 450,
                                  height: 350,
                                  child: InteractiveViewer(
                                    child: FittedBox(child: image),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                          ),
                        ),
                        child: Container(
                          width: 108,
                          margin: const EdgeInsets.only(right: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: image,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
        space,
        title('Reviews', 15),
        gap,
        if (store.reviews(p['id']).isEmpty) sub('No reviews yet.'),
        for (final r in store.reviews(p['id'])) ...[
          panel(
            col([
              Row(
                children: [
                  Expanded(
                    child: title(firstName(store.profile(r['author'])), 14),
                  ),
                  txt(
                    '★' * (r['score'] as int),
                    15,
                    FontWeight.bold,
                    Colors.orange,
                  ),
                ],
              ),
              gap,
              txt(r['body'], 13),
            ]),
          ),
          gap,
        ],
      ]),
    );
  }
}
