part of '../main.dart';

class Messages extends StatefulWidget {
  const Messages({super.key});
  @override
  State<Messages> createState() => _MessagesState();
}

class _MessagesState extends State<Messages> {
  String query = '';
  @override
  Widget build(BuildContext c) {
    final deals = store.rows('deals').where((d) {
      final words = [
        store.peer(d)['name'],
        d['terms']['title'],
        ...store.thread(d['id']).map((m) => m['body']),
      ].join(' ');
      return words.toLowerCase().contains(query.toLowerCase());
    }).toList();
    return scroll([
      headline('Messages', 36),
      space,
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: const InputDecoration(
          hintText: 'Search loaded messages',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      space,
      if (deals.isEmpty)
        empty('No conversations', 'A chat opens with each request.'),
      if (deals.isNotEmpty)
        panel(
          col([
            for (final d in deals) ...[
              if (d != deals.first) Divider(height: 1, color: c.line),
              Builder(
                builder: (c) {
                  final p = store.peer(d), ms = store.thread(d['id']);
                  final unread = store.unreadCount(d, ms);
                  return InkWell(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 14,
                      ),
                      child: Row(
                        children: [
                          _leadingPhoto(p, 47),
                          Expanded(
                            child: col([
                              Row(
                                children: [
                                  Expanded(child: title(p['name'], 16)),
                                  sub(dateLabel(d['updated']), 10),
                                ],
                              ),
                              sub(d['terms']['title'], 13),
                              if (ms.isNotEmpty)
                                Text(
                                  ms.last['body'],
                                  style: style(
                                    14,
                                    c: unread > 0
                                        ? c.colors.onSurface
                                        : c.muted,
                                    w: unread > 0
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ]),
                          ),
                          if (unread > 0)
                            Badge(
                              backgroundColor: orange,
                              label: Text('$unread'),
                            ),
                        ],
                      ),
                    ),
                    onTap: () => go(c, Chat(d['id'])),
                  );
                },
              ),
            ],
          ]),
          pad: 0,
        ),
      gap,
      panel(
        txt(
          'Tap the deal at the top of a chat to review the terms together.',
          13,
        ),
        color: c.cool,
      ),
    ]);
  }
}

class Chat extends StatefulWidget {
  const Chat(this.id, {super.key, this.fromDeal = false});
  final String id;
  final bool fromDeal;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> with Inputs {
  int through = 0, failures = 0, pausedThrough = 0;
  bool markingRead = false;
  Timer? retry;
  bool sending = false, loading = false;

  @override
  void dispose() {
    retry?.cancel();
    super.dispose();
  }

  // Keep only one acknowledgement in flight. A failed write must not
  // advance the confirmed message ID or trigger a tight rebuild loop.
  void markRead(int id) {
    if (id <= through ||
        id <= pausedThrough ||
        markingRead ||
        retry != null ||
        store.busy) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route?.isCurrent != true) return;
    markingRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (store.busy || !route!.isCurrent) {
        markingRead = false;
        return;
      }
      try {
        await store.change('seen', {'id': widget.id, 'through': id});
        through = id;
        failures = 0;
      } catch (_) {
        if (!mounted) return;
        if (failures < 3) {
          retry = Timer(Duration(seconds: 2 << failures), () {
            setState(() => retry = null);
          });
          failures++;
        } else {
          pausedThrough = id;
          failures = 0;
          toast(
            context,
            'Couldn’t mark messages as read. Reopen this chat to retry.',
          );
        }
      } finally {
        if (mounted) setState(() => markingRead = false);
      }
    });
  }

  Future<void> earlier() async {
    setState(() => loading = true);
    try {
      await store.older(widget.id);
    } catch (e) {
      if (mounted) toast(context, humanError(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> send() async {
    final msg = value('msg');
    if (msg.isEmpty || sending) return;
    sending = true;
    final id = await act(context, 'message', {'id': widget.id, 'body': msg});
    if (mounted && id != null && value('msg') == msg) input('msg').clear();
    sending = false;
  }

  @override
  Widget build(BuildContext c) => watch(() {
    final d = store.deal(widget.id),
        p = store.peer(d),
        ms = store.thread(widget.id).reversed.toList();
    final unread = ms
        .where((m) => m['author'] != store.me && !m['seen'])
        .firstOrNull;
    if (unread != null) markRead(unread['id']);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            _leadingPhoto(p, 38),
            Expanded(
              child: col([
                title(p['name'], 16),
                if ((p['department'] as String?)?.isNotEmpty == true)
                  Text(
                    p['department'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(12, c: c.muted),
                  ),
              ]),
            ),
          ],
        ),
        actions: [reportAction(c, p)],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
              child: panel(
                Row(
                  children: [
                    Expanded(
                      child: col([
                        title(d['terms']['title'], 14),
                        sub(status(d)),
                      ]),
                    ),
                    badge(d['terms']['mode']),
                    hgap,
                    const Icon(Icons.chevron_right),
                  ],
                ),
                pad: 12,
                tap: () => widget.fromDeal
                    ? Navigator.pop(c)
                    : go(c, DealPage(widget.id, fromChat: true)),
              ),
            ),
            Expanded(
              child: ms.isEmpty
                  ? empty(
                      'Start a conversation',
                      'Your agreed terms stay pinned above.',
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(18),
                      itemCount:
                          ms.length + (store.hasOlder(widget.id) ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i == ms.length) {
                          return TextButton(
                            onPressed: loading ? null : earlier,
                            child: Text(
                              loading ? 'Loading…' : 'Load older messages',
                            ),
                          );
                        }
                        final m = ms[i], own = m['author'] == store.me;
                        return Align(
                          alignment: own
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: math.min(
                                MediaQuery.sizeOf(c).width * .76,
                                340,
                              ),
                            ),
                            margin: const EdgeInsets.only(bottom: 11),
                            child: panel(
                              col([
                                SelectableText(
                                  m['body'],
                                  style: style(
                                    15,
                                    c: own
                                        ? c.colors.onPrimary
                                        : c.colors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                txt(
                                  dateLabel(m['created']),
                                  10,
                                  FontWeight.w400,
                                  own
                                      ? c.colors.onPrimary.withValues(
                                          alpha: .78,
                                        )
                                      : c.muted,
                                ),
                              ]),
                              color: own ? c.colors.primary : c.card,
                              pad: 13,
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (d['peer_closed'] == true)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'This account is closed. You can still read past messages.',
                ),
              )
            else if (d['status'] != 'cancelled')
              Container(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(30),
                ),
                padding: const EdgeInsets.fromLTRB(5, 4, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input('msg'),
                        maxLength: 1200,
                        maxLines: 3,
                        minLines: 1,
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Write a message…',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                    hgap,
                    IconButton.filled(
                      tooltip: 'Send message',
                      onPressed: send,
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  });
}
