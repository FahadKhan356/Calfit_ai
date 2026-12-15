import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/cf_tokens.dart';

/// App-wide Material theme for Calfit AI ("VOLT" athletic design system).
/// All values derive from [CF] tokens in `core/theme/cf_tokens.dart`.
class AppTheme {
  static ThemeData get lightTheme => _build(CF.light);
  static ThemeData get darkTheme => _build(CF.dark);

  static ThemeData _build(CFPalette c) {
    final isDark = c.isDark;
    final base = ThemeData(brightness: c.brightness, useMaterial3: true);
    final inter = GoogleFonts.interTextTheme(base.textTheme);

    TextStyle cond(double s, [FontWeight w = FontWeight.w800]) =>
        GoogleFonts.barlowCondensed(fontSize: s, fontWeight: w, color: c.text, height: 1.05);
    TextStyle sans(double s, FontWeight w, Color col) =>
        GoogleFonts.inter(fontSize: s, fontWeight: w, color: col);

    final textTheme = inter.copyWith(
      displayLarge: cond(40),
      displayMedium: cond(34),
      displaySmall: cond(28),
      headlineLarge: cond(26),
      headlineMedium: cond(24, FontWeight.w700),
      headlineSmall: cond(22, FontWeight.w700),
      titleLarge: sans(18, FontWeight.w700, c.text),
      titleMedium: sans(16, FontWeight.w600, c.text),
      titleSmall: sans(14, FontWeight.w600, c.text),
      bodyLarge: sans(16, FontWeight.w400, c.text),
      bodyMedium: sans(14, FontWeight.w400, c.textMuted),
      bodySmall: sans(12, FontWeight.w400, c.textFaint),
      labelLarge: sans(14, FontWeight.w700, c.text),
      labelMedium: sans(12, FontWeight.w600, c.text),
      labelSmall: sans(10, FontWeight.w700, c.textMuted),
    );

    final scheme = ColorScheme(
      brightness: c.brightness,
      primary: isDark ? CF.volt : CF.ink,
      onPrimary: isDark ? CF.onVolt : CF.volt,
      primaryContainer: CF.volt,
      onPrimaryContainer: CF.onVolt,
      secondary: CF.volt,
      onSecondary: CF.onVolt,
      tertiary: CF.burn,
      onTertiary: Colors.white,
      error: CF.error,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.textMuted,
      surfaceContainerHighest: c.surfaceAlt,
      surfaceContainerHigh: c.surfaceAlt,
      surfaceContainer: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainerLowest: c.bg,
      outline: c.border,
      outlineVariant: c.borderSubtle,
      inverseSurface: isDark ? CF.chalk : CF.ink,
      onInverseSurface: isDark ? CF.ink : CF.chalk,
    );

    final buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(CF.rButton));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      cardColor: c.surface,
      dividerColor: c.border,
      primaryColor: CF.volt,
      splashFactory: InkSparkle.splashFactory,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: c.text),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.barlowCondensed(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: c.text,
          letterSpacing: 0.3,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: CF.volt,
          foregroundColor: CF.onVolt,
          disabledBackgroundColor: c.surfaceHigh,
          disabledForegroundColor: c.textFaint,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: buttonShape,
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.3),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: CF.volt,
          foregroundColor: CF.onVolt,
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.border, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: buttonShape,
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accentText,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceAlt,
        hintStyle: GoogleFonts.inter(color: c.textFaint, fontSize: 14),
        labelStyle: GoogleFonts.inter(color: c.textMuted, fontSize: 14),
        prefixIconColor: c.textMuted,
        suffixIconColor: c.textMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: isDark ? CF.volt : CF.ink, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.error, width: 1.6),
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rCard),
          side: BorderSide(color: c.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surfaceAlt,
        selectedColor: CF.volt,
        side: BorderSide(color: c.border),
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: c.text),
        secondaryLabelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: CF.onVolt),
        shape: const StadiumBorder(),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? CF.onVolt : c.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? CF.volt : c.surfaceHigh,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? CF.volt : Colors.transparent,
        ),
        checkColor: WidgetStateProperty.all(CF.onVolt),
        side: BorderSide(color: c.textFaint, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accentText : c.textFaint,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: CF.volt,
        inactiveTrackColor: c.track,
        thumbColor: CF.volt,
        overlayColor: CF.volt.withValues(alpha: 0.15),
        trackHeight: 6,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: isDark ? CF.volt : CF.ink,
        linearTrackColor: c.track,
        circularTrackColor: c.track,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: CF.volt,
        foregroundColor: CF.onVolt,
        elevation: 0,
        shape: CircleBorder(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.surface,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rCard),
          side: BorderSide(color: c.border),
        ),
        titleTextStyle: GoogleFonts.barlowCondensed(
          fontSize: 24, fontWeight: FontWeight.w800, color: c.text,
        ),
        contentTextStyle: GoogleFonts.inter(fontSize: 14, color: c.textMuted, height: 1.4),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? CF.chalk : CF.ink,
        contentTextStyle: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? CF.ink : CF.chalk,
        ),
        actionTextColor: isDark ? CF.voltDeep : CF.volt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: CF.onVolt,
        unselectedLabelColor: c.textMuted,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(color: CF.volt, borderRadius: BorderRadius.circular(CF.rPill)),
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textMuted,
        textColor: c.text,
        tileColor: Colors.transparent,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: CF.volt,
        unselectedItemColor: c.textFaint,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: CF.volt,
        headerForegroundColor: CF.onVolt,
        todayBorder: BorderSide(color: c.accentText),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? CF.volt : null,
        ),
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? CF.onVolt : c.text,
        ),
      ),
    );
  }

  /// Returns an [InputDecoration] that clears [ThemeData.inputDecorationTheme]
  /// fills and borders so a [TextField] inside a custom pill or container renders
  /// clean and spacious without a nested inner box.
  static InputDecoration borderlessDecoration({
    String? hintText,
    TextStyle? hintStyle,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? suffixText,
    TextStyle? suffixStyle,
    EdgeInsetsGeometry contentPadding = EdgeInsets.zero,
    bool isDense = false,
  }) =>
      InputDecoration(
        hintText: hintText,
        hintStyle: hintStyle,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        suffixText: suffixText,
        suffixStyle: suffixStyle,
        filled: false,
        fillColor: Colors.transparent,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        isDense: isDense,
        contentPadding: contentPadding,
      );
}

/// Legacy dark-mode token names, now mapped onto the VOLT dark palette so any
/// screen not yet migrated to `context.cf` still renders in the new style.
/// Prefer `context.cf` / [CF] in new code.
class AppDarkColors {
  static const Color background = Color(0xFF0A0A0B);
  static const Color surface = Color(0xFF141416);
  static const Color surfaceAlt = Color(0xFF1C1C1F);
  static const Color surfaceHighlight = Color(0xFF26262A);
  static const Color border = Color(0xFF2A2A2E);
  static const Color borderSubtle = Color(0xFF1F1F22);
  static const Color textPrimary = Color(0xFFF5F5F2);
  static const Color textSecondary = Color(0xFFA1A1A6);
  static const Color textTertiary = Color(0xFF6B6B70);
  static const Color accent = CF.volt;
  static const Color bottomNav = Color(0xFF141416);
}
