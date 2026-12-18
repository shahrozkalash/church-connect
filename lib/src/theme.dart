part of '../main.dart';

// ---------------------------------------------------------------------------
// Church Connect design system (v1.1.0 professional recomposition)
// Dignified church-admin direction: deep navy + warm gold on warm paper.
// ---------------------------------------------------------------------------

class CC {
  CC._();
  static const navy = Color(0xFF10243E);
  static const navyDeep = Color(0xFF0A1830);
  static const navySoft = Color(0xFF1B3557);
  static const gold = Color(0xFFC6A15B);
  static const goldDark = Color(0xFF9A7B3F);
  static const goldTint = Color(0xFFF3EAD3);
  static const paper = Color(0xFFF6F3EC);
  static const card = Colors.white;
  static const border = Color(0xFFE7DFCE);
  static const ink = Color(0xFF17212B);
  static const muted = Color(0xFF66707C);
  static const danger = Color(0xFFB3261E);
  static const success = Color(0xFF1E7A46);
}

// Backwards-compatible aliases used across screens.
const ink = CC.ink;
const gold = CC.gold;
const paper = CC.paper;

ThemeData churchTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: CC.navy,
    primary: CC.navy,
    secondary: CC.gold,
    surface: CC.card,
    error: CC.danger,
  );
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: CC.paper,
    colorScheme: scheme,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: CC.ink,
          height: 1.15),
      titleLarge:
          TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: CC.ink),
      titleMedium:
          TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CC.ink),
      titleSmall:
          TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CC.ink),
      bodyMedium: TextStyle(fontSize: 14, color: CC.ink, height: 1.35),
      bodySmall: TextStyle(fontSize: 12.5, color: CC.muted, height: 1.35),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: CC.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: CC.card,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: CC.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: CC.muted, fontWeight: FontWeight.w600),
      hintStyle: const TextStyle(color: Color(0xFF9AA3AD)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: CC.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: CC.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: CC.gold, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CC.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CC.navy,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: CC.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: CC.goldDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: CC.gold,
      foregroundColor: CC.navyDeep,
      elevation: 2,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      height: 68,
      indicatorColor: CC.goldTint,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected) ? CC.navy : CC.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? CC.navy : CC.muted,
            size: 24,
          )),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: CC.navy,
      side: const BorderSide(color: CC.border),
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: CC.ink),
      secondaryLabelStyle:
          const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: const TextStyle(
          fontSize: 19, fontWeight: FontWeight.w800, color: CC.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CC.navy,
      contentTextStyle:
          const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? Colors.white
              : const Color(0xFFB9C0C9)),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? CC.gold : const Color(0xFFE3E6EA)),
    ),
    dividerTheme: const DividerThemeData(color: CC.border, thickness: 1),
  );
}
