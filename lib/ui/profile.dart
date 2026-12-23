part of '../main.dart';

Widget stats(BuildContext c, RowData p) {
  final id = p['id'];
  final reviews = store.reviews(id).length;
  return panel(
    col([
      avatar(p, size: 80, padding: const EdgeInsets.only(bottom: 12)),
      headline(p['name'], 31, TextAlign.center),
      Text(
        "${p['department']} · ${p['year']}",
        style: style(14, c: c.muted),
        textAlign: TextAlign.center,
      ),
      if (local) sub('Demo student'),
      if (p['bio'] != '' && p['id'] != store.me) ...[gap, sub(p['bio'], 14)],
      gap,
      Divider(color: c.line),
      gap,
      Row(
        children: [
          for (final (a, b) in [
            (p['completed'] == 1 ? 'deal' : 'deals', p['completed'].toString()),
            ('rating', store.rating(id)),
            (reviews == 1 ? 'review' : 'reviews', reviews.toString()),
          ])
            Expanded(child: col([title(b, 18), sub(a, 13)], center: true)),
        ],
      ),
    ], center: true),
    radius: 40,
    pad: 20,
  );
}

Future<bool> deleteSkill(BuildContext c, RowData offer) async {
  final linked = store.rows('deals').any((d) => d['offer'] == offer['id']);
  final archived = offer['active'] == false;
  final approved = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: title(linked ? 'This skill has request history' : 'Delete skill?'),
      content: Text(
        linked
            ? '“${offer['title']}” must stay linked to its requests. '
                  '${archived ? 'It’s already hidden from Explore.' : 'Archive it to hide it from Explore and stop new requests.'}'
            : '“${offer['title']}”, its work samples and all bookmarks for it '
                  'will be permanently deleted. This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(linked && archived ? 'Close' : 'Cancel'),
        ),
        if (!linked || !archived)
          FilledButton(
            style: linked
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: d.colors.error,
                    foregroundColor: d.colors.onError,
                  ),
            onPressed: () => Navigator.pop(d, true),
            child: Text(linked ? 'Archive skill' : 'Delete permanently'),
          ),
      ],
    ),
  );
  if (approved != true || !c.mounted) return false;
  final id = await act(c, linked ? 'archive' : 'delete_offer', {
    'id': offer['id'],
    'revision': offer['revision'],
  });
  if (id == null || !c.mounted) return false;
  toast(c, linked ? 'Skill archived.' : 'Skill deleted.');
  return true;
}

Widget deleteSkillButton(BuildContext c, RowData offer) => IconButton(
  tooltip: 'Delete skill',
  color: c.colors.error,
  onPressed: store.busy ? null : () => deleteSkill(c, offer),
  icon: const Icon(Icons.delete_outline_rounded, size: 21),
);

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
          Expanded(child: headline('My profile', 36)),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: c.card,
              foregroundColor: c.colors.onSurface,
            ),
            tooltip: 'Edit profile',
            onPressed: () => go(c, const ProfileForm(edit: true)),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      gap,
      stats(c, p),
      gap,
      panel(
        Row(
          children: [
            emblem(Icons.schedule_rounded),
            hgap,
            Expanded(
              child: col([
                title('Skill Hours', 17),
                sub(
                  '${duration(wallet['available'])} available · ${duration(wallet['held'])} reserved',
                  13,
                ),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        tap: () => go(c, const Wallet()),
      ),
      gap,
      const _AppearanceSetting(),
      space,
      Row(
        children: [
          Expanded(child: headline('My skills', 25)),
          offerButton(c),
        ],
      ),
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
              txt('Edit', 13, FontWeight.w600, c.colors.primary),
              deleteSkillButton(c, o),
            ],
          ),
          pad: 12,
          tap: () => go(c, OfferForm(existing: o)),
        ),
        gap,
      ],
      if ((p['bio'] as String?)?.isNotEmpty == true) ...[
        gap,
        headline('About me', 25),
        gap,
        panel(txt(p['bio'], 15)),
      ],
      if (archived.isNotEmpty) ...[
        space,
        title('Archived skills', 16),
        sub('Hidden from Explore. Existing deals stay available.'),
        for (final o in archived) ...[
          gap,
          panel(
            Row(
              children: [
                Icon(Icons.archive_outlined, color: c.muted, size: 20),
                hgap,
                Expanded(child: txt(o['title'], 14, FontWeight.w600)),
                TextButton(
                  onPressed: store.busy ? null : () => restore(c, o),
                  child: const Text('Restore'),
                ),
                deleteSkillButton(c, o),
              ],
            ),
            pad: 12,
          ),
        ],
      ],
      space,
      for (final (s, i) in [
        ('My requests', 1),
        ('Messages', 2),
        ('Privacy & safety', 4),
      ]) ...[
        panel(
          Row(
            children: [
              Expanded(child: txt(s)),
              const Icon(Icons.chevron_right_rounded),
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
                      'Other members can see your name, profile picture, department, offers, samples and reviews. Deals and messages are private to participants. Authorized reviewers may inspect them to resolve reports and disputes. Keep private details out of public posts. Meet on campus in public spaces. SkillMate does not process money or guarantee payment.',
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

class _AppearanceSetting extends StatelessWidget {
  const _AppearanceSetting();

  @override
  Widget build(BuildContext c) => ValueListenableBuilder<ThemeMode>(
    valueListenable: appearance,
    builder: (context, mode, _) => panel(
      ListTile(
        leading: Icon(
          c.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
        ),
        title: title('Appearance', 15),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [sub(_labels[mode]!, 14), const Icon(Icons.expand_more)],
        ),
      ),
      pad: 0,
      tap: () async {
        final selected = await showModalBottomSheet<ThemeMode>(
          context: c,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: col([
              for (final entry in _labels.entries)
                ListTile(
                  leading: Icon(switch (entry.key) {
                    ThemeMode.system => Icons.brightness_auto_outlined,
                    ThemeMode.light => Icons.light_mode_outlined,
                    ThemeMode.dark => Icons.dark_mode_outlined,
                  }),
                  title: Text(entry.value),
                  subtitle: entry.key == ThemeMode.system
                      ? const Text('Follow this device’s appearance')
                      : null,
                  selected: entry.key == mode,
                  trailing: entry.key == mode ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(sheet, entry.key),
                ),
            ]),
          ),
        );
        if (selected == null) return;
        final saved = await appearance.select(selected);
        if (!saved && c.mounted) {
          toast(
            c,
            'Appearance changed for this session only. Couldn’t save the setting.',
          );
        }
      },
    ),
  );

  static const _labels = {
    ThemeMode.system: 'System',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };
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
  const OfferDetail(this.id, {this.swapOffer, super.key});
  final String id;
  final RowData? swapOffer;
  @override
  Widget build(BuildContext context) => watch(() {
    final offer = store.activeOffer(id);
    if (offer == null) return unavailableOffer();
    return _PublishedOffer(
      offer,
      swapOffer: swapOffer,
      key: ValueKey((id, offer['revision'])),
    );
  });
}

class _PublishedOffer extends StatefulWidget {
  const _PublishedOffer(this.offer, {this.swapOffer, super.key});
  final RowData offer;
  final RowData? swapOffer;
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
    final own = widget.swapOffer;
    // Recheck both listings after refreshes while the detail page is open.
    final source = own == null ? null : store.activeOffer(own['id']);
    final match =
        source != null &&
            SwapMatches([source, o], store.me).byOffer.containsKey(o['id'])
        ? source
        : null;
    void propose([String? method]) {
      final mode = method ?? (match == null ? null : 'swap');
      go(
        c,
        Proposal(o, initial: mode, swapOffer: mode == 'swap' ? match : null),
      );
    }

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
                store.saved(o['id']) ? Icons.bookmark : Icons.bookmark_outline,
                color: c.colors.onSurface,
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
                child: button(
                  match == null ? 'Send request' : 'Propose swap',
                  () => propose(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: scroll([
        stats(c, p),
        space,
        headline(o['title'], 28),
        gap,
        txt(o['description'], 13, FontWeight.w400, c.muted),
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
            tap: () => propose(m),
          ),
          const SizedBox(height: 6),
        ],
        if (o['samples'] > 0 || o['art'] != '') ...[
          space,
          headline('Previous work', 24),
          gap,
          FutureBuilder<List>(
            future: photos,
            builder: (_, s) {
              if (s.hasError) return sub('Samples are unavailable.');
              final images = <Widget>[
                for (final data in s.data ?? []) galleryImage(data),
                if (o['art'] == 'poster') ...[
                  illustration('poster', 92),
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
        headline('Reviews', 24),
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
