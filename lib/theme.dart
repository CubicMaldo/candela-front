import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// La brasa: the only brand colour. It marks what is live (embers, the mecha,
/// the heat) and the check-in, never a chip, a tab or a title.
const brasa = Color(0xFFE3884A);

/// The ember when it sits on the brand colour itself (check-in button on dark).
const brasaWarm = Color(0xFFFFF3E6);

/// Candela v3 "Mecha" tokens for one brightness. Resolve with
/// `context.palette`; auth and camera screens, which always sit at night,
/// use [CandelaPalette.night] directly.
@immutable
class CandelaPalette {
  const CandelaPalette({
    required this.dark,
    required this.bg,
    required this.s1,
    required this.s2,
    required this.t1,
    required this.t2,
    required this.t3,
    required this.line,
    required this.line2,
    required this.ink,
    required this.ember,
    required this.sage,
    required this.red,
    required this.primary,
    required this.onPrimary,
    required this.cta,
    required this.onCta,
    required this.ctaPoint,
    required this.nav,
    required this.scrim,
    required this.switchOff,
  });

  final bool dark;
  final Color bg;
  final Color s1;
  final Color s2;
  final Color t1;
  final Color t2;
  final Color t3;
  final Color line;
  final Color line2;

  /// Brasa as text and as the mecha stroke (contrast-tuned per brightness).
  final Color ink;

  /// Brasa as a fill: ember cores, live dots, the brand mark's point.
  final Color ember;
  final Color sage;
  final Color red;
  final Color primary;
  final Color onPrimary;

  /// Check-in actions: the floating button and "Hacer check-in aquí".
  final Color cta;
  final Color onCta;
  final Color ctaPoint;
  final Color nav;
  final Color scrim;
  final Color switchOff;

  static const night = CandelaPalette(
    dark: true,
    bg: Color(0xFF121110),
    s1: Color(0xFF1C1B19),
    s2: Color(0xFF262422),
    t1: Color(0xFFF2EFEA),
    t2: Color(0xFFA8A39C),
    t3: Color(0xFF847F78),
    line: Color(0x14F2EFEA),
    line2: Color(0x24F2EFEA),
    ink: brasa,
    ember: brasa,
    sage: Color(0xFF7FAE90),
    red: Color(0xFFE2726A),
    primary: Color(0xFFF2EFEA),
    onPrimary: Color(0xFF121110),
    cta: brasa,
    onCta: Color(0xFF121110),
    ctaPoint: brasaWarm,
    nav: Color(0xF0161514),
    scrim: Color(0x99000000),
    switchOff: Color(0xFF3A3734),
  );

  static const day = CandelaPalette(
    dark: false,
    bg: Color(0xFFF4F3F0),
    s1: Color(0xFFFFFFFF),
    s2: Color(0xFFEAE8E4),
    t1: Color(0xFF161513),
    t2: Color(0xFF5E5A55),
    t3: Color(0xFF736E68),
    line: Color(0x14161513),
    line2: Color(0x24161513),
    ink: Color(0xFFA4501C),
    ember: Color(0xFFD2733A),
    sage: Color(0xFF4A765B),
    red: Color(0xFFB3261E),
    primary: Color(0xFF161513),
    onPrimary: Color(0xFFFFFFFF),
    cta: Color(0xFF161513),
    onCta: Color(0xFFFFFFFF),
    ctaPoint: brasa,
    nav: Color(0xF0FFFFFF),
    scrim: Color(0x66161513),
    switchOff: Color(0xFFEAE8E4),
  );

  static CandelaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;

  /// Sheets sit on s1 at night and on the page background by day.
  Color get sheet => dark ? s1 : bg;

  /// Raised object fill (live row, segment knob) — one step above [sheet].
  Color get raised => dark ? s2 : s1;

  List<BoxShadow> get lift => dark
      ? const [
          BoxShadow(
            color: Color(0x80000000),
            offset: Offset(0, 8),
            blurRadius: 24,
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0F161513),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
          BoxShadow(
            color: Color(0x14161513),
            offset: Offset(0, 8),
            blurRadius: 24,
          ),
        ];

  List<BoxShadow> get liftSoft => dark ? const [] : lift.sublist(0, 1);
}

extension CandelaPaletteContext on BuildContext {
  CandelaPalette get palette => CandelaPalette.of(this);
}

const radiusCard = 16.0;
const radiusMedium = 12.0;
const radiusButton = 14.0;
const radiusSmall = 10.0;
const radiusSheet = 20.0;

const spacingScreen = 20.0;
const spacingCard = 16.0;
const spacingCardGap = 12.0;

/// Bottom inset that scrollable content must clear so nothing hides behind the
/// frosted tab bar and the raised check-in button.
const kBottomGap = 96.0;

/// Height of the bottom nav bar's content row (see `_NavBar`).
const kNavBarHeight = 56.0;

double bottomListGap(BuildContext context) =>
    kBottomGap + MediaQuery.of(context).padding.bottom;

/// Clearance for floating controls overlaid on a tab screen (the map's
/// buttons): nav bar height + device inset + one margin.
double navBarClearance(BuildContext context) =>
    kNavBarHeight + MediaQuery.of(context).padding.bottom + 16;

const kFontFamily = 'Bricolage';

/// The one text style constructor. Optical size follows the size; from 22 px
/// up the width narrows to 92 and tracking tightens to −2 %. Hierarchy comes
/// from size and colour, so only weights 400 and 500 exist.
TextStyle candelaType({
  double size = 15,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? letterSpacing,
  double? height,
  double? width,
  bool tabular = false,
}) {
  final wght = weight.value >= 500 ? 500.0 : 400.0;
  return TextStyle(
    fontFamily: kFontFamily,
    fontSize: size,
    fontWeight: wght == 500 ? FontWeight.w500 : FontWeight.w400,
    fontVariations: [
      FontVariation('wght', wght),
      FontVariation('wdth', width ?? (size >= 22 ? 92 : 100)),
      FontVariation('opsz', size.clamp(12, 96).toDouble()),
    ],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    letterSpacing: letterSpacing ?? (size >= 22 ? -0.02 * size : null),
    height: height,
    color: color,
  );
}

/// Screen titles ("¿Dónde estás?", "Planes", "Ajustes"): 34 px, width 88.
TextStyle displayType(Color color) => candelaType(
  size: 34,
  weight: FontWeight.w500,
  color: color,
  width: 88,
  letterSpacing: -0.8,
);

TextTheme _textTheme(CandelaPalette p) => TextTheme(
  displayLarge: displayType(p.t1),
  titleLarge: candelaType(size: 28, weight: FontWeight.w500, color: p.t1),
  titleMedium: candelaType(size: 22, weight: FontWeight.w500, color: p.t1),
  titleSmall: candelaType(size: 17, weight: FontWeight.w500, color: p.t1),
  bodyLarge: candelaType(size: 16, color: p.t1),
  bodyMedium: candelaType(size: 15, color: p.t1),
  labelLarge: candelaType(size: 15, weight: FontWeight.w500, color: p.t1),
  labelMedium: candelaType(size: 13, weight: FontWeight.w500, color: p.t1),
  bodySmall: candelaType(size: 13, color: p.t2),
  labelSmall: candelaType(size: 11, weight: FontWeight.w500, color: p.t3),
);

const _pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.android: CupertinoPageTransitionsBuilder(),
    TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
    TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
  },
);

class CandleTheme {
  static ThemeData light() => _build(CandelaPalette.day);
  static ThemeData dark() => _build(CandelaPalette.night);

  static ThemeData _build(CandelaPalette p) {
    final text = _textTheme(p);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusButton),
    );
    final buttonText = candelaType(size: 15, weight: FontWeight.w500);
    OutlineInputBorder box(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusMedium),
      borderSide: BorderSide(color: c, width: w),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: p.dark ? Brightness.dark : Brightness.light,
      fontFamily: kFontFamily,
      pageTransitionsTheme: _pageTransitions,
      scaffoldBackgroundColor: p.bg,
      splashFactory: NoSplash.splashFactory,
      colorScheme: ColorScheme(
        brightness: p.dark ? Brightness.dark : Brightness.light,
        primary: p.primary,
        onPrimary: p.onPrimary,
        secondary: p.sage,
        onSecondary: p.onPrimary,
        error: p.red,
        onError: p.onPrimary,
        surface: p.s1,
        onSurface: p.t1,
        onSurfaceVariant: p.t2,
        surfaceContainerHighest: p.s2,
        outline: p.line2,
        outlineVariant: p.line,
        inverseSurface: p.t1,
        onInverseSurface: p.bg,
      ),
      textTheme: text,
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: p.t1, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.t1,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleSmall,
      ),
      cardTheme: CardThemeData(
        color: p.s1,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: p.dark ? BorderSide(color: p.line) : BorderSide.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.sheet,
        modalBackgroundColor: p.sheet,
        modalBarrierColor: p.scrim,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.line2,
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.s1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        barrierColor: p.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSheet),
        ),
        titleTextStyle: text.titleSmall,
        contentTextStyle: candelaType(size: 15, color: p.t2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.t1,
        contentTextStyle: candelaType(
          size: 15,
          weight: FontWeight.w500,
          color: p.bg,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.t2,
        linearTrackColor: p.line,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.s2,
          disabledForegroundColor: p.t3,
          elevation: 0,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.s2,
          disabledForegroundColor: p.t3,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.t1,
          side: BorderSide(color: p.line2),
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.t2,
          minimumSize: const Size(44, 44),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.t1 : p.switchOff,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.t1,
        unselectedLabelColor: p.t2,
        indicatorColor: p.t1,
        dividerColor: p.line,
        labelStyle: candelaType(size: 15, weight: FontWeight.w500),
        unselectedLabelStyle: candelaType(size: 15),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.t1,
        selectionColor: p.line2,
        selectionHandleColor: p.t1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.s1,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: candelaType(size: 16, color: p.t3),
        labelStyle: candelaType(size: 13, color: p.t2),
        border: box(p.line2, 1),
        enabledBorder: box(p.line2, 1),
        focusedBorder: box(p.t2, 1.5),
        errorBorder: box(p.red, 1.5),
        focusedErrorBorder: box(p.red, 1.5),
        errorStyle: candelaType(size: 13, color: p.red),
      ),
    );
  }
}

/// Secondary text and icon colour for the current theme.
Color secondaryOn(BuildContext context) => CandelaPalette.of(context).t2;
