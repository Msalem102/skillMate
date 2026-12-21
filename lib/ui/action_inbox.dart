part of '../main.dart';

class ActionInbox extends StatelessWidget {
  const ActionInbox({super.key});

  @override
  Widget build(BuildContext c) => watch(() {
    final items = store.pendingActions.toList();
    final pendingIds = {for (final item in items) item.deal['id']};
    // Keep unread listing edits accessible from the bell without counting
    // them as approvals or showing the same deal twice.
    final notices = store
        .rows('deals')
        .where(
          (d) => d['offer_notice'] != null && !pendingIds.contains(d['id']),
        );

    return Scaffold(
      appBar: bar('Action inbox'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => store.refresh(silent: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            children: [
              if (store.offline) ...[
                panel(
                  txt(
                    'Offline · Showing the last update. Pull down to retry.',
                    13,
                  ),
                  color: c.warm,
                ),
                gap,
              ],
              if (items.isNotEmpty) ...[
                title('Waiting for you (${items.length})', 20),
                const SizedBox(height: 4),
                sub('Open a deal to review the details and respond.', 13),
                space,
                for (final item in items) ...[
                  _InboxCard(item.deal, action: item.action),
                  gap,
                ],
              ] else if (notices.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 64),
                  child: col([
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: c.success,
                      child: Icon(
                        Icons.done_all_rounded,
                        color: c.colors.onTertiaryContainer,
                        size: 32,
                      ),
                    ),
                    space,
                    title('Nothing waiting for you', 18),
                    gap,
                    Text(
                      'New requests, proposed changes and confirmations will appear here.',
                      textAlign: TextAlign.center,
                      style: style(14, c: c.muted),
                    ),
                  ], center: true),
                ),
              if (notices.isNotEmpty) ...[
                title('Offer updates', 18),
                gap,
                for (final d in notices) ...[_InboxCard(d), gap],
              ],
            ],
          ),
        ),
      ),
    );
  });
}

class _InboxCard extends StatelessWidget {
  const _InboxCard(this.deal, {this.action});
  final RowData deal;
  final DealAction? action;

  @override
  Widget build(BuildContext c) {
    final peer = store.peer(deal);
    final terms = deal['terms'];
    final name = firstName(peer);
    final prompt = switch (action) {
      DealAction.request => (
        icon: Icons.description_outlined,
        label: 'Review request',
        background: c.cool,
        foreground: c.colors.onSecondaryContainer,
        detail: '$name agreed to the proposed terms.',
      ),
      DealAction.revision => (
        icon: Icons.edit_note_rounded,
        label: 'Review changes',
        background: c.cool,
        foreground: c.colors.onSecondaryContainer,
        detail: '$name agreed to version ${deal['revision']}.',
      ),
      DealAction.completion => (
        icon: Icons.task_alt_rounded,
        label: 'Check completion',
        background: c.success,
        foreground: c.colors.onTertiaryContainer,
        detail: '$name marked the work complete.',
      ),
      DealAction.cancellation => (
        icon: Icons.cancel_outlined,
        label: 'Review cancellation',
        background: c.warm,
        foreground: c.warningText,
        detail: '$name asked to cancel this deal.',
      ),
      null => null,
    };
    return panel(
      col([
        if (prompt != null) ...[
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: prompt.background,
                child: Icon(prompt.icon, color: prompt.foreground, size: 19),
              ),
              hgap,
              Expanded(child: title(prompt.label, 14)),
              Icon(Icons.chevron_right, color: c.muted, size: 20),
            ],
          ),
          gap,
        ],
        title(terms['title'], 16),
        if (prompt != null) ...[
          const SizedBox(height: 4),
          sub(prompt.detail, 13),
        ],
        gap,
        Row(
          children: [
            avatar(peer, 26),
            hgap,
            Expanded(child: txt(peer['name'], 12, FontWeight.w500)),
            hgap,
            badge(terms['mode']),
            if (prompt == null)
              Icon(Icons.chevron_right, color: c.muted, size: 20),
          ],
        ),
        if (deal['offer_notice'] != null) ...[gap, OfferNotice(deal)],
      ]),
      tap: () => go(c, DealPage(deal['id'])),
    );
  }
}
