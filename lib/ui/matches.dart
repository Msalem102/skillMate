part of '../main.dart';

class _FeaturedSwap extends StatelessWidget {
  const _FeaturedSwap(this.offer, this.mine, this.openMatches);
  final RowData offer;
  final List<RowData> mine;
  final VoidCallback openMatches;
  @override
  Widget build(BuildContext c) {
    final p = store.profile(offer['owner']);
    final size = MediaQuery.sizeOf(c).width < 360 ? 110.0 : 138.0;
    void view() {
      if (mine.length > 1) {
        openMatches();
      } else {
        go(c, OfferDetail(offer['id'], swapOffer: mine.single));
      }
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: c.card,
          elevation: 9,
          shadowColor: const Color(0x30412a0e),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(106),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: view,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 21, 16, 23),
              child: col([
                Transform.rotate(
                  angle: -.22,
                  child: thumb(offer, width: size, height: size),
                ),
                gap,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _leadingPhoto(p, 26),
                    Flexible(child: txt(p['name'], 14, FontWeight.w600)),
                    sub('  ·  ${duration(offer['minutes'])}', 14),
                  ],
                ),
                gap,
                headline(
                  offer['title'],
                  size < 120 ? 27 : 31,
                  TextAlign.center,
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'in exchange for ',
                        style: style(15, c: c.muted),
                      ),
                      TextSpan(
                        text: mine.length == 1
                            ? mine.first['title']
                            : '${mine.length} of your skills',
                        style: style(15, w: FontWeight.w600),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                gap,
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    visualDensity: VisualDensity.standard,
                    textStyle: style(14, w: FontWeight.w600),
                  ),
                  onPressed: view,
                  label: Text(mine.length > 1 ? 'Choose a skill' : 'View swap'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                ),
              ], center: true),
            ),
          ),
        ),
        Positioned(
          top: 24,
          left: 15,
          child: Material(
            color: c.cool,
            shape: const CircleBorder(),
            child: _saveOffer(c, offer),
          ),
        ),
        Positioned(
          top: -4,
          right: 3,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: .1,
              child: emblem(Icons.swap_horiz_rounded, 56),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwapMatchCard extends StatelessWidget {
  const _SwapMatchCard(this.theirs, this.mine);
  final RowData theirs;
  final List<RowData> mine;

  @override
  Widget build(BuildContext context) {
    final peer = store.profile(theirs['owner']);
    final name = firstName(peer);
    final color = context.colors.onTertiaryContainer;
    return panel(
      col([
        Row(
          children: [
            _leadingPhoto(peer, 38),
            Expanded(
              child: col([title(peer['name'], 15), sub(peer['department'])]),
            ),
            _saveOffer(context, theirs),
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
