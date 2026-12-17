part of '../main.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  void tab(int i) {
    if (i == 2) {
      go(context, const OfferForm());
    } else {
      setState(() => index = i);
    }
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
                color: peach,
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
                  Explore(tab),
                  Requests(key: const ValueKey("requests")),
                  const SizedBox(),
                  Messages(key: const ValueKey("messages")),
                  Profile(tab),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: art('1_161_Divider.svg', w: 390, h: 1),
                ),
                Row(
                  children: [
                    for (int i = 0; i < 5; i++)
                      Expanded(
                        child: InkWell(
                          onTap: () => tab(i),
                          child: col([
                            if (i == 2)
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  art('1_161_Button.svg', w: 48, h: 48),
                                  art('1_161_Plus.svg', w: 24, h: 24),
                                ],
                              )
                            else ...[
                              SizedBox(
                                height: 34,
                                child: Center(
                                  child: Badge(
                                    isLabelVisible:
                                        (i == 1 && store.hasOfferNotices) ||
                                        i == 3 &&
                                            store
                                                .rows('messages')
                                                .any(
                                                  (m) =>
                                                      !m['seen'] &&
                                                      m['author'] != store.me,
                                                ),
                                    backgroundColor: orange,
                                    child: art(
                                      '1_161_Icon${[5, 6, 0, 7, 8][i]}.svg',
                                      w: 21,
                                      h: 21,
                                      color: index == i
                                          ? navy
                                          : const Color(0xff9aa0ae),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            FittedBox(
                              child: txt(
                                [
                                  'Explore',
                                  'Requests',
                                  'Offer',
                                  'Messages',
                                  'Profile',
                                ][i],
                                11,
                                index == i ? FontWeight.w600 : FontWeight.w500,
                                index == i || i == 2 ? navy : muted,
                              ),
                            ),
                          ], center: true),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Explore extends StatefulWidget {
  const Explore(this.tab, {super.key});
  final ValueChanged<int> tab;
  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  String query = '', filter = 'all', cat = '', department = '';
  int stars = 0;
  Future<void> filters() async {
    String dept = department;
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
            title('Filter students', 20),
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
                stars = rating;
              });
              Navigator.pop(ctx);
            }),
          ]),
        ),
      ),
    );
  }

  bool onlySaved = false;
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final p = store.profile(store.me);
    final offers = store.rows('offers').where((o) {
      final owner = store.profile(o['owner']);
      final match = [
        o['title'],
        o['category'],
        o['description'],
        o['wanted'],
        owner['name'],
        owner['department'],
      ].join(' ').toLowerCase().contains(query.trim().toLowerCase());
      return (department.isEmpty || owner['department'] == department) &&
          (stars == 0 ||
              (double.tryParse(store.rating(owner['id'])) ?? 0) >= stars) &&
          o['active'] &&
          o['owner'] != store.me &&
          match &&
          (filter == 'all' || o['modes'].contains(filter)) &&
          (cat.isEmpty || o['category'] == cat) &&
          (!onlySaved || store.saved(o['id']));
    }).toList();
    return RefreshIndicator(
      onRefresh: () => store.refresh(silent: true),
      child: scroll([
        Row(
          children: [
            art('1_161_SkillmateSymbol1.png', w: 26, h: 20),
            const SizedBox(width: 7),
            title('SkillMate', 20),
            const Spacer(),
            IconButton(
              tooltip: 'Saved offers',
              onPressed: () => setState(() => onlySaved = !onlySaved),
              icon: Icon(
                onlySaved ? Icons.favorite : Icons.favorite_outline,
                color: onlySaved ? orange : navy,
                size: 21,
              ),
            ),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                minimumSize: const Size(36, 36),
              ),
              tooltip: store.hasOfferNotices
                  ? 'Unread offer updates'
                  : 'My requests',
              onPressed: () => widget.tab(1),
              icon: Badge(
                isLabelVisible: store.hasOfferNotices,
                backgroundColor: orange,
                child: art('1_161_Notifications.svg', w: 20, h: 22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        title('Hi ${firstName(p)}, what do you need help with today?', 21),
        gap,
        TextField(
          controller: search,
          onChanged: (s) => setState(() => query = s),
          style: style(14),
          decoration: InputDecoration(
            hintText: 'Search skills, e.g. “poster design”',
            hintStyle: style(13, c: muted),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(14),
              child: art('1_161_SearchIcon.svg', w: 19, h: 19),
            ),
            suffixIcon: query.isEmpty
                ? IconButton(
                    tooltip: 'Filter students',
                    onPressed: filters,
                    icon: Icon(
                      Icons.tune,
                      size: 19,
                      color: stars == 0 && department.isEmpty ? muted : orange,
                    ),
                  )
                : IconButton(
                    onPressed: () {
                      search.clear();
                      setState(() => query = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
            enabledBorder: border(
              Colors.white,
            ).copyWith(borderRadius: BorderRadius.circular(28)),
            focusedBorder: border(
              blue,
            ).copyWith(borderRadius: BorderRadius.circular(28)),
          ),
        ),
        gap,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final m in ['all', 'swap', 'paid', 'free', 'hours'])
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: pill(
                    m == 'hours' ? 'Hours' : labels[m] ?? 'All',
                    filter == m,
                    () => setState(() => filter = m),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 17),
        SizedBox(
          height: 83,
          child: LayoutBuilder(
            builder: (_, box) {
              final width = math.max(58.0, box.maxWidth / 5.24);
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, _) => SizedBox(
                  width: (box.maxWidth - 5 * width).clamp(12, 80) / 4,
                ),
                itemBuilder: (_, i) => SizedBox(
                  width: width,
                  child: InkWell(
                    onTap: () => setState(
                      () => cat = cat == categories[i] ? '' : categories[i],
                    ),
                    child: col([
                      Container(
                        height: 54,
                        width: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: [
                            const Color(0xffcfe5ff),
                            peach,
                            mint,
                            ice,
                            mint,
                          ][i % 5],
                          borderRadius: BorderRadius.circular(16),
                          border: cat == categories[i]
                              ? Border.all(color: navy, width: 2)
                              : null,
                        ),
                        child: i < 5
                            ? art(
                                '1_161_Icon${i == 0 ? '' : i}.svg',
                                w: 27,
                                h: 27,
                              )
                            : Icon(
                                [
                                  Icons.movie_outlined,
                                  Icons.music_note,
                                  Icons.edit_note,
                                  Icons.work_outline,
                                  Icons.sports,
                                  Icons.palette_outlined,
                                  Icons.apps,
                                ][i - 5],
                                color: navy,
                              ),
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        child: txt(categories[i], 11.5, FontWeight.w500),
                      ),
                    ], center: true),
                  ),
                ),
              );
            },
          ),
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: title(
                onlySaved
                    ? 'Saved offers'
                    : cat.isNotEmpty
                    ? cat
                    : query.isEmpty && filter == 'all'
                    ? 'Skills on campus'
                    : 'Matching skills',
                16,
              ),
            ),
            if (department.isNotEmpty ||
                stars > 0 ||
                cat.isNotEmpty ||
                query.isNotEmpty ||
                filter != 'all' ||
                onlySaved)
              TextButton(
                onPressed: () {
                  search.clear();
                  setState(() {
                    query = '';
                    cat = '';
                    onlySaved = false;
                    department = '';
                    stars = 0;
                    filter = 'all';
                  });
                },
                child: const Text('Reset'),
              ),
          ],
        ),
        gap,
        if (offers.isEmpty)
          empty(
            'No offers here yet',
            onlySaved
                ? 'Tap a heart to save an offer.'
                : 'Try another category or clear your filters.',
          ),
        for (final o in offers) ...[OfferCard(o), const SizedBox(height: 8)],
      ], top: 8),
    );
  }
}

class OfferCard extends StatelessWidget {
  const OfferCard(this.o, {super.key});
  final RowData o;
  @override
  Widget build(BuildContext c) {
    final p = store.profile(o['owner']);
    final saved = store.saved(o['id']);
    final count = store.reviews(p['id']).length;
    return panel(
      Row(
        children: [
          thumb(o),
          const SizedBox(width: 13),
          Expanded(
            child: col([
              Row(
                children: [
                  Expanded(child: txt(o['title'], 14.5, FontWeight.w600)),
                  Semantics(
                    button: true,
                    label: saved ? 'Remove saved offer' : 'Save offer',
                    child: InkWell(
                      onTap: () =>
                          act(c, 'save', {'id': o['id'], 'value': !saved}),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: saved
                            ? const Icon(
                                Icons.favorite,
                                size: 17,
                                color: orange,
                              )
                            : art('1_161_SaveHeart.svg', w: 16, h: 16),
                      ),
                    ),
                  ),
                ],
              ),
              sub(
                '${firstName(p)} ${p['name'].toString().trim().split(' ').last.characters.first}. · ${p['department'] == 'Visual Communication Design' ? 'VCD' : p['department']}, ${p['year']}',
                11.5,
              ),
              Row(
                children: [
                  art('1_161_Star.svg', w: 12, h: 12),
                  const SizedBox(width: 4),
                  txt(
                    count == 0
                        ? 'New on campus'
                        : '${store.rating(p['id'])}  ($count reviews)',
                    11.5,
                    FontWeight.w500,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              methods(o),
            ]),
          ),
        ],
      ),
      pad: 12,
      tap: () => go(c, OfferDetail(o['id'])),
    );
  }
}

Widget thumb(RowData o, {double width = 72, double height = 88}) {
  final file = switch (o['art']) {
    'poster' => 'Poster',
    'math' => 'Math',
    'video' => 'Video',
    _ => '',
  };
  if (file != '') {
    return art('1_161_Thumb${file}72X881.png', w: width, h: height);
  }
  return Container(
    width: width,
    height: height,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: ice,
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
      ][categories.indexOf(o['category'])],
      size: 30,
      color: blue,
    ),
  );
}
