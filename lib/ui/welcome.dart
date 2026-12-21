part of '../main.dart';

// Lighten only the navy strokes of the logo on dark backgrounds.
class _DarkLogo extends ColorMapper {
  const _DarkLogo();
  @override
  Color substitute(String? id, String element, String attribute, Color color) =>
      color == const Color(0xff2f3a64) ? const Color(0xffeff3ff) : color;
}

Widget _mark(BuildContext c, String file, double width, [double? height]) =>
    SvgPicture.asset(
      'assets/figma/$file',
      width: width,
      height: height,
      colorMapper: c.dark ? const _DarkLogo() : null,
    );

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
              _mark(context, '20_771_Mark.svg', 112, 74),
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
          Center(child: _mark(context, '20_1280_Mark.svg', 48)),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: c.dark
              ? const [
                  Color(0xff233b5b),
                  Color(0xff382937),
                  Color(0xff111724),
                  Color(0xff111724),
                ]
              : const [
                  Color(0xffb9d4f4),
                  Color(0xfffae0d2),
                  Color(0xfff9f6f4),
                  Color(0xfff9f6f4),
                ],
          stops: const [0, .35, .61, 1],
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
                      _mark(c, '20_763_Mark.svg', 100, 80),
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
                    if (page == 0)
                      txt('Skillmate', 20, FontWeight.w600, c.muted),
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
                              color: page == i ? c.colors.primary : c.line,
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

enum _Step { signup, confirm, login }

class _LoginState extends State<Login> {
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  _Step step = _Step.signup;
  bool waiting = false, reveal = false;
  String? error, notice;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  void showStep(_Step next) {
    setState(() {
      step = next;
      error = notice = null;
      password.clear();
      code.clear();
      reveal = false;
    });
  }

  Future<void> run(Future<void> Function() action) async {
    if (waiting) return;
    setState(() {
      waiting = true;
      error = notice = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) error = humanError(e);
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  Future<void> google() async {
    final launched = await store.client!.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb
          ? Uri.base.resolve('.').toString()
          : 'app.skillmate.skillmate://login-callback/',
    );
    if (!launched) throw 'Couldn’t open Google. Please try again.';
  }

  String get address => email.text.trim();

  Future<void> submit() async {
    final auth = store.client!.auth;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      throw 'Enter a valid email address.';
    }
    switch (step) {
      case _Step.signup:
        if (password.text.length < 8) {
          throw 'Use at least 8 characters for your SkillMate password.';
        }
        final result = await auth.signUp(
          email: address,
          password: password.text,
        );
        if (mounted && result.session == null) showStep(_Step.confirm);
      case _Step.confirm:
        if (code.text.trim().isEmpty) throw 'Enter the code from your email.';
        await auth.verifyOTP(
          email: address,
          token: code.text.trim(),
          type: OtpType.email,
        );
      case _Step.login:
        if (password.text.isEmpty) throw 'Enter your SkillMate password.';
        try {
          await auth.signInWithPassword(
            email: address,
            password: password.text,
          );
        } on AuthException catch (e) {
          if (e.code != 'email_not_confirmed') rethrow;
          if (mounted) {
            showStep(_Step.confirm);
            notice = 'Use the code from signup or request a new one.';
          }
        }
    }
  }

  Future<void> resend() async {
    await store.client!.auth.resend(email: address, type: OtpType.signup);
    if (!mounted) return;
    code.clear();
    notice = 'Check your inbox for a new code.';
  }

  @override
  Widget build(BuildContext c) {
    final signup = step == _Step.signup;
    final confirm = step == _Step.confirm;
    final heading = local
        ? 'Choose a student'
        : switch (step) {
            _Step.signup => 'Join SkillMate',
            _Step.confirm => 'Check your email',
            _Step.login => 'Welcome back',
          };
    return Scaffold(
      body: SafeArea(
        child: scroll([
          space,
          Center(child: _mark(c, '20_1280_Mark.svg', 60, 44)),
          space,
          Center(child: title(heading, 25)),
          gap,
          if (local) ...[
            Text(
              'Local demo • Fictional student accounts\nSwitch students in Profile to try both sides.',
              style: style(14, c: c.muted),
              textAlign: TextAlign.center,
            ),
            space,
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
                tap: waiting ? null : () => run(() => store.enter(i + 1)),
              ),
              gap,
            ],
          ] else if (confirm) ...[
            Text(
              'Enter the confirmation code sent to $address.',
              style: style(14, c: c.muted),
              textAlign: TextAlign.center,
            ),
            space,
            labelled(
              'Email code',
              TextField(
                controller: code,
                enabled: !waiting,
                autofillHints: const [AutofillHints.oneTimeCode],
                keyboardType: TextInputType.number,
                onSubmitted: (_) => run(submit),
                decoration: const InputDecoration(hintText: 'Enter code'),
              ),
            ),
          ] else ...[
            space,
            OutlinedButton.icon(
              onPressed: waiting ? null : () => run(google),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: const Color(0xfff2f2f2),
                foregroundColor: const Color(0xff1f1f1f),
                side: const BorderSide(color: Color(0xff747775)),
              ),
              icon: Image.asset(
                'assets/google-signin.png',
                width: 40,
                height: 40,
              ),
              label: const Text('Continue with Google'),
            ),
            space,
            Row(
              children: [
                const Expanded(child: Divider()),
                hgap,
                sub('or use email', 14),
                hgap,
                const Expanded(child: Divider()),
              ],
            ),
            space,
            AutofillGroup(
              child: col([
                labelled(
                  'Email address',
                  TextField(
                    controller: email,
                    enabled: !waiting,
                    autocorrect: false,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      hintText: 'you@example.com',
                    ),
                  ),
                ),
                labelled(
                  'SkillMate password',
                  TextField(
                    controller: password,
                    enabled: !waiting,
                    obscureText: !reveal,
                    enableSuggestions: false,
                    autocorrect: false,
                    autofillHints: [
                      signup
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    onSubmitted: (_) => run(submit),
                    decoration: InputDecoration(
                      hintText: signup
                          ? 'At least 8 characters'
                          : 'Enter your password',
                      suffixIcon: IconButton(
                        tooltip: reveal ? 'Hide password' : 'Show password',
                        icon: Icon(
                          reveal ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => setState(() => reveal = !reveal),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ],
          if (waiting) const LinearProgressIndicator(),
          if (error != null || notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: txt(
                error ?? notice!,
                14,
                FontWeight.w500,
                error == null ? c.colors.onSurface : c.colors.error,
              ),
            ),
          if (!local) ...[
            button(switch (step) {
              _Step.signup => 'Create account',
              _Step.confirm => 'Verify and continue',
              _Step.login => 'Sign in',
            }, waiting ? null : () => run(submit)),
            gap,
            if (confirm) ...[
              TextButton(
                onPressed: waiting ? null : () => run(resend),
                child: const Text('Resend code'),
              ),
              TextButton(
                onPressed: waiting ? null : () => showStep(_Step.signup),
                child: const Text('Change email'),
              ),
            ],
            TextButton(
              onPressed: waiting
                  ? null
                  : () => showStep(
                      step == _Step.login ? _Step.signup : _Step.login,
                    ),
              child: Text(
                step == _Step.login
                    ? 'New to SkillMate? Create account'
                    : 'Already have an account? Sign in',
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
