part of '../main.dart';

mixin Inputs<T extends StatefulWidget> on State<T> {
  final controls = <String, TextEditingController>{};
  TextEditingController input(String name, [Object? value]) =>
      controls.putIfAbsent(
        name,
        () => TextEditingController(text: value?.toString() ?? ''),
      );
  String value(String name) => input(name).text.trim();
  int minutes(String name) => int.tryParse(value(name)) ?? 0;
  int price() {
    final text = value('price').replaceAll(',', '.');
    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) return 0;
    final cents = (double.parse(text) * 100).round();
    return cents > 100000000 ? 0 : cents;
  }

  @override
  void dispose() {
    for (final c in controls.values) {
      c.dispose();
    }
    super.dispose();
  }
}

class ProfileForm extends StatefulWidget {
  const ProfileForm({this.edit = false, super.key});
  final bool edit;
  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> with Inputs {
  late final RowData p = widget.edit ? store.profile(store.me) : {};
  Uint8List? preview;
  bool removed = false, picking = false, saving = false;
  bool get hasPhoto => preview != null || (!removed && p['photo_id'] != null);

  Future<void> pickPhoto() async {
    setState(() => picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 300,
        maxHeight: 300,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      if (await file.length() > 400000) throw 'Choose a smaller PNG or JPEG.';
      final bytes = await profileThumbnail(await file.readAsBytes());
      if (mounted) {
        setState(() {
          preview = bytes;
          removed = false;
        });
      }
    } catch (e) {
      if (mounted) {
        toast(
          context,
          e is String ? e : 'Could not open this picture. Try a PNG or JPEG.',
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Widget pictureEditor() {
    final name = input('name', p['name']);
    return Column(
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: name,
          builder: (_, value, _) {
            final draft = {
              ...p,
              'name': value.text,
              if (removed) 'photo_id': null,
            };
            return preview == null
                ? avatar(draft, 88)
                : _photoCircle(preview!, 88, _initials(draft, 88));
          },
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: picking || saving ? null : pickPhoto,
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: Text(
                picking
                    ? 'Opening…'
                    : hasPhoto
                    ? 'Change photo'
                    : 'Add photo',
              ),
            ),
            if (hasPhoto)
              TextButton(
                onPressed: picking || saving
                    ? null
                    : () => setState(() {
                        preview = null;
                        removed = p['photo_id'] != null;
                      }),
                child: Text(
                  'Remove',
                  style: TextStyle(color: context.colors.error),
                ),
              ),
          ],
        ),
        sub('Optional · Visible to other members'),
      ],
    );
  }

  Future<void> save() async {
    if (value('name').length < 2 ||
        value('department').length < 2 ||
        value('year').isEmpty) {
      toast(context, 'Add your name, department and year.');
      return;
    }
    setState(() => saving = true);
    final changed = preview != null || removed;
    final id = await act(context, changed ? 'profile_with_photo' : 'profile', {
      for (final f in controls.keys) f: value(f),
      if (changed) ...{
        'photo_id': p['photo_id'],
        'photo': preview == null ? null : base64Encode(preview!),
      },
    });
    if (!mounted) return;
    setState(() => saving = false);
    if (id != null && widget.edit) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: widget.edit
        ? bar('Edit profile')
        : AppBar(title: const Text('Create your profile')),
    body: scroll([
      pictureEditor(),
      space,
      labelled(
        'Full name',
        field(input('name', p['name']), 'Full name', limit: 56),
      ),
      labelled(
        'Department',
        field(
          input('department', p['department']),
          'Your department',
          limit: 64,
        ),
      ),
      labelled(
        'Year',
        field(input('year', p['year']), 'e.g. 2nd year', limit: 20),
      ),
      labelled(
        'About you',
        field(
          input('bio', p['bio']),
          'What do you like to learn or teach?',
          lines: 3,
          limit: 360,
        ),
      ),
      button('Save profile', picking || saving ? null : save),
      if (!widget.edit)
        TextButton(onPressed: store.leave, child: const Text('Sign out')),
    ]),
  );
}

class OfferForm extends StatefulWidget {
  const OfferForm({super.key, this.existing});
  final RowData? existing;
  @override
  State<OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<OfferForm> with Inputs {
  late final RowData o = widget.existing ?? {};
  late String category = o['category'] ?? 'Design';
  late final modes = Set<String>.from(o['modes'] ?? ['swap']);
  List<String> images = [];
  bool loading = false;
  @override
  void initState() {
    super.initState();
    if ((o['samples'] ?? 0) > 0) load();
  }

  Future<void> load() async {
    loading = true;
    try {
      images = List<String>.from(await store.call('samples', {'id': o['id']}));
    } catch (_) {
      if (mounted) {
        toast(context, 'Could not load samples. Reopen to edit.');
        Navigator.pop(context);
      }
      return;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> add() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 950,
        maxHeight: 950,
        imageQuality: 72,
      );
      if (x == null) return;
      if (await x.length() > 400000) {
        throw 'Choose a smaller photo (under 400 KB).';
      }
      final bytes = await x.readAsBytes();
      await validatePhoto(bytes);
      if (mounted) setState(() => images.add(base64Encode(bytes)));
    } catch (e) {
      if (mounted) {
        toast(context, e is String ? e : 'Could not open the image.');
      }
    }
  }

  Future<void> save() async {
    if (value('title').length < 3 ||
        value('description').length < 5 ||
        modes.isEmpty ||
        minutes('minutes') < 1 ||
        minutes('minutes') > 1440 ||
        (modes.contains('paid') && price() <= 0) ||
        (modes.contains('swap') && value('wanted').isEmpty)) {
      toast(
        context,
        'Add a title, description, method and valid terms. Use 1–1440 minutes.',
      );
      return;
    }
    final id = await act(context, 'offer', {
      if (o.isNotEmpty) ...{'id': o['id'], 'revision': o['revision']},
      'category': category,
      'modes': modes.toList(),
      'images': images,
      'minutes': minutes('minutes'),
      'title': value('title'),
      'description': value('description'),
      'price': modes.contains('paid') ? price() : 0,
      'wanted': modes.contains('swap') ? value('wanted') : '',
    });
    if (mounted && id != null) {
      toast(context, 'Your skill is published.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: bar(o.isEmpty ? 'Offer a skill' : 'Edit your skill'),
    body: scroll([
      labelled(
        'What can you help with?',
        field(
          input('title', o['title']),
          'Video editing (Reels, TikTok)',
          limit: 80,
        ),
      ),
      labelled(
        'Category',
        Wrap(
          spacing: 6,
          runSpacing: 7,
          children: [
            for (final cat in categories)
              pill(cat, category == cat, () => setState(() => category = cat)),
          ],
        ),
      ),
      labelled(
        'Description',
        field(
          input('description', o['description']),
          'Describe what you can offer',
          lines: 3,
          limit: 600,
        ),
      ),
      title('How do you want to be paid back?', 15),
      sub('Choose one or more ways to work.'),
      gap,
      for (final m in labels.keys) ...[
        panel(
          Row(
            children: [
              Icon(
                modes.contains(m) ? Icons.check_circle : Icons.circle_outlined,
                color: modes.contains(m) ? green : c.muted,
              ),
              hgap,
              badge(m),
            ],
          ),
          outline: modes.contains(m) ? green : c.line,
          pad: 13,
          radius: 15,
          tap: () => setState(() {
            if (!modes.remove(m)) modes.add(m);
          }),
        ),
        const SizedBox(height: 7),
      ],
      gap,
      if (modes.contains('swap')) ...[
        labelled(
          'What would you like in return?',
          col([
            field(
              input('wanted', o['wanted']),
              'Poster design, photography',
              limit: 150,
            ),
            sub(
              'Separate skills with commas to help students find mutual matches.',
            ),
          ]),
        ),
      ],
      if (modes.contains('paid'))
        labelled(
          'Starting price in Turkish lira',
          field(input('price', (o['price'] ?? 0) / 100), '300', number: true),
        ),
      labelled(
        'Estimated time in minutes',
        field(input('minutes', o['minutes'] ?? 60), '60', number: true),
      ),
      title('Work samples', 15),
      sub('Up to 4 PNG or JPEG images · 950 × 950 pixels and 400 KB each'),
      gap,
      Wrap(
        spacing: 7,
        runSpacing: 6,
        children: [
          for (int i = 0; i < images.length; i++)
            Stack(
              children: [
                galleryImage(images[i], size: 84),
                IconButton.filled(
                  onPressed: () => setState(() => images.removeAt(i)),
                  icon: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
          if (images.length < 4 && !loading)
            IconButton.outlined(
              onPressed: add,
              tooltip: 'Add photo',
              icon: const Icon(Icons.add_photo_alternate_outlined),
            ),
        ],
      ),
      space,
      button(
        o.isEmpty ? 'Publish my skill' : 'Save changes',
        loading ? null : save,
      ),
      if (o.isNotEmpty)
        TextButton(
          onPressed: () async {
            if (!await confirm(
                  c,
                  'Archive this offer? Existing deals stay available.',
                  'Archive',
                ) ||
                !c.mounted) {
              return;
            }
            final result = await act(c, 'archive', {
              'id': o['id'],
              'revision': o['revision'],
            });
            if (result != null && c.mounted) Navigator.pop(c);
          },
          child: const Text('Archive skill'),
        ),
    ]),
  );
}

class Proposal extends StatefulWidget {
  const Proposal(
    this.offer, {
    super.key,
    this.existing,
    this.initial,
    this.swapOffer,
    this.question = false,
  });
  final RowData offer;
  final RowData? existing;
  final String? initial;
  final RowData? swapOffer;
  final bool question;
  @override
  State<Proposal> createState() => _ProposalState();
}

class _ProposalState extends State<Proposal> with Inputs {
  late final RowData o = widget.offer, t = widget.existing?['terms'] ?? {};
  late final modes = <String>{
    ...List<String>.from(o['modes']),
    if (t['mode'] != null) t['mode'],
  };
  late String mode = t['mode'] ?? widget.initial ?? modes.first;
  late final deadline = DeadlineDraft(t);
  bool preview = false;
  RowData terms() => {
    'mode': mode,
    'give': value('give'),
    'description': value('description'),
    'minutes': minutes('minutes'),
    'effort': mode == 'swap' ? minutes('effort') : 60,
    'price': mode == 'paid' ? price() : 0,
    'deadline_at': deadline.instant!.toUtc().toIso8601String(),
    'place': value('place'),
    'title': t['title'] ?? o['title'],
  };
  Future<void> submit() async {
    final problem = deadline.error(DateTime.now());
    if (problem != null) {
      if (preview) setState(() => preview = false);
      toast(context, problem);
      return;
    }
    if (!preview) {
      if (value('description').length < 3 ||
          value('place').isEmpty ||
          minutes('minutes') < 1 ||
          minutes('minutes') > 1440 ||
          (mode == 'paid' && price() < 1) ||
          (mode == 'swap' &&
              (value('give').length < 2 ||
                  minutes('effort') < 1 ||
                  minutes('effort') > 1440))) {
        toast(
          context,
          'Complete the terms. Use 1–1440 minutes for each time estimate.',
        );
        return;
      }
      setState(() => preview = true);
      return;
    }
    final edit = widget.existing;
    final id = await act(context, edit == null ? 'request' : 'revise', {
      ...terms(),
      'offer': o['id'],
      'approve': !widget.question,
      if (edit != null) ...{'id': edit['id'], 'revision': edit['revision']},
    });
    if (!mounted || id == null) return;
    if (edit != null) {
      Navigator.pop(context);
      return;
    }
    if (store.rows('deals').any((d) => d['id'] == id)) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => widget.question ? Chat(id) : DealPage(id),
        ),
      );
    } else {
      toast(context, 'Request saved. Refresh Requests to see it.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext c) => watch(() {
    if (widget.existing == null && o['id'] != null) {
      final live = store.activeOffer(o['id']);
      if (live == null) return unavailableOffer();
      if (o['revision'] != live['revision']) {
        return unavailableOffer(changed: true);
      }
      final own = widget.swapOffer;
      if (own != null && mode == 'swap') {
        final source = store.activeOffer(own['id']);
        if (source == null || source['revision'] != own['revision']) {
          return Scaffold(
            appBar: bar('Propose swap'),
            body: scroll([
              title('Your offer has changed.'),
              gap,
              sub('Go back to Matches to review available swaps.'),
            ]),
          );
        }
      }
    }
    return form(c);
  });

  Widget form(BuildContext c) {
    final name = firstName(
      widget.existing == null
          ? store.profile(o['owner'])
          : store.peer(widget.existing!),
    );
    final isHelper = widget.existing?['helper'] == store.me;
    return Scaffold(
      appBar: bar(
        preview
            ? 'Review the deal'
            : widget.existing != null
            ? 'Suggest changes'
            : widget.question
            ? 'Message $name'
            : 'Request from $name',
      ),
      body: scroll([
        Center(child: sub('Step ${preview ? 2 : 1} of 2')),
        gap,
        LinearProgressIndicator(
          value: preview ? 1 : .5,
          backgroundColor: c.line,
          borderRadius: BorderRadius.circular(6),
        ),
        space,
        if (preview) ...[
          Summary(terms(), isHelper, name),
          space,
          sub(
            widget.question
                ? 'This opens a request and a private chat. Neither student has agreed yet.'
                : 'You are approving these terms. The deal starts only when both students agree.',
          ),
          gap,
          button(
            widget.question
                ? 'Open conversation'
                : widget.existing != null
                ? 'Send revised terms'
                : 'Agree and send request',
            submit,
          ),
          TextButton(
            onPressed: () => setState(() => preview = false),
            child: const Text('Edit details'),
          ),
        ] else ...[
          title(t['title'] ?? o['title']),
          gap,
          labelled(
            widget.question
                ? 'Your question'
                : isHelper
                ? 'What will you provide?'
                : 'What do you need?',
            field(
              input('description', t['description']),
              'Describe the task',
              lines: 3,
              limit: 300,
            ),
          ),
          title('How would you like to work?', 15),
          gap,
          for (final m in modes) ...[
            panel(
              Row(
                children: [
                  Icon(
                    mode == m
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 22,
                    color: mode == m ? c.colors.primary : c.muted,
                  ),
                  hgap,
                  Expanded(
                    child: col([
                      title(labels[m]!, 14),
                      sub(switch (m) {
                        _ when !o['modes'].contains(m) =>
                          'Available for this request only',
                        'swap' => 'Exchange skills directly',
                        'hours' => 'Spend credits earned from any student',
                        'paid' =>
                          'From ${money(o['price'])} · arrange directly',
                        _ => 'No payment or exchange',
                      }),
                    ]),
                  ),
                ],
              ),
              pad: 13,
              radius: 16,
              outline: mode == m ? green : c.line,
              tap: () => setState(() => mode = m),
            ),
            const SizedBox(height: 8),
          ],
          gap,
          if (mode == 'swap') ...[
            labelled(
              isHelper
                  ? 'What do you want in return?'
                  : 'What can you offer $name?',
              field(
                input('give', t['give'] ?? widget.swapOffer?['title']),
                o['wanted'] == '' ? 'A skill in return' : o['wanted'],
                limit: 120,
              ),
            ),
            labelled(
              'Requester’s effort in minutes',
              field(
                input(
                  'effort',
                  t['effort'] ?? widget.swapOffer?['minutes'] ?? 60,
                ),
                '60',
                number: true,
              ),
            ),
          ],
          if (mode == 'paid')
            labelled(
              'Price in Turkish lira',
              field(
                input(
                  'price',
                  (t['mode'] == 'paid' ? t['price'] : o['price']) / 100,
                ),
                '300',
                number: true,
              ),
            ),
          if (mode == 'hours') ...[
            sub(
              'Requester reserves this amount on agreement. You have ${duration(store.state['wallet']['available'])} available.',
            ),
            gap,
          ],
          labelled(
            mode == 'hours'
                ? 'Skill Minutes to transfer'
                : 'Helper’s effort in minutes',
            field(
              input('minutes', t['minutes'] ?? o['minutes']),
              '60',
              number: true,
            ),
          ),
          _DeadlineFields(deadline, t['deadline'], () => setState(() {})),
          labelled(
            'Where?',
            field(
              input('place', t['place'] ?? 'Online'),
              'Location or online',
              limit: 80,
            ),
          ),
          button('Next: review the deal', submit),
        ],
      ]),
    );
  }
}
