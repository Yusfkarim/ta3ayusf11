import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central design system — REAL 3D claymorphism (round 11).
///
/// Light comes from the top. Every raised surface carries:
///   * a 2-stop vertical gradient (lighter warm tint at top -> deeper tone
///     at bottom) so the top edge catches the light, and
///   * a thin light top edge (1px near-white border on top, darker warm
///     border on the other sides), and
///   * TWO static shadows: a tight dark "key" shadow directly under the
///     element + a larger soft "ambient" shadow further down.
///
/// Depth layers (deepest -> most raised), distinguished by shadow size,
/// offset and darkness:
///   L0 background cream #F7F0E3 — flat, no shadow.
///   L1 raised card    — key (0,3) blur 8  @22% + ambient (0,12) blur 24 @12%
///   L2 buttons/inputs — key (0,4) blur 10 @25% + ambient (0,10) blur 20 @14%
///   L3 floating bar / dialogs / FAB / chat input —
///                       key (0,6) blur 12 @25% + ambient (0,18) blur 28 @16%
///   Pressed state     — key (0,1) blur 4  @15% + ambient (0,4)  blur 10 @8%
///
/// Performance: all shadows are STATIC lists (never animated — press
/// feedback swaps between two static shadow sets instantly and animates
/// only scale via transform + opacity). No BackdropFilter anywhere, no
/// layout animations, max blur 28 (ambient only).
class AppDesign {
  AppDesign._();

  // ── Core palette ──
  static const Color primary = Color(0xFFF97316);
  static const Color primaryDark = Color(0xFFEA580C);
  static const Color accent = Color(0xFFFB923C);
  static const Color amber = Color(0xFFF59E0B);
  static const Color success = Color(0xFF16A34A);
  static const Color actionPurple = Color(0xFF8B5CF6);

  // ── Light neutrals ──
  static const Color background = Color(0xFFF7F0E3);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF292524);
  static const Color textSecondary = Color(0xFF78716C);
  static const Color border = Color(0xFFEDE3D0);
  static const Color primarySoft = Color(0xFFFFEDD5);

  // ── Dark neutrals (warm darks) ──
  static const Color darkBackground = Color(0xFF1C1917);
  static const Color darkSurface = Color(0xFF292524);
  static const Color darkBorder = Color(0xFF44403C);
  static const Color darkTextPrimary = Color(0xFFFAF5EF);
  static const Color darkTextSecondary = Color(0xFFA8A29E);

  // ── Shadow colours: warm dark brown on light, black on dark ──
  static const Color shadowColor = Color(0xFF7C2D12);
  static const Color shadowColorDark = Colors.black;

  // ── Gradients ──
  // Surface: light top -> deeper warm cream bottom (top catches the light).
  static const LinearGradient surfaceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFFFF3E4)],
  );
  static const LinearGradient darkSurfaceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF322D29), Color(0xFF211D1A)],
  );

  // Primary 2-stop (kept from round 10 for existing usages).
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [accent, primaryDark],
  );

  // Glossy raised pills: light tint at top -> saturated body -> darker
  // bottom edge, so the button reads as a lit, pressable dome.
  static const LinearGradient glossyButtonGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFDBA74), Color(0xFFF97316), Color(0xFFC2410C)],
    stops: [0.0, 0.45, 1.0],
  );
  static const LinearGradient glossyGreenGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF86EFAC), Color(0xFF22C55E), Color(0xFF15803D)],
    stops: [0.0, 0.45, 1.0],
  );
  static const LinearGradient glossyPurpleGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFC4B5FD), Color(0xFF8B5CF6), Color(0xFF6D28D9)],
    stops: [0.0, 0.45, 1.0],
  );

  // ── Radii ──
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 22;
  static const double radiusXl = 28;
  static const double radiusPill = 999;

  // ── 3D shadow layers (two shadows max per surface) ──
  // L1 — raised card.
  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x387C2D12), // warm dark @ ~22%
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
        BoxShadow(
          color: Color(0x1F7C2D12), // warm dark @ ~12%
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ];

  // L1 dark-mode variant.
  static List<BoxShadow> get cardShadowDark => const [
        BoxShadow(
          color: Color(0x73000000), // black @ ~45%
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
        BoxShadow(
          color: Color(0x59000000), // black @ ~35%
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ];

  // L2 — buttons / inputs (more raised than cards).
  static List<BoxShadow> get buttonShadow => const [
        BoxShadow(
          color: Color(0x407C2D12), // ~25%
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color(0x247C2D12), // ~14%
          blurRadius: 20,
          offset: Offset(0, 10),
        ),
      ];

  static List<BoxShadow> get buttonShadowDark => const [
        BoxShadow(
          color: Color(0x80000000), // ~50%
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color(0x66000000), // ~40%
          blurRadius: 20,
          offset: Offset(0, 10),
        ),
      ];

  // L2b — inputs: slightly tighter than buttons so fields read as
  // inset-able but still raised above the card.
  static List<BoxShadow> get inputShadow => const [
        BoxShadow(
          color: Color(0x2E7C2D12), // ~18%
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color(0x1A7C2D12), // ~10%
          blurRadius: 16,
          offset: Offset(0, 8),
        ),
      ];

  // L3 — floating elements: bottom bar, dialogs, FAB, chat input.
  static List<BoxShadow> get floatingShadow => const [
        BoxShadow(
          color: Color(0x407C2D12), // ~25%
          blurRadius: 12,
          offset: Offset(0, 6),
        ),
        BoxShadow(
          color: Color(0x297C2D12), // ~16%
          blurRadius: 28,
          offset: Offset(0, 18),
        ),
      ];

  static List<BoxShadow> get floatingShadowDark => const [
        BoxShadow(
          color: Color(0x80000000),
          blurRadius: 12,
          offset: Offset(0, 6),
        ),
        BoxShadow(
          color: Color(0x73000000),
          blurRadius: 28,
          offset: Offset(0, 18),
        ),
      ];

  // Pressed state — shadows shrink (never animated, swapped instantly).
  static List<BoxShadow> get pressedShadow => const [
        BoxShadow(
          color: Color(0x267C2D12), // ~15%
          blurRadius: 4,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color(0x147C2D12), // ~8%
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get pressedButtonShadow => const [
        BoxShadow(
          color: Color(0x2E7C2D12), // ~18%
          blurRadius: 5,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color(0x1A7C2D12), // ~10%
          blurRadius: 12,
          offset: Offset(0, 5),
        ),
      ];

  // Backwards-compatible aliases (round 10 names).
  static List<BoxShadow> get softShadow => cardShadow;

  static List<BoxShadow> elevShadow(bool isDark) =>
      isDark ? buttonShadowDark : buttonShadow;

  // ── Animation tokens (transform + opacity only, never blur) ──
  static const double pressScale = 0.97;
  static const Duration pressDuration = Duration(milliseconds: 150);
  static const Duration entranceDuration = Duration(milliseconds: 250);
  static const Duration entranceStagger = Duration(milliseconds: 40);
  static const double entranceSlide = 12;

  // ── Light top edge + warm side/bottom borders ──
  // NOTE (Flutter constraint): a Border with non-uniform side colours
  // cannot be combined with a borderRadius ("A borderRadius can only be
  // given on borders with uniform colors") — it throws at paint time.
  // So the edge border is UNIFORM (warm border colour). The top-light
  // effect comes from the surface gradient itself (pure-white top stop)
  // plus the specular [TopHighlight] overlay in clay_widgets.dart,
  // which draws a soft 1.5px white line near the top of hero surfaces.
  static Border edgeBorder({required bool isDark}) => Border.all(
        color: isDark ? darkBorder : border,
        width: 1,
      );

  // ── Shared decorations ──

  /// L1 raised card: surface gradient + light top edge + two-layer shadow.
  static BoxDecoration cardDecoration({
    required bool isDark,
    double radius = radiusLg,
    bool pressed = false,
  }) =>
      BoxDecoration(
        gradient: isDark ? darkSurfaceGradient : surfaceGradient,
        borderRadius: BorderRadius.circular(radius),
        border: edgeBorder(isDark: isDark),
        boxShadow: pressed
            ? pressedShadow
            : (isDark ? cardShadowDark : cardShadow),
      );

  /// L2 raised card/button surface (one level above a plain card).
  static BoxDecoration raisedCardDecoration({
    required bool isDark,
    double radius = radiusLg,
    bool pressed = false,
  }) =>
      BoxDecoration(
        gradient: isDark ? darkSurfaceGradient : surfaceGradient,
        borderRadius: BorderRadius.circular(radius),
        border: edgeBorder(isDark: isDark),
        boxShadow: pressed
            ? pressedButtonShadow
            : (isDark ? buttonShadowDark : buttonShadow),
      );

  /// L2 input field: white/cream fill, light top edge, input shadows.
  static BoxDecoration inputDecoration({
    required bool isDark,
    double radius = radiusMd,
  }) =>
      BoxDecoration(
        color: isDark ? const Color(0xFF322D29) : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? darkBorder : const Color(0xFFF0E6D2),
          width: 1,
        ),
        boxShadow: inputShadow,
      );

  /// Glossy raised pill button: glossy gradient + light top edge +
  /// darker bottom edge + L2 shadows (or reduced pressed shadows).
  static BoxDecoration pillButtonDecoration({
    LinearGradient gradient = glossyButtonGradient,
    bool pressed = false,
    bool isDark = false,
  }) =>
      BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radiusPill),
        border: Border.all(
          color: Colors.white.withOpacity(0.28),
          width: 1,
        ),
        boxShadow: pressed
            ? pressedButtonShadow
            : (isDark ? buttonShadowDark : buttonShadow),
      );

  static BoxDecoration iconChip({required bool isDark}) => BoxDecoration(
        color: isDark ? primary.withOpacity(0.18) : primarySoft,
        borderRadius: BorderRadius.circular(radiusMd),
      );

  // ── Floating bottom bar (target style): most raised layer (L3) ──
  static BoxDecoration floatingBarDecoration({required bool isDark}) =>
      BoxDecoration(
        gradient: isDark ? darkSurfaceGradient : surfaceGradient,
        borderRadius: BorderRadius.circular(radiusXl),
        border: edgeBorder(isDark: isDark),
        boxShadow: isDark ? floatingShadowDark : floatingShadow,
      );

  // ── ThemeData ──

  static final ThemeData light = _buildLight();

  static ThemeData _buildLight() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
        primary: primary,
        secondary: accent,
        surface: surface,
      ),
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 4,
          shadowColor: shadowColor.withOpacity(0.35),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
          textStyle:
              GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: const BorderSide(color: primary),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: primarySoft,
        labelStyle: GoogleFonts.cairo(color: primaryDark),
        side: BorderSide.none,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
    );
  }

  static final ThemeData dark = _buildDark();

  static ThemeData _buildDark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: accent,
        secondary: primary,
        surface: darkSurface,
      ),
      scaffoldBackgroundColor: darkBackground,
    );

    return base.copyWith(
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: darkTextPrimary,
        displayColor: darkTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkSurface,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 4,
          shadowColor: Colors.black.withOpacity(0.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
          textStyle:
              GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: const BorderSide(color: accent),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusXl),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF292524),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: darkSurface,
        selectedItemColor: accent,
        unselectedItemColor: darkTextSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(color: darkBorder, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
    );
  }
}
