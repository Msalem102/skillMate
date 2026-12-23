import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appearance.value = ThemeMode.system;
  });

  test('a fresh appearance controller restores each saved choice', () async {
    final controller = Appearance();
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      expect(await controller.select(mode), isTrue);
      final restored = Appearance();
      await restored.load();
      expect(restored.value, mode);
    }
  });

  testWidgets('Profile changes the theme without losing the current tab', (
    tester,
  ) async {
    final fonts = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await tester.runAsync(fonts.load);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final device = tester.binding.platformDispatcher;
    device.platformBrightnessTestValue = Brightness.light;
    addTearDown(device.clearPlatformBrightnessTestValue);
    store.state = {
      'me': 'a',
      'profiles': [
        for (final id in ['a', 'b'])
          {
            'id': id,
            'name': id == 'a' ? 'Mohamed Salem' : 'Elif Kaya',
            'department': 'Engineering',
            'year': '2nd year',
            'completed': 0,
            'color': 0,
            'bio': '',
          },
      ],
      'wallet': {'available': 90, 'held': 0},
      'offers': [
        {
          'id': 'poster',
          'owner': 'b',
          'active': true,
          'title': 'Poster design',
          'description': 'Student club posters',
          'category': 'Design',
          'modes': ['swap', 'hours'],
          'price': 0,
          'art': '',
        },
      ],
    };
    addTearDown(store.clearSession);
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    ThemeData theme() => Theme.of(tester.element(find.byType(Home)));
    Color? navigationColor() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byWidget(
                  tester
                      .widget<Scaffold>(find.byType(Scaffold))
                      .bottomNavigationBar!,
                ),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    await tester.pumpWidget(const SkillMate());
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.light);
    expect(navigationColor(), Colors.white);
    await tap('Profile');
    await tap('Appearance');
    await tap('Dark');
    expect(find.text('My profile'), findsOneWidget);
    expect(theme().brightness, Brightness.dark);
    expect(navigationColor(), darkTheme.colorScheme.surfaceContainerLow);
    expect(navigationColor(), isNot(Colors.white));
    final restored = Appearance();
    await restored.load();
    expect(restored.value, ThemeMode.dark);

    await tap('Explore');
    expect(find.text('Poster design'), findsOneWidget);
    expect(theme().inputDecorationTheme.fillColor, navigationColor());
    await tap('Profile');
    await tap('Appearance');
    await tap('Light');
    device.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.light);
    await tap('Appearance');
    await tap('System');
    expect(theme().brightness, Brightness.dark);
    device.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.light);
    expect(navigationColor(), Colors.white);
  });
}
