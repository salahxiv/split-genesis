import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Colours taken from what lies on the table when people settle up: paper,
/// ballpoint pen, highlighter. Every meaning also has a word, a side or a sign,
/// never colour alone.
@immutable
class SgColors extends ThemeExtension<SgColors> {
  const SgColors({
    required this.paper,
    required this.sheet,
    required this.ink,
    required this.soft,
    required this.line,
    required this.pen,
    required this.penSoft,
    required this.gets,
    required this.owes,
  });

  /// Background and the sheets on top of it.
  final Color paper;
  final Color sheet;

  /// Text, and less important text.
  final Color ink;
  final Color soft;
  final Color line;

  /// Everything that can be tapped.
  final Color pen;
  final Color penSoft;

  /// Money that comes back, money still to pay.
  final Color gets;
  final Color owes;

  /// Highlighter: somebody has to decide something. The same in both themes.
  Color get mark => const Color(0xFFFFE45C);
  Color get onMark => const Color(0xFF3A3000);

  Color of(int balance) =>
      balance > 0
          ? gets
          : balance < 0
          ? owes
          : ink;

  static const light = SgColors(
    paper: Color(0xFFF4F6FA),
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF14203A),
    soft: Color(0xFF586580),
    line: Color(0xFFDBE1EC),
    pen: Color(0xFF2142C7),
    penSoft: Color(0xFFE4E9FB),
    gets: Color(0xFF00766A),
    owes: Color(0xFFB5174F),
  );

  static const dark = SgColors(
    paper: Color(0xFF000000),
    sheet: Color(0xFF15181F),
    ink: Color(0xFFF1F4FB),
    soft: Color(0xFFA0ABC2),
    line: Color(0xFF2B3140),
    pen: Color(0xFF93A8FF),
    penSoft: Color(0xFF1E2646),
    gets: Color(0xFF4FD1BF),
    owes: Color(0xFFFF86AC),
  );

  @override
  SgColors copyWith() => this;

  @override
  SgColors lerp(SgColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? SgColors.light : SgColors.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.pen,
    onPrimary: c.sheet,
    primaryContainer: c.penSoft,
    onPrimaryContainer: c.pen,
    secondary: c.pen,
    onSecondary: c.sheet,
    secondaryContainer: c.penSoft,
    onSecondaryContainer: c.pen,
    error: c.owes,
    onError: c.sheet,
    surface: c.paper,
    onSurface: c.ink,
    onSurfaceVariant: c.soft,
    surfaceContainerLowest: c.sheet,
    surfaceContainerLow: c.sheet,
    surfaceContainer: c.sheet,
    surfaceContainerHigh: c.sheet,
    surfaceContainerHighest: c.penSoft,
    outline: c.line,
    outlineVariant: c.line,
    inverseSurface: c.ink,
    onInverseSurface: c.paper,
    inversePrimary: c.penSoft,
  );

  // Digits of equal width, so that columns of amounts line up.
  TextStyle style(double size, FontWeight weight, [Color? color]) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color ?? c.ink,
    height: 1.3,
    letterSpacing: 0,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  final platform = Typography.material2021(platform: defaultTargetPlatform);
  final text = platform.black.merge(
    TextTheme(
      displayMedium: style(
        52,
        FontWeight.w700,
      ).copyWith(letterSpacing: -1, height: 1.1),
      headlineMedium: style(
        28,
        FontWeight.w700,
      ).copyWith(letterSpacing: -0.3, height: 1.2),
      titleLarge: style(19, FontWeight.w600),
      titleMedium: style(16, FontWeight.w600),
      titleSmall: style(15, FontWeight.w600, c.soft),
      bodyLarge: style(16, FontWeight.w400),
      bodyMedium: style(15, FontWeight.w400),
      bodySmall: style(14, FontWeight.w400, c.soft),
      labelLarge: style(16, FontWeight.w600),
      labelMedium: style(14, FontWeight.w600),
      labelSmall: style(13, FontWeight.w500, c.soft),
    ),
  );
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c.line),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [c],
    textTheme: text,
    scaffoldBackgroundColor: c.paper,
    splashFactory: NoSplash.splashFactory,
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.paper,
      foregroundColor: c.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      iconTheme: IconThemeData(color: c.pen),
      actionsIconTheme: IconThemeData(color: c.pen),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.titleMedium?.copyWith(fontSize: 17),
        disabledBackgroundColor: c.line,
        disabledForegroundColor: c.soft,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(color: c.line),
        backgroundColor: c.sheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: c.sheet,
        foregroundColor: c.ink,
        selectedBackgroundColor: c.pen,
        selectedForegroundColor: c.sheet,
        side: BorderSide(color: c.line),
        textStyle: text.labelMedium,
        minimumSize: const Size(44, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.sheet,
      hintStyle: text.bodyLarge?.copyWith(color: c.soft),
      labelStyle: text.bodyLarge?.copyWith(color: c.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: BorderSide(color: c.pen, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.sheet,
      selectedColor: c.penSoft,
      side: BorderSide(color: c.line),
      labelStyle: text.labelMedium,
      checkmarkColor: c.pen,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      minVerticalPadding: 12,
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodySmall,
      iconColor: c.pen,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.sheet,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      actionOverflowThreshold: 0.5,
      backgroundColor: c.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.paper),
      actionTextColor:
          brightness == Brightness.light
              ? SgColors.dark.pen
              : SgColors.light.pen,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
