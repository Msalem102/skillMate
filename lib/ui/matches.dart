part of '../main.dart';

class _SwapMatchCard extends StatelessWidget {
  const _SwapMatchCard(this.theirs, this.mine);
  final RowData theirs;
  final List<RowData> mine;

  @override
  Widget build(BuildContext context) {
    final peer = store.profile(theirs['owner']);
    final name = firstName(peer);
    final saved = store.saved(theirs['id']);
    final color = context.colors.onTertiaryContainer;
    return panel(
      col([
        Row(
          children: [
            avatar(peer, 38),
            hgap,
            Expanded(
              child: col([title(peer['name'], 15), sub(peer['department'])]),
            ),
            IconButton(
              tooltip: saved ? 'Remove saved offer' : 'Save offer',
              onPressed: () =>
                  act(context, 'save', {'id': theirs['id'], 'value': !saved}),
              icon: Icon(
                saved ? Icons.favorite : Icons.favorite_outline,
                color: saved ? orange : context.muted,
                size: 20,
              ),
            ),
          ],
        ),
        gap,
        panel(
          Row(
            children: [
              Expanded(
                child: col([
                  sub('$name offers · ${duration(theirs['minutes'])}'),
                  title(theirs['title'], 15),
                  sub('Wants ${theirs['wanted']}'),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          color: context.cool,
          pad: 12,
          radius: 14,
          tap: () => go(context, OfferDetail(theirs['id'])),
        ),
        for (final own in mine) ...[
          const SizedBox(height: 8),
          panel(
            col([
              Row(
                children: [
                  Icon(Icons.swap_vert_rounded, color: color, size: 18),
                  const SizedBox(width: 4),
                  Expanded(
                    child: txt(
                      'You offer · ${duration(own['minutes'])}',
                      12,
                      FontWeight.w500,
                      color,
                    ),
                  ),
                ],
              ),
              title(own['title'], 15),
              sub('You want ${own['wanted']}'),
            ]),
            color: context.success,
            pad: 12,
            radius: 14,
          ),
          gap,
          button(
            'Propose swap',
            () =>
                go(context, Proposal(theirs, initial: 'swap', swapOffer: own)),
          ),
        ],
      ]),
    );
  }
}

Widget _noSwapMatches(BuildContext context, SwapMatches matches) {
  if (matches.byOffer.isNotEmpty) {
    return empty(
      'No matches with these filters',
      'Try clearing your search or filters.',
    );
  }
  return panel(
    col([
      Icon(Icons.swap_horiz_rounded, size: 32, color: context.muted),
      gap,
      if (matches.hasSwapOffer) ...[
        title('No mutual matches yet', 16),
        gap,
        sub(
          'We’ll check again when offers change. In your profile, list the skills you want separately with commas.',
        ),
      ] else ...[
        title('What can you swap?', 16),
        gap,
        sub(
          'Publish a skill with Swap selected and tell students what you want in return.',
        ),
        gap,
        button('Offer a skill', () => go(context, const OfferForm())),
      ],
    ]),
  );
}
