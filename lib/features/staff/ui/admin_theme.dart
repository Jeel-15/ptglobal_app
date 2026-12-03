import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';

/// Colours of the staff (admin) app: navy, white and grey. Any other colour
/// appears only where it tells something about the data.
/// See docs/mobile-app/23-ADMIN-DESIGN-SYSTEM.md.
class Adm {
  Adm._();

  static const bg = Color(0xFFF4F5F8);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE6E8EF);
  static const lineStrong = Color(0xFFD2D6E1);
  static const ink = Ptg.navy;
  static const muted = Color(0xFF5A6280);

  /// The band at the top of a page and the main button.
  static const navy = Color(0xFF1D2B53);
  static const onNavySoft = Color(0xFFC5CDE3);

  /// Behind icons and initials.
  static const tile = Color(0xFFEDF0F6);

  /// Links and the selected bottom tab only.
  static const accent = Ptg.tealDark;
  static const accentTint = Color(0xFFE3F3F3);

  // Meaning only: good, waiting, bad / destructive, changed.
  static const ok = Color(0xFF12703F);
  static const okTint = Color(0xFFE6F4EC);
  static const warn = Color(0xFF8A5200);
  static const warnTint = Color(0xFFFCF0D9);
  static const bad = Color(0xFFA82A39);
  static const badTint = Color(0xFFFBEBED);
  static const info = Color(0xFF1D5C99);
  static const infoTint = Color(0xFFE8F0FA);
  static const neutralTint = tile;

  /// Status fills of bars and dots (checked with the data-viz validator; always
  /// shown with their word and number).
  static const okMark = Color(0xFF1F8A5B);
  static const warnMark = Color(0xFFD08A1E);
  static const badMark = Color(0xFFC0434E);

  /// Lifts a white card off the page.
  static const shadow = [
    BoxShadow(color: Color(0x0F142150), blurRadius: 14, offset: Offset(0, 5)),
    BoxShadow(color: Color(0x0A142150), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const radius = 18.0;
  static const radiusSmall = 12.0;
}

/// Text of the staff app: one family, three weights, no display font.
class AdmText {
  AdmText._();

  static TextStyle hero([Color color = Colors.white]) =>
      PtgText.body(24, color: color, weight: 800, height: 1.2, spacing: -.3);
  static TextStyle title([Color color = Adm.ink]) =>
      PtgText.body(18, color: color, weight: 800, height: 1.25);
  static TextStyle strong([Color color = Adm.ink]) =>
      PtgText.body(15, color: color, weight: 800, height: 1.3);
  static TextStyle body([Color color = Adm.ink]) =>
      PtgText.body(14.5, color: color, weight: 600, height: 1.4);
  static TextStyle small([Color color = Adm.muted]) =>
      PtgText.body(13, color: color, weight: 600, height: 1.35);
  static TextStyle label([Color color = Adm.muted]) =>
      PtgText.body(12.5, color: color, weight: 800, height: 1.3);
  static TextStyle figure([Color color = Adm.ink]) =>
      PtgText.body(30, color: color, weight: 800, height: 1.1, spacing: -.5);
}

/// White status-bar icons, for pages that start with the dark band.
const admOnHero = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// The whole theme of the staff app. Buttons, boxes, dialogs, sheets and the
/// bottom bar come from here, so a screen does not style them again.
ThemeData buildAdminTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Ptg.teal,
        brightness: Brightness.light,
      ).copyWith(
        primary: Adm.navy,
        onPrimary: Colors.white,
        secondary: Adm.accent,
        secondaryContainer: Adm.accentTint,
        onSecondaryContainer: Adm.ink,
        surface: Adm.surface,
        onSurface: Adm.ink,
        error: Adm.bad,
        outline: Adm.lineStrong,
        outlineVariant: Adm.line,
      );
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder box(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Adm.radiusSmall),
    borderSide: BorderSide(color: c, width: w),
  );
  final button = AdmText.strong();

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: Adm.bg,
    extensions: const [PlainUi()],
    appBarTheme: AppBarTheme(
      backgroundColor: Adm.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Adm.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AdmText.title(),
      systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Adm.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF7F8FD),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: AdmText.body(Adm.muted),
      errorMaxLines: 3,
      border: box(Adm.lineStrong),
      enabledBorder: box(Adm.line),
      disabledBorder: box(Adm.line),
      focusedBorder: box(Adm.navy, 2),
      errorBorder: box(Adm.bad),
      focusedErrorBorder: box(Adm.bad, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        textStyle: button,
        shape: round(Adm.radiusSmall),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        foregroundColor: Adm.ink,
        backgroundColor: Adm.surface,
        textStyle: button,
        side: const BorderSide(color: Adm.lineStrong),
        shape: round(Adm.radiusSmall),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Adm.accent,
        textStyle: button,
        shape: round(Adm.radiusSmall),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: Adm.tile,
        selectedForegroundColor: Adm.navy,
        textStyle: button,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Adm.navy : null,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: round(6),
      side: const BorderSide(color: Adm.muted, width: 1.6),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Adm.navy : null,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Adm.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AdmText.title(),
      contentTextStyle: AdmText.body(),
      shape: round(22),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Adm.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Adm.surface,
      surfaceTintColor: Colors.transparent,
      textStyle: AdmText.body(),
      shape: round(Adm.radiusSmall),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Adm.surface,
      selectedColor: Adm.tile,
      checkmarkColor: Adm.navy,
      labelStyle: AdmText.label(Adm.ink),
      side: const BorderSide(color: Adm.lineStrong),
      shape: round(10),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Adm.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Adm.accentTint,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => AdmText.label(
          s.contains(WidgetState.selected) ? Adm.accent : Adm.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? Adm.accent : Adm.muted,
        ),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Adm.navy),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Adm.navy,
      selectionColor: Color(0x331D2B53),
      selectionHandleColor: Adm.navy,
    ),
  );
}
