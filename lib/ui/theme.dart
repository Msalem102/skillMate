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
  Color get warm => dark ? const Color(0xff473328) : peach;
  Color get warningText =>
      dark ? const Color(0xffffae89) : const Color(0xffa43712);
}

final lightTheme = _theme(Brightness.light);
final darkTheme = _theme(Brightness.dark);

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final inkColor = dark ? const Color(0xfff7f4ed) : ink;
  final background = dark ? const Color(0xff1e1e1d) : paper;
  final card = dark ? const Color(0xff2c2c2a) : Colors.white;
  final soft = dark ? const Color(0xff383836) : const Color(0xfff2f0eb);
  final colors = ColorScheme.fromSeed(
    seedColor: ink,
    brightness: brightness,
    primary: inkColor,
    onPrimary: background,
    primaryContainer: soft,
    onPrimaryContainer: inkColor,
    surface: background,
    surfaceContainer: card,
    surfaceContainerLow: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    surfaceTint: Colors.transparent,
    onSurface: inkColor,
    onSurfaceVariant: dark ? const Color(0xffbdbab1) : muted,
    outlineVariant: dark ? const Color(0xff41413e) : line,
    secondary: inkColor,
    secondaryContainer: soft,
    onSecondaryContainer: inkColor,
    tertiaryContainer: dark ? const Color(0xff334237) : const Color(0xffe6eee6),
    onTertiaryContainer: dark
        ? const Color(0xffa1ceae)
        : const Color(0xff35654b),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'DM Sans',
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: 'DM Sans',
      bodyColor: inkColor,
      displayColor: inkColor,
    ),
    dividerColor: colors.outlineVariant,
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: inkColor,
      contentTextStyle: TextStyle(color: background, fontFamily: 'DM Sans'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: true,
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'DM Sans',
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
      enabledBorder: border(card),
      focusedBorder: border(inkColor),
      border: border(colors.outlineVariant),
    ),
  );
}
