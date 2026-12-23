part of '../main.dart';

const ink = Color(0xff24231f),
    orange = Color(0xffef803a),
    green = Color(0xff568166),
    paper = Color(0xfff9f7f2),
    muted = Color(0xff6b6861),
    line = Color(0xffe8e5de),
    peach = Color(0xfffbecdb);

Duration motionTime(BuildContext c, int milliseconds) =>
    MediaQuery.disableAnimationsOf(c)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

Text headline(String s, [double size = 34, TextAlign? align]) => Text(
  s,
  textAlign: align,
  style: TextStyle(
    fontFamily: 'Newsreader',
    fontWeight: FontWeight.w500,
    fontSize: size,
    height: 1.14,
    letterSpacing: -size * .038,
  ),
);

Widget emblem(IconData icon, [double size = 48]) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(
      size * (icon == Icons.schedule_rounded ? .5 : .41),
    ),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xffffb76f), orange, Color(0xffee582d)],
    ),
    boxShadow: const [
      BoxShadow(blurRadius: 12, offset: Offset(0, 4), color: Color(0x24b34816)),
    ],
  ),
  child: Icon(icon, color: Colors.white, size: size * .56),
);

Widget illustration(String asset, double size) => Image.asset(
  'assets/illustrations/$asset.webp',
  width: size,
  height: size,
  fit: BoxFit.contain,
  excludeFromSemantics: true,
);

Widget offerButton(BuildContext c) => FilledButton.icon(
  onPressed: () => go(c, const OfferForm()),
  style: FilledButton.styleFrom(
    minimumSize: const Size(0, 44),
    visualDensity: VisualDensity.standard,
    padding: const EdgeInsets.symmetric(horizontal: 14),
  ),
  icon: const Icon(Icons.add_circle, size: 21),
  label: txt('Offer', 15, FontWeight.w600),
);

const gap = SizedBox(height: 12),
    space = SizedBox(height: 22),
    hgap = SizedBox(width: 10);
TextStyle style(double size, {Color? c, FontWeight w = FontWeight.w400}) =>
    TextStyle(
      fontSize: size,
      fontWeight: w,
      color: c,
      height: 1.33,
      letterSpacing: -size * .016,
    );
Text txt(
  String s, [
  double size = 14,
  FontWeight w = FontWeight.w400,
  Color? color,
]) => Text(
  s,
  style: style(size, c: color, w: w),
);
Text title(String s, [double size = 17]) => txt(s, size, FontWeight.w700);
Widget sub(String s, [double size = 12]) =>
    Builder(builder: (c) => txt(s, size, FontWeight.w400, c.muted));
OutlineInputBorder border(Color c) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(18),
  borderSide: BorderSide(color: c),
);
Widget art(String file, {double? w, double? h, Color? color}) {
  final path = 'assets/figma/$file';
  if (file.endsWith('.png')) {
    return Image.asset(path, width: w, height: h, fit: BoxFit.contain);
  }
  return SvgPicture.asset(
    path,
    width: w,
    height: h,
    fit: BoxFit.contain,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color, BlendMode.srcIn),
  );
}

Widget watch(Widget Function() builder) =>
    ListenableBuilder(listenable: store, builder: (_, _) => builder());
Widget panel(
  Widget child, {
  Color? color,
  double pad = 16,
  double radius = 27,
  VoidCallback? tap,
  Color? outline,
}) => Builder(
  builder: (c) => Material(
    color: color ?? c.card,
    elevation: color == null && pad >= 12 ? 2 : 0,
    shadowColor: const Color(0x1844341c),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: outline == null
          ? BorderSide.none
          : BorderSide(color: outline, width: 1.3),
    ),
    child: InkWell(
      onTap: tap,
      child: Padding(padding: EdgeInsets.all(pad), child: child),
    ),
  ),
);
Widget col(List<Widget> children, {bool center = false}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: center
      ? CrossAxisAlignment.center
      : CrossAxisAlignment.stretch,
  children: children,
);
Widget scroll(List<Widget> children, {double top = 16}) => ListView(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: EdgeInsets.fromLTRB(20, top, 20, 30),
  children: children,
);
Widget button(String text, VoidCallback? onTap, {bool outline = false}) =>
    Builder(
      builder: (c) {
        final color = c.colors.primary;
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 54),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              backgroundColor: onTap == null
                  ? c.line
                  : outline
                  ? c.cool
                  : color,
              foregroundColor: outline ? color : c.colors.onPrimary,
              side: BorderSide.none,
              textStyle: style(
                15,
                w: FontWeight.w600,
              ).copyWith(fontFamily: 'DM Sans'),
            ),
            child: Text(text, textAlign: TextAlign.center),
          ),
        );
      },
    );
Widget pill(String label, bool active, VoidCallback onTap) => Builder(
  builder: (c) => Semantics(
    selected: active,
    button: true,
    child: panel(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: txt(
          label,
          13,
          FontWeight.w500,
          active ? c.colors.onPrimary : c.colors.onSurface,
        ),
      ),
      color: active ? c.colors.primary : c.card,
      outline: null,
      radius: 24,
      pad: 11,
      tap: onTap,
    ),
  ),
);
Widget field(
  TextEditingController ctrl,
  String hint, {
  int lines = 1,
  bool number = false,
  int? limit,
  ValueChanged<String>? changed,
}) => TextField(
  controller: ctrl,
  maxLines: lines,
  maxLength: limit,
  style: style(15),
  onChanged: changed,
  textCapitalization: number
      ? TextCapitalization.none
      : TextCapitalization.sentences,
  keyboardType: number
      ? const TextInputType.numberWithOptions(decimal: true)
      : lines > 1
      ? TextInputType.multiline
      : TextInputType.text,
  decoration: InputDecoration(hintText: hint),
);
Widget labelled(String caption, Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: 17),
  child: col([title(caption, 14), const SizedBox(height: 7), child]),
);
AppBar bar(String s, {List<Widget>? actions}) => AppBar(
  title: Text(s),
  actions: actions,
  leadingWidth: 64,
  leading: Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Center(
      child: Builder(
        builder: (c) => IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(c),
          style: IconButton.styleFrom(
            backgroundColor: c.card,
            minimumSize: const Size.square(44),
          ),
          icon: const Icon(Icons.arrow_back_rounded, size: 21),
        ),
      ),
    ),
  ),
);
// No placeholder or reserved gap for students who haven't shared a picture.
Widget avatar(
  RowData p, {
  double size = 42,
  EdgeInsets padding = EdgeInsets.zero,
  Widget fallback = const SizedBox.shrink(),
}) {
  final id = p['photo_id'] as String?;
  if (id == null) return fallback;
  return FutureBuilder<Uint8List?>(
    key: ValueKey(id),
    future: store.profilePhoto(id),
    builder: (_, snapshot) => snapshot.hasData
        ? _photoCircle(
            snapshot.data!,
            size,
            padding: padding,
            fallback: fallback,
          )
        : fallback,
  );
}

Widget _photoCircle(
  Uint8List bytes,
  double size, {
  EdgeInsets padding = EdgeInsets.zero,
  Widget fallback = const SizedBox.shrink(),
}) => Image.memory(
  bytes,
  width: size,
  height: size,
  fit: BoxFit.cover,
  semanticLabel: 'Profile picture',
  frameBuilder: (_, image, frame, _) => frame == null
      ? fallback
      : Padding(
          padding: padding,
          child: ClipOval(child: image),
        ),
  errorBuilder: (_, _, _) => fallback,
);

Widget _leadingPhoto(RowData p, double size) =>
    avatar(p, size: size, padding: const EdgeInsets.only(right: 10));

Widget badge(String mode, [int price = 0]) => Builder(
  builder: (c) {
    final bg = c.cool, fg = c.colors.onSurface;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: bg,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mode == 'swap' || mode == 'free')
            art(
              mode == 'swap' ? '1_161_SwapIcon.svg' : '1_161_HeartIcon.svg',
              color: fg,
              h: 13,
              w: 14,
            )
          else
            Icon(
              mode == 'hours' ? Icons.schedule : Icons.currency_lira,
              size: 13,
              color: fg,
            ),
          const SizedBox(width: 4),
          txt(
            '${labels[mode]}${mode == 'paid' && price > 0 ? ' · ${money(price)}' : ''}',
            11,
            FontWeight.w600,
            fg,
          ),
        ],
      ),
    );
  },
);

Widget methods(RowData o) => Wrap(
  spacing: 4,
  runSpacing: 4,
  children: [for (final m in (o['modes'] as List)) badge(m, o['price'])],
);
Future<T?> go<T>(BuildContext c, Widget page) {
  // A floating confirmation must not follow students onto another form.
  ScaffoldMessenger.of(c).removeCurrentSnackBar();
  return Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));
}

void toast(BuildContext c, String message) {
  if (!c.mounted) return;
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

Future<String?> act(BuildContext c, String op, RowData args) async {
  try {
    return await store.change(op, args);
  } catch (e) {
    if (c.mounted) toast(c, humanError(e));
    return null;
  }
}

Future<bool> confirm(BuildContext c, String question, String yes) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: title(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Back'),
          ),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;
Widget empty(String s, String help) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 36),
  child: col([title(s), gap, sub(help, 13)], center: true),
);
String dateLabel(String raw) {
  final d = DateTime.parse(raw).toLocal();
  return '${d.day}/${d.month}  ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
