import 'package:flutter/material.dart';

import 'palette.dart';

/// Tema aplikasi. Tenang di antarmuka (krem, garis tipis, sudut membulat),
/// ramai di ilustrasi pixel art.
ThemeData buildTheme(Brightness brightness) {
  final h = brightness == Brightness.dark ? Hue.night : Hue.day;
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: h.forest,
    onPrimary: h.onForest,
    primaryContainer: h.forestSoft,
    onPrimaryContainer: h.forest,
    secondary: h.berry,
    onSecondary: const Color(0xFF1C211D),
    tertiary: h.sky,
    onTertiary: const Color(0xFF1C211D),
    error: h.coral,
    onError: const Color(0xFF1C211D),
    surface: h.card,
    onSurface: h.ink,
    onSurfaceVariant: h.muted,
    surfaceContainerHighest: h.sunken,
    surfaceContainerHigh: h.sunken,
    surfaceContainer: h.sunken,
    outline: h.line,
    outlineVariant: h.line,
    shadow: Colors.black,
  );

  TextStyle body(
    double size, {
    int weight = 400,
    double? height,
    double? spacing,
    Color? color,
  }) => TextStyle(
    fontFamily: Type.body,
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    color: color ?? h.ink,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation.weight(weight.toDouble())],
  );

  final text = TextTheme(
    displaySmall: Type.pixelTitle(h.ink, size: 34),
    headlineMedium: Type.pixelTitle(h.ink, size: 30),
    headlineSmall: Type.pixelTitle(h.ink, size: 26),
    titleLarge: Type.pixelTitle(h.ink, size: 22),
    titleMedium: body(17, weight: 600, height: 1.25),
    titleSmall: body(15, weight: 600, height: 1.25),
    bodyLarge: body(16, height: 1.45),
    bodyMedium: body(14.5, height: 1.45),
    bodySmall: body(12.5, height: 1.4, color: h.muted),
    labelLarge: body(14, weight: 600),
    labelMedium: Type.eyebrow(h.muted),
    labelSmall: Type.eyebrow(h.muted),
  );

  RoundedRectangleBorder round(double r, {Color? line, double width = 1.5}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r),
        side: BorderSide(color: line ?? h.line, width: width),
      );

  final buttonText = body(15, weight: 600);
  const minSize = Size(64, 48);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: Type.body,
    textTheme: text,
    scaffoldBackgroundColor: dark ? Colors.transparent : h.paper,
    canvasColor: h.paper,
    extensions: [h],
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: h.paper,
      foregroundColor: h.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: Type.pixelTitle(h.ink, size: 24),
    ),
    cardTheme: CardThemeData(
      color: h.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: round(16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: h.forest,
        foregroundColor: h.onForest,
        disabledBackgroundColor: h.sunken,
        disabledForegroundColor: h.muted.withValues(alpha: 0.6),
        minimumSize: minSize,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: buttonText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: h.card,
        foregroundColor: h.ink,
        elevation: 0,
        minimumSize: minSize,
        textStyle: buttonText,
        shape: round(12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: h.ink,
        minimumSize: minSize,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: buttonText,
        side: BorderSide(color: h.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: h.forest,
        minimumSize: const Size(48, 44),
        textStyle: buttonText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: h.ink,
        minimumSize: const Size(48, 48),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: h.card,
      selectedColor: h.forestSoft,
      disabledColor: h.sunken,
      side: BorderSide(color: h.line, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: body(13.5, weight: 500),
      secondaryLabelStyle: body(13.5, weight: 600, color: h.forest),
      checkmarkColor: h.forest,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      showCheckmark: true,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: h.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: body(15, color: h.muted),
      hintStyle: body(15, color: h.muted.withValues(alpha: 0.8)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: h.line, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: h.line, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: h.forest, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: h.coral, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: h.card,
      surfaceTintColor: Colors.transparent,
      shape: round(20, line: h.line),
      titleTextStyle: Type.pixelTitle(h.ink, size: 22),
      contentTextStyle: body(15, height: 1.45),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: h.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: h.line,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: h.line, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? h.sunken : h.ink,
      contentTextStyle: body(14.5, color: dark ? h.ink : h.paper),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: h.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: h.forestSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => body(
          11.5,
          weight: s.contains(WidgetState.selected) ? 700 : 500,
          color: s.contains(WidgetState.selected) ? h.forest : h.muted,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: h.forest,
      unselectedLabelColor: h.muted,
      indicatorColor: h.forest,
      dividerColor: h.line,
      labelStyle: body(14.5, weight: 700),
      unselectedLabelStyle: body(14.5, weight: 500),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: h.forest,
      linearTrackColor: h.sunken,
      circularTrackColor: h.sunken,
    ),
    dividerTheme: DividerThemeData(color: h.line, thickness: 1, space: 24),
    listTileTheme: ListTileThemeData(
      iconColor: h.ink,
      textColor: h.ink,
      titleTextStyle: body(16, weight: 600, height: 1.3),
      subtitleTextStyle: body(13.5, height: 1.4, color: h.muted),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: h.coral,
      textColor: const Color(0xFF1C211D),
      textStyle: body(11, weight: 700),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: h.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: body(12.5, color: h.paper),
    ),
  );
}
