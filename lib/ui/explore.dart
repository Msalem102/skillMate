part of '../main.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  void tab(int i) {
    if (index == i) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => index = i);
  }

  @override
  Widget build(BuildContext c) => watch(
    () => Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (store.busy) const LinearProgressIndicator(minHeight: 2),
            if (store.offline)
              Material(
                color: c.warm,
                child: ListTile(
                  title: sub('Offline • showing the last update'),
                  trailing: TextButton(
                    onPressed: () => store.refresh(silent: true),
                    child: const Text('Retry'),
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: index,
                children: [
                  Explore(
                    actionCount: store.pendingActions.length,
                    onProfile: () => tab(3),
                  ),
                  Requests(key: const ValueKey("requests")),
                  Messages(key: const ValueKey("messages")),
                  Profile(tab),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _navigation(c),
    ),
  );

  Widget _navigation(BuildContext c) {
    const destinations = [
      ('Explore', Icons.explore_outlined),
      ('Requests', Icons.assignment_outlined),
      ('Messages', Icons.chat_bubble_outline_rounded),
      ('Profile', Icons.person_outline_rounded),
    ];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Material(
        color: c.card,
        elevation: 7,
        shadowColor: const Color(0x30412a10),
        borderRadius: BorderRadius.circular(48),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: SizedBox(
            height: 60,
            child: Stack(
              children: [
                AnimatedAlign(
                  alignment: Alignment(index * 2 / 3 - 1, 0),
                  duration: motionTime(c, 240),
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                    widthFactor: .25,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.cool,
                        borderRadius: BorderRadius.circular(40),
                      ),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, (label, icon)) in destinations.indexed)
                      Expanded(
                        child: Semantics(
                          selected: index == i,
                          button: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(40),
                            onTap: () => tab(i),
                            child: Center(
                              child: col([
                                Badge(
                                  isLabelVisible:
                                      (i == 1 && store.hasInboxUpdates) ||
                                      (i == 2 && store.hasUnread),
                                  backgroundColor: orange,
                                  child: Icon(
                                    icon,
                                    size: 23,
                                    color: c.colors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: txt(
                                    label,
                                    12,
                                    i == index
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ], center: true),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Explore extends StatefulWidget {
  const Explore({required this.actionCount, this.onProfile, super.key});
  final int actionCount;
  final VoidCallback? onProfile;
  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  String query = '', filter = 'all', cat = '', department = '';
  int stars = 0;
  OfferSort order = OfferSort.newest;
  Object? _lastOffers;
  String? _lastMember;
  late SwapMatches _swaps;

  Future<void> chooseOrder() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showModalBottomSheet<OfferSort>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => _SortSheet(order),
    );
    if (mounted && selected != null) setState(() => order = selected);
  }

  Future<void> filters() async {
    FocusManager.instance.primaryFocus?.unfocus();
    String dept = department, subject = cat, method = filter;
    if (method == 'matches') method = 'all';
    int rating = stars;
    final options =
        store
            .rows('profiles')
            .map((p) => p['department'] as String)
            .toSet()
            .toList()
          ..sort();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: col([
            headline('Filters', 30),
            gap,
            title('Exchange method', 14),
            gap,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in ['all', ...labels.keys])
                  pill(
                    labels[m] ?? 'Any method',
                    method == m,
                    () => update(() => method = m),
                  ),
              ],
            ),
            space,
            title('Category', 14),
            gap,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in ['', ...categories])
                  pill(
                    s.isEmpty ? 'All skills' : s,
                    subject == s,
                    () => update(() => subject = s),
                  ),
              ],
            ),
            space,
            title('Minimum rating', 14),
            gap,
            Wrap(
              spacing: 6,
              runSpacing: 8,
              children: [
                for (final v in [0, 3, 4, 5])
                  pill(
                    v == 0 ? 'Any' : '$v ★',
                    rating == v,
                    () => update(() => rating = v),
                  ),
              ],
            ),
            space,
            title('Department', 14),
            gap,
            Wrap(
              spacing: 6,
              runSpacing: 8,
              children: [
                for (final v in ['', ...options])
                  pill(
                    v.isEmpty ? 'All' : v,
                    dept == v,
                    () => update(() => dept = v),
                  ),
              ],
            ),
            space,
            button('Apply filters', () {
              setState(() {
                department = dept;
                cat = subject;
                if (filter != 'matches' || method != 'all') filter = method;
                stars = rating;
              });
              Navigator.pop(ctx);
            }),
          ]),
        ),
      ),
    );
  }

  bool onlySaved = false, forYou = true;

  void reset() {
    search.clear();
    setState(() {
      query = cat = department = '';
      filter = 'all';
      stars = 0;
      onlySaved = false;
      forYou = true;
      order = OfferSort.newest;
    });
  }

  void openMatches() => setState(() {
    filter = 'matches';
    forYou = false;
  });

  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final p = store.profile(store.me);
    // Sync replaces this list when an offer changes. Typing into search or
    // receiving a chat message does not require matching all offers again.
    if (_lastMember != store.me ||
        !identical(_lastOffers, store.state['offers'])) {
      _lastMember = store.me;
      _lastOffers = store.state['offers'];
      _swaps = SwapMatches(store.rows('offers'), store.me);
    }
    final mutual = filter == 'matches';
    final matches = store.rows('offers').where((o) {
      final owner = store.profile(o['owner']);
      final match = [
        o['title'],
        o['category'],
        o['description'],
        if (o['modes'].contains('swap')) o['wanted'],
        owner['name'],
        owner['department'],
      ].join(' ').toLowerCase().contains(query.trim().toLowerCase());
      return (department.isEmpty || owner['department'] == department) &&
          (stars == 0 ||
              (double.tryParse(store.rating(owner['id'])) ?? 0) >= stars) &&
          o['active'] &&
          o['owner'] != store.me &&
          match &&
          (mutual
              ? _swaps.byOffer.containsKey(o['id'])
              : filter == 'all' || o['modes'].contains(filter)) &&
          (cat.isEmpty || o['category'] == cat) &&
          (!onlySaved || store.saved(o['id']));
    });
    final offers = order.sorted(matches, store);
    final filtered =
        department.isNotEmpty || stars > 0 || cat.isNotEmpty || filter != 'all';
    final highlight =
        forYou &&
            !onlySaved &&
            !filtered &&
            query.trim().isEmpty &&
            order == OfferSort.newest
        ? offers.where((o) => _swaps.byOffer.containsKey(o['id'])).firstOrNull
        : null;
    final section = onlySaved
        ? 2
        : forYou
        ? 0
        : 1;
    final count = _swaps.byOffer.length;
    final matchLabel = count == 0 ? 'Matches' : 'Matches ($count)';
    final narrow = MediaQuery.sizeOf(c).width < 365;
    final items = offers.where((o) => o != highlight).toList();
    final actionCount = widget.actionCount;
    return RefreshIndicator(
      onRefresh: () => store.refresh(silent: true),
      child: scroll([
        Row(
          children: [
            InkWell(
              onTap: widget.onProfile,
              customBorder: const CircleBorder(),
              child: Tooltip(
                message: 'My profile',
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: avatar(
                      p,
                      size: narrow ? 36 : 42,
                      fallback: const _SwapMark(size: 32),
                    ),
                  ),
                ),
              ),
            ),
            hgap,
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: title('SkillMate', 21),
              ),
            ),
            IconButton.filledTonal(
              tooltip: store.hasOfferNotices
                  ? 'Unread offer updates'
                  : 'Action inbox',
              onPressed: () => go(c, const ActionInbox()),
              icon: Badge(
                isLabelVisible: actionCount > 0 || store.hasOfferNotices,
                label: actionCount == 0
                    ? null
                    : Text(actionCount > 99 ? '99+' : '$actionCount'),
                textColor: Colors.black,
                backgroundColor: orange,
                child: const Icon(Icons.notifications_none_rounded, size: 22),
              ),
            ),
            const SizedBox(width: 5),
            offerButton(c),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: search,
          onChanged: (s) => setState(() => query = s),
          style: style(15),
          decoration: InputDecoration(
            constraints: const BoxConstraints(minHeight: 54),
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
            hintText: narrow ? 'Search skills' : 'Search skills or people',
            prefixIcon: const Icon(Icons.search_rounded, size: 23),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      search.clear();
                      setState(() => query = '');
                    },
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                Container(width: 1, height: 20, color: c.line),
                IconButton(
                  tooltip: 'Filter students',
                  onPressed: filters,
                  icon: Badge(
                    isLabelVisible: filtered && !mutual,
                    backgroundColor: orange,
                    child: const Icon(Icons.tune_rounded, size: 21),
                  ),
                ),
              ],
            ),
            enabledBorder: border(
              c.line,
            ).copyWith(borderRadius: BorderRadius.circular(30)),
            focusedBorder: border(
              c.colors.primary,
            ).copyWith(borderRadius: BorderRadius.circular(30)),
          ),
        ),
        const SizedBox(height: 12),
        Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Divider(height: 1, color: c.line),
            AnimatedAlign(
              alignment: Alignment(section - 1.0, 1),
              duration: motionTime(c, 240),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                child: Center(
                  child: Container(
                    height: 2.5,
                    width: 76,
                    color: c.colors.primary,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, name) in [
                  'For you',
                  'All skills',
                  'Saved',
                ].indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == section,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 19),
                          visualDensity: VisualDensity.standard,
                        ),
                        onPressed: () => setState(() {
                          if (i == 2) {
                            onlySaved = true;
                          } else {
                            onlySaved = false;
                            forYou = i == 0;
                            if (mutual) filter = 'all';
                          }
                        }),
                        child: Tooltip(
                          excludeFromSemantics: true,
                          message: i == 2 ? 'Saved offers' : name,
                          child: txt(
                            name,
                            15,
                            i == section ? FontWeight.w700 : FontWeight.w500,
                            i == section ? c.colors.onSurface : c.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (highlight != null) ...[
          const SizedBox(height: 28),
          _FeaturedSwap(
            highlight,
            _swaps.byOffer[highlight['id']]!,
            openMatches,
          ),
        ],
        if (filtered ||
            query.isNotEmpty ||
            onlySaved ||
            order != OfferSort.newest) ...[
          gap,
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (mutual)
                pill(matchLabel, true, () => setState(() => filter = 'all')),
              if (!mutual && filter != 'all')
                pill(
                  '${labels[filter]} ×',
                  true,
                  () => setState(() => filter = 'all'),
                ),
              if (cat.isNotEmpty)
                pill('$cat ×', true, () => setState(() => cat = '')),
              if (department.isNotEmpty)
                pill(
                  '$department ×',
                  true,
                  () => setState(() => department = ''),
                ),
              if (stars > 0)
                pill('$stars ★ ×', true, () => setState(() => stars = 0)),
              TextButton(onPressed: reset, child: const Text('Reset')),
            ],
          ),
        ],
        const SizedBox(height: 14),
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          children: [
            headline(
              mutual
                  ? (onlySaved ? 'Saved matches' : 'Mutual matches')
                  : onlySaved
                  ? 'Saved offers'
                  : highlight != null
                  ? 'More on campus'
                  : filtered || query.isNotEmpty
                  ? 'Matching skills'
                  : 'Skills on campus',
              narrow ? 22 : 25,
            ),
            Tooltip(
              message: 'Sort offers',
              child: TextButton.icon(
                onPressed: chooseOrder,
                icon: const Icon(Icons.sort_rounded, size: 18),
                label: Text(order.label),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
            ),
          ],
        ),
        if (!mutual)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: openMatches,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(matchLabel),
            ),
          ),
        if (mutual && offers.isEmpty)
          _noSwapMatches(c, _swaps)
        else if (offers.isEmpty)
          empty(
            'No offers here yet',
            onlySaved
                ? 'Tap a bookmark to save an offer.'
                : 'Try another category or clear your filters.',
          ),
        if (mutual && offers.isNotEmpty) ...[
          sub(
            'You each offer a skill the other wants. Tap their skill to see the full offer.',
          ),
          gap,
        ],
        if (mutual)
          for (final o in items) ...[
            _SwapMatchCard(o, _swaps.byOffer[o['id']]!),
            gap,
          ]
        else
          for (final (i, o) in items.indexed)
            Material(
              color: c.card,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? 27 : 0),
                bottom: Radius.circular(i == items.length - 1 ? 27 : 0),
              ),
              child: col([
                if (i > 0) Divider(height: 1, color: c.line),
                OfferCard(
                  o,
                  showTime: order == OfferSort.shortest,
                  showStudent:
                      section != 0 ||
                      filtered ||
                      query.isNotEmpty ||
                      order != OfferSort.newest,
                ),
              ]),
            ),
      ], top: 18),
    );
  }
}

Widget _saveOffer(BuildContext c, RowData o) {
  final saved = store.saved(o['id']);
  return IconButton(
    tooltip: saved ? 'Remove saved offer' : 'Save offer',
    onPressed: () => act(c, 'save', {'id': o['id'], 'value': !saved}),
    icon: Icon(
      saved ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
      size: 22,
    ),
  );
}

class OfferCard extends StatelessWidget {
  const OfferCard(
    this.o, {
    super.key,
    this.showTime = false,
    this.showStudent = false,
  });
  final bool showTime;
  final bool showStudent;
  final RowData o;
  @override
  Widget build(BuildContext c) {
    final p = store.profile(o['owner']);
    final count = store.reviews(p['id']).length;
    final details = [
      if (!showStudent) p['name'] as String,
      for (final m in o['modes']) m == 'paid' ? money(o['price']) : labels[m]!,
      if (!showStudent && count > 0) '★ ${store.rating(p['id'])} ($count)',
    ];
    return InkWell(
      onTap: () => go(c, OfferDetail(o['id'])),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
        child: Row(
          children: [
            _leadingPhoto(p, 44),
            Expanded(
              child: col([
                title(o['title'], 16),
                const SizedBox(height: 3),
                if (showStudent) ...[
                  sub("${p['name']} · ${p['department']}, ${p['year']}", 13),
                  sub(
                    count == 0
                        ? 'New on campus'
                        : "★ ${store.rating(p['id'])} ($count ${count == 1 ? 'review' : 'reviews'})",
                    13,
                  ),
                  const SizedBox(height: 3),
                ],
                sub(details.join(' · '), 13),
                if (showTime && o['minutes'] != null)
                  sub('Estimated time · ${duration(o['minutes'])}'),
              ]),
            ),
            _saveOffer(c, o),
          ],
        ),
      ),
    );
  }
}

Widget thumb(RowData o, {double width = 72, double height = 88}) {
  if (o['art'] == 'poster' || o['art'] == 'video') {
    return SizedBox(
      width: width,
      height: height,
      child: illustration(o['art'] == 'poster' ? 'poster' : 'film', width),
    );
  }
  final file = switch (o['art']) {
    'math' => 'Math',
    _ => '',
  };
  if (file != '') {
    return art('1_161_Thumb${file}72X881.png', w: width, h: height);
  }
  return Builder(
    builder: (c) => Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.cool,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        [
          Icons.brush_outlined,
          Icons.code,
          Icons.photo_camera_outlined,
          Icons.chat_outlined,
          Icons.school_outlined,
          Icons.movie_outlined,
          Icons.music_note,
          Icons.edit_note,
          Icons.work_outline,
          Icons.sports,
          Icons.palette_outlined,
          Icons.apps,
        ][categories.contains(o['category'])
            ? categories.indexOf(o['category'])
            : categories.length - 1],
        size: 30,
        color: c.colors.primary,
      ),
    ),
  );
}
