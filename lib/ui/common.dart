part of '../main.dart';

const navy = Color(0xff2c3a67),
    orange = Color(0xffff6b3d),
    blue = Color(0xff4d9fec),
    green = Color(0xff22c58e),
    paper = Color(0xfff1edea),
    muted = Color(0xff68718a),
    line = Color(0xffe4ded9),
    mint = Color(0xffd3f4e6),
    ice = Color(0xffdcebff),
    peach = Color(0xffffe1d6);
const gap = SizedBox(height: 12),
    space = SizedBox(height: 22),
    hgap = SizedBox(width: 10);
TextStyle style(double size, {Color? c, FontWeight w = FontWeight.w400}) =>
    TextStyle(fontSize: size, fontWeight: w, color: c, height: 1.36);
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
  borderRadius: BorderRadius.circular(16),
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
  double radius = 20,
  VoidCallback? tap,
  Color? outline,
}) => Builder(
  builder: (c) => Material(
    color: color ?? c.card,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: outline == null
          ? BorderSide.none
          : BorderSide(color: outline, width: 1.5),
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
Widget scroll(List<Widget> children, {double top = 16}) =>
    ListView(padding: EdgeInsets.fromLTRB(20, top, 20, 30), children: children);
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
                  ? Colors.transparent
                  : color,
              foregroundColor: outline ? color : c.colors.onPrimary,
              side: outline
                  ? BorderSide(color: color, width: 1.6)
                  : BorderSide.none,
              textStyle: style(
                15,
                w: FontWeight.w600,
              ).copyWith(fontFamily: 'Poppins'),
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
      outline: active ? null : c.line,
      radius: 24,
      pad: 8,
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
  style: style(14),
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
  leading: Builder(
    builder: (c) => IconButton(
      tooltip: 'Back',
      onPressed: () => Navigator.maybePop(c),
      icon: art(
        '1_281_BackButton.svg',
        w: 12,
        h: 20,
        color: c.colors.onSurface,
      ),
    ),
  ),
);
Widget avatar(RowData p, [double size = 42]) {
  final fallback = _initials(p, size);
  final id = p['photo_id'] as String?;
  if (id == null) return fallback;
  return FutureBuilder<Uint8List?>(
    key: ValueKey(id),
    future: store.profilePhoto(id),
    builder: (_, snapshot) => snapshot.hasData
        ? _photoCircle(snapshot.data!, size, fallback)
        : fallback,
  );
}

Widget _photoCircle(Uint8List bytes, double size, Widget fallback) => ClipOval(
  child: Image.memory(
    bytes,
    width: size,
    height: size,
    fit: BoxFit.cover,
    semanticLabel: 'Profile picture',
    errorBuilder: (_, _, _) => fallback,
  ),
);

Widget _initials(RowData p, double size) {
  final letters = (p['name'] as String? ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((e) => e.characters.first)
      .join()
      .toUpperCase();
  return CircleAvatar(
    radius: size / 2,
    backgroundColor: [
      blue,
      orange,
      navy,
      green,
      Color(0xff7866c6),
      Color(0xffcf5575),
    ][p['color'] as int? ?? 0],
    child: letters.isEmpty
        ? Icon(Icons.person_outline, size: size * .55, color: Colors.white)
        : txt(letters, size * .38, FontWeight.w600, Colors.white),
  );
}

Widget badge(String mode, [int price = 0]) => Builder(
  builder: (c) {
    final (bg, fg) = switch (mode) {
      'swap' => (c.success, c.colors.onTertiaryContainer),
      'paid' => (c.warm, c.warningText),
      'hours' =>
        c.dark
            ? (const Color(0xff3e3059), const Color(0xffdbc1ff))
            : (const Color(0xffeee5ff), const Color(0xff614499)),
      _ => (c.cool, c.colors.onSecondaryContainer),
    };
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
Future<T?> go<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));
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
