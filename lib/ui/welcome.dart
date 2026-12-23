part of '../main.dart';

class Welcome extends StatefulWidget {
  const Welcome(this.done, {super.key});
  final ValueChanged<bool> done;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with TickerProviderStateMixin {
  final pager = PageController();
  late final launch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2700),
  );
  late final orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  int page = 0;
  bool reduced = false;

  @override
  void initState() {
    super.initState();
    launch.addStatusListener((status) {
      if (status == AnimationStatus.completed) _syncOrbit();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      launch.value = 1;
    } else if (launch.isDismissed) {
      launch.forward();
    }
    _syncOrbit();
  }

  void _syncOrbit() {
    if (page == 0 && launch.isCompleted && !reduced) {
      if (!orbit.isAnimating) orbit.repeat();
    } else {
      orbit.stop();
    }
  }

  @override
  void dispose() {
    launch.dispose();
    orbit.dispose();
    pager.dispose();
    super.dispose();
  }

  void _turn(int index) {
    if (reduced) {
      pager.jumpToPage(index);
    } else {
      pager.animateToPage(
        index,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (c, box) {
          final height = math.max(510.0, box.maxHeight);
          return SingleChildScrollView(
            child: SizedBox(
              height: height,
              child: AnimatedBuilder(
                animation: launch,
                builder: (_, _) => _frame(c, box.maxWidth, height),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _frame(BuildContext c, double width, double height) {
    final compact = height < 705;
    final inset = width < 365 ? 15.0 : 21.0;
    final header = compact ? 54.0 : 68.0;
    final footer = compact ? 135.0 : 167.0;
    final artHeight = height - header - footer - (compact ? 94 : 133);
    final diameter = math.min(width - inset * 1.6, artHeight * .94);
    final markSize = diameter * .235;
    final ms = launch.value * launch.duration!.inMilliseconds;
    final reveal = _phase(ms, 1720, 520);
    final locked = ms < 1910;
    // Hand the logo to the swipeable page once it reaches the center ring.
    final dock = _phase(ms, 1400, 760);
    final origin = height / 2 - 30;
    final target = header + artHeight / 2;
    final wordmark = _phase(ms, 370, 420);
    final pages = PageView(
      controller: pager,
      onPageChanged: (i) {
        setState(() => page = i);
        _syncOrbit();
      },
      children: [
        Column(
          children: [
            SizedBox(
              height: artHeight,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _Orbit(diameter, ms, orbit),
                  if (dock == 1) _SwapMark(size: markSize),
                ],
              ),
            ),
            Expanded(
              child: Opacity(
                opacity: reveal,
                child: _caption(c, false, compact, inset),
              ),
            ),
          ],
        ),
        Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: inset + 4),
                child: _SwapExample(page == 1),
              ),
            ),
            SizedBox(
              height: compact ? 139 : 184,
              child: _caption(c, true, compact, inset),
            ),
          ],
        ),
      ],
    );
    final content = Column(
      children: [
        Opacity(
          opacity: reveal,
          child: SizedBox(height: header, child: _header(c, inset, compact)),
        ),
        Expanded(child: pages),
        Opacity(
          opacity: _phase(ms, 1880, 520),
          child: SizedBox(height: footer, child: _actions(c, inset, compact)),
        ),
      ],
    );

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ExcludeSemantics(
          excluding: locked,
          child: IgnorePointer(ignoring: locked, child: content),
        ),
        if (dock < 1)
          Positioned(
            top: origin + (target - origin) * dock - markSize / 2,
            child: Transform.scale(
              scale: 1.12 - .12 * dock,
              child: _SwapMark(size: markSize, elapsed: ms),
            ),
          ),
        if (ms < 1780)
          Positioned(
            top: height / 2 + 32 + 16 * (1 - wordmark),
            child: Opacity(
              opacity: wordmark * (1 - _phase(ms, 1335, 425)),
              child: headline('SkillMate', 49),
            ),
          ),
        if (locked)
          Positioned.fill(
            child: Semantics(
              label: 'Skip SkillMate animation',
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => launch.value = 1,
              ),
            ),
          ),
      ],
    );
  }

  Widget _header(BuildContext c, double inset, bool compact) => Padding(
    padding: EdgeInsets.fromLTRB(inset + 2, compact ? 0 : 12, 8, 0),
    child: Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'SkillMate',
              style: style(
                22,
                w: FontWeight.w700,
              ).copyWith(letterSpacing: -1.2),
            ),
          ),
        ),
        TextButton(
          onPressed: () => widget.done(true),
          child: txt('Skip', 15, FontWeight.w500, c.muted),
        ),
      ],
    ),
  );

  Widget _caption(BuildContext c, bool second, bool compact, double inset) {
    final size = compact
        ? 36.0
        : second
        ? 46.0
        : 41.0;
    final textStyle = TextStyle(
      fontFamily: 'Newsreader',
      fontSize: size,
      fontWeight: FontWeight.w500,
      height: 1.08,
      letterSpacing: -size * .05,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: col([
            Text(
              second ? 'Swap skills,' : 'Learn any skill.',
              style: textStyle,
            ),
            Text(
              second ? 'grow together.' : 'Teach what you know.',
              style: textStyle.copyWith(
                color: c.dark
                    ? const Color(0xffffad76)
                    : const Color(0xffbb501e),
              ),
            ),
            if (second) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: 320,
                child: Text(
                  'Match with people who know what you want to learn — and want to learn what you know.',
                  textAlign: TextAlign.center,
                  style: style(15.5, c: c.muted),
                ),
              ),
            ],
          ], center: true),
        ),
      ),
    );
  }

  Widget _actions(BuildContext c, double inset, bool compact) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 2; i++)
              AnimatedContainer(
                duration: motionTime(c, 180),
                width: i == page ? 21 : 6,
                height: 6,
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: i == page ? c.colors.primary : c.line,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ],
        ),
        SizedBox(height: compact ? 12 : 24),
        Expanded(
          child: Center(
            child: SizedBox(
              width: double.infinity,
              height: compact ? 48 : 54,
              child: FilledButton(
                onPressed: page == 1
                    ? () => widget.done(false)
                    : () => _turn(1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      txt(
                        page == 0 ? 'Next' : 'Get Started',
                        16,
                        FontWeight.w600,
                      ),
                      hgap,
                      const Icon(Icons.arrow_forward_rounded, size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: page == 1 ? () => _turn(0) : () => widget.done(true),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              page == 1
                  ? 'Back'
                  : local
                  ? 'Choose a student'
                  : 'I already have an account',
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 14),
      ],
    ),
  );
}

class Login extends StatefulWidget {
  const Login({super.key, this.signIn = false});
  final bool signIn;
  @override
  State<Login> createState() => _LoginState();
}

enum _Step { signup, confirm, login }

class _LoginState extends State<Login> {
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  late _Step step = widget.signIn ? _Step.login : _Step.signup;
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
          const Center(child: _SwapMark(size: 56)),
          space,
          Center(child: headline(heading, 36, TextAlign.center)),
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
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: title(fixtures[i], 16),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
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
