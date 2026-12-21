part of '../main.dart';

// Appearance belongs to this device, independent of the signed-in student.
final appearance = Appearance();

class Appearance extends ValueNotifier<ThemeMode> {
  Appearance() : super(ThemeMode.system);
  static const _key = 'skillmate.themeMode';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      value =
          ThemeMode.values.where((m) => m.name == saved).firstOrNull ??
          ThemeMode.system;
    } catch (_) {
      // Storage can be unavailable in a private browser window.
      value = ThemeMode.system;
    }
  }

  Future<bool> select(ThemeMode mode) async {
    value = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(_key, mode.name);
    } catch (_) {
      return false;
    }
  }
}

extension _AppearanceColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get dark => colors.brightness == Brightness.dark;
  Color get card => colors.surfaceContainerLow;
  Color get muted => colors.onSurfaceVariant;
  Color get line => colors.outlineVariant;
  Color get cool => colors.secondaryContainer;
  Color get success => colors.tertiaryContainer;
  Color get warm => dark ? const Color(0xff502e27) : peach;
  Color get warningText =>
      dark ? const Color(0xffffae89) : const Color(0xffa43712);
}

final lightTheme = _theme(Brightness.light);
final darkTheme = _theme(Brightness.dark);

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: navy,
    brightness: brightness,
    primary: dark ? const Color(0xffb6caff) : navy,
    onPrimary: dark ? const Color(0xff13254b) : Colors.white,
    surface: dark ? const Color(0xff111724) : paper,
    surfaceContainerLow: dark ? const Color(0xff202a3c) : Colors.white,
    onSurface: dark ? const Color(0xffeff3ff) : navy,
    onSurfaceVariant: dark ? const Color(0xffb4bfd6) : muted,
    outlineVariant: dark ? const Color(0xff424f66) : line,
    secondaryContainer: dark ? const Color(0xff233b5b) : ice,
    onSecondaryContainer: dark
        ? const Color(0xffacd4ff)
        : const Color(0xff1e4f8f),
    tertiaryContainer: dark ? const Color(0xff173e38) : mint,
    onTertiaryContainer: dark
        ? const Color(0xff83e6c2)
        : const Color(0xff0f6b4a),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: 'Poppins',
      bodyColor: colors.onSurface,
      displayColor: colors.onSurface,
    ),
    appBarTheme: AppBarTheme(
      centerTitle: true,
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        color: colors.onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: colors.primary),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      hintStyle: style(14, c: colors.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: border(colors.outlineVariant),
      focusedBorder: border(blue),
      border: border(colors.outlineVariant),
    ),
  );
}
