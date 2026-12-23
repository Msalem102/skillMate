import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Use the shipping typography in widget layout checks.
Future<void> testExecutable(FutureOr<void> Function() main) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (name, file) in [
    ('DM Sans', 'DMSans'),
    ('Newsreader', 'Newsreader'),
  ]) {
    final loader = FontLoader(name)
      ..addFont(rootBundle.load('assets/fonts/$file.ttf'));
    await loader.load();
  }
  await main();
}
