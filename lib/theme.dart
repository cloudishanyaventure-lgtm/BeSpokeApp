import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ---- design tokens (MOBILE_APP.md §1) -------------------------------------

const bg = Color(0xFFFDF3EF); // warm blush app background
const surface = Color(0xFFFFFFFF); // cards
const surfaceTint = Color(0xFFFBEDE6); // banners, chips, inset panels
const terra = Color(0xFFB4552D); // brand, primary, active tab, links
const terraDeep = Color(0xFF9A4525); // pressed
const ink = Color(0xFF2B2523); // headings and body
const inkMuted = Color(0xFF6B615C); // secondary text
const inkFaint = Color(0xFF9C918B); // captions, inactive tabs
const line = Color(0xFFEFE2DC); // hairlines, borders
const good = Color(0xFF3F6C51);
const goodSoft = Color(0xFFE8F0EA);
const warn = Color(0xFFB7791F);
const warnSoft = Color(0xFFF9EFDC);
const bad = Color(0xFFB3403A);

/// Screen padding / card padding / gap rhythm.
const screenPad = EdgeInsets.all(20);
const cardRadius = BorderRadius.all(Radius.circular(16));
const pillRadius = BorderRadius.all(Radius.circular(999));
const hairline = BorderSide(color: line, width: 1);

// ---- type -----------------------------------------------------------------

/// Fraunces — screen titles, card titles, numbers.
TextStyle display(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w600,
  FontStyle? style,
  double? height,
}) =>
    GoogleFonts.fraunces(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontStyle: style,
      height: height,
    );

/// Inter — body and UI.
TextStyle bodyText(
  double size, {
  Color color = inkMuted,
  FontWeight weight = FontWeight.w400,
  double height = 1.45,
  FontStyle? style,
  double? letterSpacing,
}) =>
    GoogleFonts.inter(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
      fontStyle: style,
      letterSpacing: letterSpacing,
    );

/// Inter 11sp, tracked, uppercase — the micro-label.
TextStyle microStyle({Color color = inkFaint, FontWeight weight = FontWeight.w600}) =>
    GoogleFonts.inter(
      fontSize: 11,
      color: color,
      fontWeight: weight,
      letterSpacing: 1.4,
      height: 1.2,
    );

// ---- theme ----------------------------------------------------------------

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: terra,
    onPrimary: Colors.white,
    secondary: terra,
    onSecondary: Colors.white,
    surface: surface,
    onSurface: ink,
    surfaceContainerHighest: surfaceTint,
    error: bad,
    onError: Colors.white,
    outline: line,
  );

  InputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: 1),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    dividerColor: line,
    splashColor: terra.withValues(alpha: 0.06),
    highlightColor: terra.withValues(alpha: 0.04),
    textTheme: GoogleFonts.interTextTheme().apply(bodyColor: ink, displayColor: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: display(20, weight: FontWeight.w600),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
    iconTheme: const IconThemeData(color: ink, size: 22),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: terra,
      linearTrackColor: line,
      circularTrackColor: Colors.transparent,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: terra,
      selectionHandleColor: terra,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: terra,
        foregroundColor: Colors.white,
        disabledBackgroundColor: terra.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: hairline,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: terra,
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: terra,
      foregroundColor: Colors.white,
      elevation: 3,
      shape: CircleBorder(),
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: terra,
      side: hairline,
      shape: const StadiumBorder(),
      labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500, color: ink),
      secondaryLabelStyle: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: cardRadius),
      titleTextStyle: display(18),
      contentTextStyle: bodyText(14),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: GoogleFonts.inter(fontSize: 14, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: pillRadius),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: bodyText(15, color: inkFaint),
      labelStyle: bodyText(15, color: inkMuted),
      enabledBorder: border(line),
      border: border(line),
      focusedBorder: border(terra),
      errorBorder: border(bad),
      focusedErrorBorder: border(bad),
      errorStyle: bodyText(12, color: bad),
    ),
  );
}
