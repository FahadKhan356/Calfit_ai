import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  CALFIT AI — "VOLT" athletic design system
///
///  Dark-first, high-contrast, sporty. One loud accent (electric volt) on
///  near-black surfaces, condensed scoreboard numerals, flat cards with 1px
///  borders, no soft purple glows. Light mode mirrors the same structure on
///  chalk-white surfaces.
///
///  Usage inside widgets:
///     final c = context.cf;          // palette for the current brightness
///     color: c.surface, border: c.border, text: c.text ...
///     style: CFType.number(48, color: c.text)
///     style: CFType.label(color: c.textMuted)   // UPPERCASE eyebrow labels
/// ─────────────────────────────────────────────────────────────────────────
class CF {
  CF._();

  // ── Brand accent ─────────────────────────────────────────────────────────
  /// Electric volt — the single brand accent. Use for primary CTAs, active
  /// states, progress fills, calorie metrics. Text on volt must be [onVolt].
  static const Color volt = Color(0xFFC6F432);
  static const Color voltSoft = Color(0xFFDDFB7A);
  static const Color voltDeep = Color(0xFF4F6B00); // volt-family text on light
  static const Color onVolt = Color(0xFF0A0A0B);

  // ── Metric colours (consistent everywhere) ───────────────────────────────
  static const Color kcal = volt;
  static const Color protein = Color(0xFFFF4D6D);
  static const Color carbs = Color(0xFFFFB627);
  static const Color fat = Color(0xFF3D9BFF);
  static const Color water = Color(0xFF2FD5F5);
  static const Color burn = Color(0xFFFF6B2C);
  static const Color weight = Color(0xFFB98CFF);
  static const Color streak = Color(0xFFFF6B2C);
  static const Color xp = Color(0xFFFFD23F);

  // ── Status ───────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF3DDC84);
  static const Color warning = Color(0xFFFFB627);
  static const Color error = Color(0xFFFF453A);

  // ── Raw neutrals ─────────────────────────────────────────────────────────
  static const Color ink = Color(0xFF0A0A0B);
  static const Color chalk = Color(0xFFF2F2EE);

  // ── Geometry ─────────────────────────────────────────────────────────────
  static const double rCard = 22;
  static const double rTile = 16;
  static const double rButton = 16;
  static const double rPill = 999;
  static const double pagePad = 20;
  static const double gap = 12;

  static const CFPalette dark = CFPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0A0A0B),
    surface: Color(0xFF141416),
    surfaceAlt: Color(0xFF1C1C1F),
    surfaceHigh: Color(0xFF26262A),
    border: Color(0xFF2A2A2E),
    borderSubtle: Color(0xFF1F1F22),
    text: Color(0xFFF5F5F2),
    textMuted: Color(0xFFA1A1A6),
    textFaint: Color(0xFF6B6B70),
    accentText: volt,
    track: Color(0xFF26262A),
    nav: Color(0xFF141416),
  );

  static const CFPalette light = CFPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF2F2EE),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEAEAE4),
    surfaceHigh: Color(0xFFDEDED6),
    border: Color(0xFFE0E0D8),
    borderSubtle: Color(0xFFEDEDE7),
    text: Color(0xFF0A0A0B),
    textMuted: Color(0xFF5C5C60),
    textFaint: Color(0xFF8E8E93),
    accentText: voltDeep,
    track: Color(0xFFE6E6DF),
    nav: Color(0xFF0A0A0B),
  );
}

/// Brightness-aware neutral palette.
@immutable
class CFPalette {
  const CFPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceHigh,
    required this.border,
    required this.borderSubtle,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.accentText,
    required this.track,
    required this.nav,
  });

  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceHigh;
  final Color border;
  final Color borderSubtle;
  final Color text;
  final Color textMuted;
  final Color textFaint;

  /// Volt-family colour safe to use as *text/icon* on [surface].
  final Color accentText;

  /// Background track for progress bars / rings.
  final Color track;

  /// Bottom navigation bar fill (always dark – athletic look in both modes).
  final Color nav;

  bool get isDark => brightness == Brightness.dark;

  /// Standard flat card decoration.
  BoxDecoration card({double radius = CF.rCard, Color? color, Color? borderColor}) =>
      BoxDecoration(
        color: color ?? surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? border),
      );

  /// Inner tile decoration (sits inside a card).
  BoxDecoration tile({double radius = CF.rTile, Color? color}) => BoxDecoration(
        color: color ?? surfaceAlt,
        borderRadius: BorderRadius.circular(radius),
      );
}

extension CFContext on BuildContext {
  CFPalette get cf =>
      Theme.of(this).brightness == Brightness.dark ? CF.dark : CF.light;
}

/// Typography: Barlow Condensed for numbers & display, Inter for UI text.
class CFType {
  CFType._();

  /// Scoreboard numerals – big condensed figures for metrics.
  static TextStyle number(double size,
          {Color? color, FontWeight weight = FontWeight.w700, double? height}) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height ?? 1.0,
        letterSpacing: -0.5,
      );

  /// Display headline – condensed, heavy, tight. Prefer UPPERCASE strings.
  static TextStyle display(double size, {Color? color, FontWeight weight = FontWeight.w800}) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.05,
        letterSpacing: 0.2,
      );

  /// Small uppercase eyebrow label (e.g. "TODAY", "PROTEIN").
  static TextStyle label({Color? color, double size = 11, FontWeight weight = FontWeight.w700}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: 1.2,
      );

  static TextStyle title(double size, {Color? color, FontWeight weight = FontWeight.w700}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: -0.2,
      );

  static TextStyle body(double size,
          {Color? color, FontWeight weight = FontWeight.w500, double height = 1.4}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );
}
