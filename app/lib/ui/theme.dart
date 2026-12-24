import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;

/// The only file allowed to name a colour. Five of them, used everywhere.
abstract final class C {
  static const white = Color(0xFFFFFFFF);
  static const blush = Color(0xFFFFF1EC); // quiet panels
  static const coral = Color(0xFFFF6F4E); // beaten, chosen, main muscle, main button
  static const wine = Color(0xFF2A0712); // words and lines
  static const sky = Color(0xFFBFE4F3); // second muscle, second data, info
  static const none = Color(0x00000000);
  static Color ink(double o) => wine.withValues(alpha: o);
}

/// Archivo, one variable file. Wide and heavy for numbers and titles, normal for reading.
TextStyle type(double size, {double weight = 420, double width = 100, double line = 1.4, Color color = C.wine, double track = 0}) => TextStyle(
    fontFamily: 'Archivo', fontSize: size, height: line, color: color, letterSpacing: track, fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)], fontFeatures: const [FontFeature.tabularFigures()]);

abstract final class T {
  static final hero = type(46, weight: 800, width: 118, line: 1.0, track: -1.2);
  static final h1 = type(31, weight: 780, width: 114, line: 1.08, track: -.6);
  static final h2 = type(20.5, weight: 720, width: 108, line: 1.2, track: -.2);
  static final h3 = type(16.5, weight: 640, line: 1.3);
  static final body = type(15.5);
  static final bold = type(15.5, weight: 640);
  static final small = type(13.5, weight: 440, color: C.ink(.72));
  static TextStyle num(double size) => type(size, weight: 800, width: 118, line: 1, track: -size * .02);
}

/// Flat start, round end. The D from the logo, used for buttons, bars and panels.
BorderRadius dee(double r, [double start = 5]) => BorderRadius.horizontal(left: Radius.circular(start), right: Radius.circular(r));

ThemeData buildTheme() {
  const scheme = ColorScheme(brightness: Brightness.light, primary: C.coral, onPrimary: C.wine, secondary: C.sky, onSecondary: C.wine, error: C.wine, onError: C.white, surface: C.white, onSurface: C.wine, outline: C.wine, surfaceTint: C.none);
  final field = OutlineInputBorder(borderRadius: dee(24), borderSide: BorderSide(color: C.ink(.42)));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.white,
    fontFamily: 'Archivo',
    splashFactory: InkSparkle.splashFactory,
    focusColor: C.sky.withValues(alpha: .7),
    hoverColor: C.ink(.04),
    highlightColor: C.ink(.04),
    dividerColor: C.ink(.1),
    textTheme: TextTheme(bodyMedium: T.body, bodyLarge: T.body, titleMedium: T.h3),
    textSelectionTheme: TextSelectionThemeData(cursorColor: C.coral, selectionColor: C.sky, selectionHandleColor: C.coral),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: C.white, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15), hintStyle: T.body.copyWith(color: C.ink(.6)), labelStyle: T.body.copyWith(color: C.ink(.72)), floatingLabelStyle: T.small,
      border: field, enabledBorder: field, focusedBorder: field.copyWith(borderSide: const BorderSide(color: C.wine, width: 2)), errorStyle: T.small.copyWith(color: C.wine),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: C.coral, inactiveTrackColor: C.ink(.1), thumbColor: C.wine, overlayColor: C.ink(.08), trackHeight: 10, valueIndicatorColor: C.wine, valueIndicatorTextStyle: T.bold.copyWith(color: C.white)),
    switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.wine : C.ink(.6)), trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.coral : C.blush), trackOutlineColor: WidgetStatePropertyAll(C.ink(.3))),
    checkboxTheme: CheckboxThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.coral : C.white), checkColor: const WidgetStatePropertyAll(C.wine), side: BorderSide(color: C.ink(.6), width: 1.5)),
    snackBarTheme: SnackBarThemeData(backgroundColor: C.wine, contentTextStyle: T.body.copyWith(color: C.white), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: dee(28)), actionTextColor: C.coral),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.white, surfaceTintColor: C.none, modalBarrierColor: Color(0x662A0712), shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
    dialogTheme: DialogThemeData(backgroundColor: C.white, surfaceTintColor: C.none, titleTextStyle: T.h2, contentTextStyle: T.body, shape: RoundedRectangleBorder(borderRadius: dee(36, 8))),
    timePickerTheme: TimePickerThemeData(backgroundColor: C.white, hourMinuteColor: C.blush, hourMinuteTextColor: C.wine, dialBackgroundColor: C.blush, dialHandColor: C.coral, dialTextColor: C.wine, dayPeriodColor: C.sky, dayPeriodTextColor: C.wine, entryModeIconColor: C.wine),
    datePickerTheme: DatePickerThemeData(backgroundColor: C.white, surfaceTintColor: C.none, headerForegroundColor: C.wine, todayForegroundColor: const WidgetStatePropertyAll(C.wine), dayForegroundColor: const WidgetStatePropertyAll(C.wine),
        dayBackgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.coral : null)),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.wine, textStyle: T.bold, shape: RoundedRectangleBorder(borderRadius: dee(24)))),
    tooltipTheme: TooltipThemeData(decoration: BoxDecoration(color: C.wine, borderRadius: dee(16)), textStyle: T.small.copyWith(color: C.white)),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder(), TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder()}),
  );
}
