part of '../main.dart';

class Welcome extends StatefulWidget {
  const Welcome(this.done, {super.key});
  final VoidCallback done;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();
  final pager = PageController();
  bool splash = true;
  int page = 0;
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  void dispose() {
    motion.dispose();
    pager.dispose();
    super.dispose();
  }

  Widget orbit() => FittedBox(
    child: SizedBox.square(
      dimension: 500,
      child: AnimatedBuilder(
        animation: motion,
        builder: (_, _) {
          final angle = math.sin(motion.value * math.pi * 2) * .13;
          return Stack(
            alignment: Alignment.center,
            children: [
              for (final (i, r) in [(3, 440.0), (2, 288.0), (1, 148.0)])
                art('20_771_Ring$i.svg', w: r, h: r),
              for (final (emoji, x, y, bg) in [
                ('👨🏾', 127, 68, 0xffffe2a1),
                ('👩🏼', 440, 360, 0xffdfd7fa),
                ('👩🏽', 311, 119, 0xffffceba),
                ('👦🏻', 182, 378, 0xffbad6f9),
                ('🎨', 421, 115, 0),
                ('📷', 65, 372, 0),
                ('🎸', 115, 181, 0),
                ('💻', 388, 304, 0),
                ('📚', 111, 282, 0),
                ('🗣️', 221, 36, 0),
              ])
                Transform.rotate(
                  angle: angle,
                  child: Transform.translate(
                    offset: Offset(x - 250.0, y - 250.0),
                    child: Transform.rotate(
                      angle: -angle,
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: bg == 0
                            ? null
                            : BoxDecoration(
                                color: Color(bg),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                        alignment: Alignment.center,
                        child: Text(
                          emoji,
                          style: TextStyle(fontSize: bg == 0 ? 44 : 37),
                        ),
                      ),
                    ),
                  ),
                ),
              art('20_771_Mark.svg', w: 112, h: 74),
            ],
          );
        },
      ),
    ),
  );
  Widget match() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: FittedBox(
      child: SizedBox(
        width: 342,
        child: col([
          Center(child: art('20_1280_Mark.svg', w: 48)),
          space,
          for (final (icon, s, color, right) in [
            ('👩🏽', 'I can teach guitar 🎸', orange, false),
            ('👦🏻', 'I can teach Spanish 🇪🇸', blue, true),
          ]) ...[
            if (right)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: navy,
                    child: art('20_813_Arrows.svg', w: 18),
                  ),
                ),
              ),
            Row(
              textDirection: right ? TextDirection.rtl : TextDirection.ltr,
              children: [
                CircleAvatar(
                  backgroundColor: right ? ice : peach,
                  radius: 28,
                  child: Text(icon, style: const TextStyle(fontSize: 32)),
                ),
                hgap,
                Flexible(
                  child: panel(
                    txt(s, 15, FontWeight.w600, Colors.white),
                    color: color,
                    radius: 25,
                  ),
                ),
              ],
            ),
          ],
          space,
          Center(
            child: panel(
              txt("✨  It's a match — start swapping", 14, FontWeight.w500),
              radius: 24,
            ),
          ),
        ]),
      ),
    ),
  );
  @override
  Widget build(BuildContext c) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xffb9d4f4),
            Color(0xfffae0d2),
            Color(0xfff9f6f4),
            Color(0xfff9f6f4),
          ],
          stops: [0, .35, .61, 1],
        ),
      ),
      child: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 360),
          child: splash
              ? Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: .35, end: 1),
                    curve: Curves.easeOutCubic,
                    duration: const Duration(milliseconds: 950),
                    builder: (_, v, w) => Transform.scale(
                      scale: v,
                      child: Opacity(opacity: v, child: w),
                    ),
                    child: col([
                      art('20_763_Mark.svg', w: 100, h: 80),
                      gap,
                      title('SkillMate', 28),
                    ], center: true),
                  ),
                )
              : Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: widget.done,
                        child: const Text('Skip'),
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: pager,
                        onPageChanged: (i) => setState(() => page = i),
                        children: [
                          ClipRect(
                            child: OverflowBox(maxWidth: 500, child: orbit()),
                          ),
                          match(),
                        ],
                      ),
                    ),
                    if (page == 0) txt('Skillmate', 20, FontWeight.w600, muted),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                      child: FittedBox(
                        child: col([
                          txt(
                            page == 0 ? 'Learn any skill.' : 'Swap skills,',
                            32,
                            FontWeight.w600,
                          ),
                          ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (r) => const LinearGradient(
                              colors: [blue, Color(0xffa782d2), orange],
                            ).createShader(r),
                            child: txt(
                              page == 0
                                  ? 'Teach what you know.'
                                  : 'grow together.',
                              32,
                              FontWeight.w600,
                            ),
                          ),
                        ], center: true),
                      ),
                    ),
                    if (page == 1)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 8,
                        ),
                        child: Text(
                          'Match with people who know what you want to learn — and want to learn what you know.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    space,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < 2; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: page == i ? 20 : 6,
                            height: 6,
                            margin: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: page == i ? navy : line,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                      child: button(
                        page == 0 ? 'Next' : 'Get Started',
                        page == 1
                            ? widget.done
                            : () => pager.nextPage(
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOut,
                              ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController(), code = TextEditingController();
  bool sent = false, waiting = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> login([int? n]) async {
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      if (local) {
        await store.enter(n);
        return;
      }
      final auth = Supabase.instance.client.auth;
      final addr = email.text.trim().toLowerCase();
      if (!RegExp(r'^[^@\s]+@std\.yildiz\.edu\.tr$').hasMatch(addr)) {
        throw 'Enter your YTÜ student email.';
      }
      if (!sent) {
        await auth.signInWithOtp(email: addr);
        sent = true;
      } else {
        await auth.verifyOTP(
          email: addr,
          token: code.text.trim(),
          type: OtpType.email,
        );
        await store.enter();
      }
    } catch (e) {
      error = humanError(e);
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: scroll([
        space,
        Center(child: art('20_1280_Mark.svg', w: 60, h: 44)),
        space,
        Center(
          child: title(local ? 'Choose a student' : 'Welcome to SkillMate', 25),
        ),
        gap,
        Text(
          local
              ? 'Local demo • Fictional student accounts\nSwitch students in Profile to try both sides.'
              : 'Use your YTÜ student email to sign up or log in.',
          style: style(14, c: muted),
          textAlign: TextAlign.center,
        ),
        space,
        if (waiting) const LinearProgressIndicator(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: txt(error!, 14, FontWeight.w500, Colors.red.shade800),
          ),
        if (local)
          for (int i = 0; i < fixtures.length; i++) ...[
            panel(
              Row(
                children: [
                  avatar({'name': fixtures[i], 'color': i}),
                  hgap,
                  Expanded(child: title(fixtures[i], 15)),
                  art('1_2076_Chevron.svg', h: 14),
                ],
              ),
              tap: waiting ? null : () => login(i + 1),
            ),
            gap,
          ]
        else ...[
          if (sent) ...[
            sub('Enter the code sent to ${email.text}'),
            gap,
            field(code, 'Email code', number: true),
          ] else
            field(email, 'name@std.yildiz.edu.tr'),
          space,
          button(
            sent ? 'Verify and continue' : 'Send a sign-in code',
            waiting ? null : login,
          ),
          if (sent)
            TextButton(
              onPressed: () => setState(() => sent = false),
              child: const Text('Change email or resend'),
            ),
        ],
      ]),
    ),
  );
}
