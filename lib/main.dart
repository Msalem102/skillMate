import 'dart:async';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'skill_hours.dart';
import 'matching.dart';
import 'store.dart';

part 'ui/common.dart';
part 'ui/theme.dart';
part 'ui/welcome.dart';
part 'ui/intro_art.dart';
part 'ui/explore.dart';
part 'ui/matches.dart';
part 'ui/offer_sort.dart';
part 'ui/profile.dart';
part 'ui/wallet.dart';
part 'ui/forms.dart';
part 'ui/deadline.dart';
part 'ui/safety.dart';
part 'ui/gallery.dart';
part 'ui/deals.dart';
part 'ui/action_inbox.dart';
part 'ui/messages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appearance.load();
  if (url.isNotEmpty) {
    final supabase = await Supabase.initialize(url: url, publishableKey: key);
    store.client = supabase.client;
  }
  runApp(const SkillMate());
}

class SkillMate extends StatelessWidget {
  const SkillMate({super.key});
  @override
  Widget build(BuildContext context) {
    final initial = store.session.value;
    // Replace the entire navigator, including open forms and dialogs, when
    // a session ends. Ordinary data refreshes leave the current route intact.
    return ValueListenableBuilder<int>(
      valueListenable: store.session,
      builder: (_, session, _) => ValueListenableBuilder<ThemeMode>(
        valueListenable: appearance,
        builder: (_, mode, _) => app(session, session == initial, mode),
      ),
    );
  }

  Widget app(int session, bool showIntro, ThemeMode mode) => MaterialApp(
    key: ValueKey(session),
    title: 'SkillMate',
    debugShowCheckedModeBanner: false,
    theme: lightTheme,
    darkTheme: darkTheme,
    themeMode: mode,
    builder: (context, child) => ColoredBox(
      color: context.dark ? const Color(0xff141413) : const Color(0xffeae8e2),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: watch(
            () => store.restricted
                ? const RestrictedAccount()
                : ClipRect(child: child),
          ),
        ),
      ),
    ),
    home: Gate(showIntro: showIntro),
  );
}

class Gate extends StatefulWidget {
  const Gate({super.key, this.showIntro = true});
  final bool showIntro;
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  late bool intro = widget.showIntro;
  bool returning = false;
  StreamSubscription<AuthState>? subscription;
  String? loadingUser;
  String? failure;

  @override
  void initState() {
    super.initState();
    final auth = store.client?.auth;
    if (auth == null) return;
    // Google may return to a running app or open a fresh browser page.
    subscription = auth.onAuthStateChange.listen(
      (event) {
        if (event.event == AuthChangeEvent.signedOut) {
          // A new listener can receive the previous sign-out again. The new
          // navigator is already clean and must not replace itself in a loop.
          if (auth.currentSession != null ||
              (store.me == null && loadingUser == null && failure == null)) {
            return;
          }
          loadingUser = null;
          failure = null;
          intro = false;
          store.clearSession();
        } else if (event.session != null &&
            event.session!.user.id == auth.currentUser?.id) {
          loadAccount(event.session!.user.id);
        }
      },
      onError: (Object error) {
        if (mounted && store.me == null) {
          // Google Cancel returns access_denied with an empty description.
          // Keep actual provider errors visible when they explain the denial.
          final cancelled =
              error is AuthException &&
              error.code == 'access_denied' &&
              error.message.trim().isEmpty;
          setState(() {
            intro = false;
            failure = cancelled ? null : humanError(error);
          });
        }
      },
    );
    final session = auth.currentSession;
    if (session != null) loadAccount(session.user.id);
  }

  Future<void> loadAccount(String id) async {
    if (loadingUser == id || store.me == id) return;
    if (store.me != null) {
      // The replacement Gate reads the new account from currentSession.
      store.clearSession();
      return;
    }
    setState(() {
      loadingUser = id;
      intro = false;
      failure = null;
    });
    try {
      await store.enter();
    } catch (error) {
      if (mounted && loadingUser == id) failure = humanError(error);
    } finally {
      if (mounted && loadingUser == id) setState(() => loadingUser = null);
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => watch(() {
    if (loadingUser != null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (failure != null) {
      final user = store.client?.auth.currentUser;
      return Scaffold(
        body: SafeArea(
          child: scroll([
            title('Couldn’t open SkillMate'),
            gap,
            sub(failure!, 14),
            space,
            button('Try again', () {
              if (user != null) {
                loadAccount(user.id);
              } else {
                setState(() => failure = null);
              }
            }),
            if (user != null)
              TextButton(onPressed: store.leave, child: const Text('Sign out')),
          ]),
        ),
      );
    }
    if (store.ready) return const Home();
    if (store.me != null) return const ProfileForm();
    if (intro) {
      return Welcome(
        (signIn) => setState(() {
          returning = signIn;
          intro = false;
        }),
      );
    }
    return Login(signIn: returning);
  });
}
