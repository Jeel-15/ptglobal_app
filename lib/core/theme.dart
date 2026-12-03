import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// PTGLOBALEDU brand tokens (docs/mobile-app/05-DESIGN-UX-GUIDELINES.md).
/// Dusk Blue #14213D · Teal #019FA2 · Orange #FC8F0C.
class Ptg {
  Ptg._();

  // Brand
  static const navy = Color(0xFF14213D);
  static const navyDeep = Color(0xFF0A1226);

  /// The dark "gallery room" behind artwork.
  static const room = Color(0xFF0F1626);
  static const navySoft = Color(0xFF223059);
  static const teal = Color(0xFF019FA2);
  static const tealLight = Color(0xFF3FD6D8);
  static const tealDark = Color(0xFF017377);
  static const orange = Color(0xFFFC8F0C);
  static const orangeLight = Color(0xFFFFB347);
  static const orangeDark = Color(0xFFC96F00);

  // Surfaces
  static const cream = Color(0xFFFFF9F0);
  static const white = Color(0xFFFFFFFF);
  static const tintTeal = Color(0xFFE7F8F8);
  static const tintOrange = Color(0xFFFFF1DD);
  static const tintNavy = Color(0xFFEDEFF6);

  // Neutrals
  static const line = Color(0xFFE3E5EB);
  static const lineDark = Color(0xFFC9CDD8);
  static const muted = Color(0xFF6B7391);
  static const danger = Color(0xFFE5484D);
  static const dangerDark = Color(0xFFB02A30);
  static const dangerTint = Color(0xFFFDECEC);
  static const gold = Color(0xFFFFC53D);

  // Motion
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 260);
  static const emphasis = Duration(milliseconds: 420);
}

/// Marks a theme as the plain one (the staff app): shared pieces then drop the
/// mascot and the playful buttons.
class PlainUi extends ThemeExtension<PlainUi> {
  const PlainUi();

  static bool of(BuildContext context) =>
      Theme.of(context).extension<PlainUi>() != null;

  @override
  PlainUi copyWith() => this;

  @override
  PlainUi lerp(ThemeExtension<PlainUi>? other, double t) => this;
}

/// Typography. Fredoka for display, Nunito for body. Both are variable fonts
/// so weights are set through the `wght` axis.
class PtgText {
  PtgText._();

  static TextStyle display(
    double size, {
    Color color = Ptg.navy,
    double weight = 650,
    double? height,
    double spacing = -0.2,
  }) => TextStyle(
    fontFamily: 'Fredoka',
    fontSize: size,
    color: color,
    height: height ?? 1.12,
    letterSpacing: spacing,
    fontVariations: [FontVariation('wght', weight)],
  );

  static TextStyle body(
    double size, {
    Color color = Ptg.navy,
    double weight = 600,
    double? height,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: 'Nunito',
    fontSize: size,
    color: color,
    height: height ?? 1.4,
    letterSpacing: spacing,
    fontVariations: [FontVariation('wght', weight)],
  );
}

ThemeData buildPtgTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Ptg.teal,
    primary: Ptg.teal,
    secondary: Ptg.orange,
    surface: Ptg.cream,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Ptg.cream,
    fontFamily: 'Nunito',
    // A see-through app bar would otherwise pick white status-bar icons, which
    // vanish on the cream background.
    appBarTheme: AppBarTheme(
      systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Ptg.teal,
      selectionColor: Color(0x3319B6B8),
      selectionHandleColor: Ptg.teal,
    ),
  );
}
