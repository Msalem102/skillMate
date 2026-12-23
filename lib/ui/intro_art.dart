part of '../main.dart';

// The launch and exchange use the same mark and stroke timings in milliseconds.
double _phase(
  double ms,
  double start,
  double duration, [
  Curve curve = Curves.easeOutCubic,
]) => curve.transform(((ms - start) / duration).clamp(0.0, 1.0));

class _SwapMark extends StatelessWidget {
  const _SwapMark({required this.size, this.elapsed = 1000});
  final double size, elapsed;

  @override
  Widget build(BuildContext context) {
    final enter = _phase(elapsed, 0, 760, Curves.easeOutBack);
    return Transform.rotate(
      angle: -.14 - 1.52 * (1 - enter),
      child: Transform.scale(
        scale: .18 + .82 * enter,
        child: Opacity(
          opacity: _phase(elapsed, 0, 250),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(size * .44),
                topRight: Radius.circular(size * .40),
                bottomRight: Radius.circular(size * .45),
                bottomLeft: Radius.circular(size * .39),
              ),
              gradient: const LinearGradient(
                begin: Alignment(-.5, -1),
                end: Alignment(.5, 1),
                colors: [
                  Color(0xffffbd75),
                  Color(0xfff68640),
                  Color(0xffeb572a),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x38e76633),
                  offset: Offset(0, size * .09),
                  blurRadius: size * .2,
                  spreadRadius: -size * .055,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: CustomPaint(
              size: Size.square(size * .76),
              painter: _Arrows(
                _phase(elapsed, 290, 430),
                _phase(elapsed, 430, 430),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Arrows extends CustomPainter {
  const _Arrows(this.top, this.bottom);
  final double top, bottom;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(12, 23)
      ..lineTo(51, 23)
      ..lineTo(40, 12);
    final metric = path.computeMetrics().first;
    for (final amount in [top, bottom]) {
      if (amount > 0) {
        canvas.drawPath(metric.extractPath(0, metric.length * amount), paint);
      }
      canvas.translate(64, 64);
      canvas.rotate(math.pi);
    }
  }

  @override
  bool shouldRepaint(_Arrows old) => top != old.top || bottom != old.bottom;
}

Widget _skillIcon(String name, double size) => SvgPicture.asset(
  'assets/onboarding/$name.svg',
  width: size,
  height: size,
  excludeFromSemantics: true,
);

const _introShadow = BoxShadow(
  blurRadius: 20,
  spreadRadius: -6,
  offset: Offset(0, 10),
  color: Color(0x1a673603),
);

class _Orbit extends StatelessWidget {
  const _Orbit(this.size, this.elapsed, this.motion);
  final double size, elapsed;
  final Animation<double> motion;

  // Positions are fractions of the square artwork. Each tile stays upright.
  static const _skills = [
    ('guitar', .29, .13, -.23, .215),
    ('palette', .79, .22, .16, .215),
    ('laptop', .83, .61, .16, .19),
    ('books', .60, .87, .14, .19),
    ('camera', .16, .72, -.19, .215),
    ('talk', .19, .40, -.14, .165),
  ];

  @override
  Widget build(BuildContext c) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: _phase(elapsed, 1500, 600),
            child: CustomPaint(
              size: Size.square(size),
              painter: _Rings(c.dark),
            ),
          ),
          for (final (i, skill) in _skills.indexed) _tile(c, i, skill),
        ],
      ),
    ),
  );

  Widget _tile(
    BuildContext c,
    int i,
    (String, double, double, double, double) skill,
  ) {
    final (name, x, y, angle, fraction) = skill;
    final side = size * fraction;
    final t = elapsed - i * 58;
    return AnimatedBuilder(
      animation: motion,
      builder: (_, child) {
        final a = math.sin(motion.value * 2 * math.pi) * .13;
        final offset = Offset(x - .5, y - .5) * size;
        return Transform.translate(
          offset: Offset.fromDirection(offset.direction + a, offset.distance),
          child: child,
        );
      },
      child: Opacity(
        opacity: _phase(t, 1720, 450),
        child: Transform.scale(
          scale: .52 + .48 * _phase(t, 1720, 680, Curves.easeOutBack),
          child: Transform.rotate(
            angle: angle - .42 * (1 - _phase(t, 1720, 680)),
            child: Container(
              width: side,
              height: side,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(side * .42),
                boxShadow: const [_introShadow],
              ),
              child: _skillIcon(name, side * .68),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  const _Rings(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final d = size.width;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = dark ? const Color(0xff484741) : const Color(0xffdfdacf);
    canvas.drawCircle(center, d * .455, pen);
    canvas.drawCircle(center, d * .195, pen);
    final mid = Rect.fromCircle(center: center, radius: d * .325);
    for (int i = 0; i < 120; i++) {
      canvas.drawArc(mid, i * math.pi / 60, math.pi / 120, false, pen);
    }
    pen.style = PaintingStyle.fill;
    for (final (x, y, r, color) in [
      (.57, .09, 7.0, 0xfff59554),
      (.96, .46, 4.0, 0xffacbdaa),
      (.30, .87, 5.0, 0xffc3bcd8),
      (.05, .55, 3.5, 0xffefac73),
      (.64, .32, 3.5, 0xffc3bcd8),
      (.43, .71, 3.0, 0xffacbdaa),
      (.84, .81, 8.5, 0xfff59554),
      (.07, .27, 7.0, 0xffdeb577),
    ]) {
      pen.color = Color(color);
      final p = Offset(d * x, d * y);
      if (r <= 5) {
        canvas.drawCircle(p, r, pen);
      } else {
        final path = Path()
          ..moveTo(0, -r)
          ..quadraticBezierTo(r * .1, -r * .1, r, 0)
          ..quadraticBezierTo(r * .1, r * .1, 0, r)
          ..quadraticBezierTo(-r * .1, r * .1, -r, 0)
          ..quadraticBezierTo(-r * .1, -r * .1, 0, -r);
        canvas.drawPath(path.shift(p), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Rings old) => dark != old.dark;
}

class _SwapExample extends StatelessWidget {
  const _SwapExample(this.active);
  final bool active;

  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
    duration: motionTime(c, 1680),
    tween: Tween(begin: 0, end: active ? 1680 : 0),
    builder: (_, ms, _) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 340,
          child: col([
            _message(c, ms, 'Elif Kaya', 'I can teach guitar', 'guitar'),
            gap,
            Center(child: _SwapMark(size: 56, elapsed: ms - 220)),
            gap,
            _message(
              c,
              ms - 570,
              'Arda Demir',
              'I can teach Spanish',
              'flag',
              right: true,
            ),
            space,
            _rise(
              ms - 1180,
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: orange,
                    size: 18,
                  ),
                  hgap,
                  Flexible(
                    child: txt(
                      "It's a match — start swapping",
                      15,
                      FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    ),
  );

  Widget _rise(double ms, Widget child) {
    final progress = _phase(ms, 0, 500);
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 13 * (1 - progress)),
        child: child,
      ),
    );
  }

  Widget _message(
    BuildContext c,
    double ms,
    String name,
    String message,
    String icon, {
    bool right = false,
  }) {
    const corner = Radius.circular(29);
    const tip = Radius.circular(8);
    return _rise(
      ms,
      Column(
        crossAxisAlignment: right
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 5),
            child: txt(name, 14, FontWeight.w600, c.muted),
          ),
          Container(
            decoration: BoxDecoration(
              color: right
                  ? (c.dark ? const Color(0xff583722) : const Color(0xfffae5d2))
                  : c.card,
              borderRadius: BorderRadius.only(
                topLeft: corner,
                topRight: corner,
                bottomLeft: right ? corner : tip,
                bottomRight: right ? tip : corner,
              ),
              boxShadow: const [_introShadow],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: txt(message, 20, FontWeight.w500)),
                hgap,
                _skillIcon(icon, 30),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
