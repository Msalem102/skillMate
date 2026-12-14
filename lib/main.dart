import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'store.dart';

part 'ui/common.dart';
part 'ui/welcome.dart';
part 'ui/explore.dart';
part 'ui/profile.dart';
part 'ui/forms.dart';
part 'ui/deals.dart';
part 'ui/messages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!local) {
    await Supabase.initialize(url: url, publishableKey: key);
    if (Supabase.instance.client.auth.currentSession != null) {
      try {
        await store.enter();
      } catch (_) {}
    }
  }
  runApp(const SkillMate());
}

class SkillMate extends StatelessWidget {
  const SkillMate({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SkillMate',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Poppins',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        surface: paper,
      ),
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: 'Poppins',
        bodyColor: navy,
        displayColor: navy,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: paper,
        foregroundColor: navy,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          color: navy,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: navy),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: style(14, c: muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        enabledBorder: border(line),
        focusedBorder: border(blue),
        border: border(line),
      ),
    ),
    builder: (context, child) => ColoredBox(
      color: const Color(0xffdfe5f2),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ClipRect(child: child),
        ),
      ),
    ),
    home: const Gate(),
  );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool intro = true;
  @override
  Widget build(BuildContext c) => watch(() {
    if (store.ready) return const Home();
    if (store.me != null) return const ProfileForm();
    if (intro) return Welcome(() => setState(() => intro = false));
    return const Login();
  });
}
