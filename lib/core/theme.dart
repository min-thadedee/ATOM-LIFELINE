import 'package:material_ui/material_ui.dart';

// LifeLine palette: navy and slate structure, neutral surfaces and red
// reserved for emergency actions. Contrast pairs meet WCAG AA for body text.
const navy = Color(0xff0f2236);
const navyRaised = Color(0xff1b3450);
const blue = Color(0xff1d4f7c);
const danger = Color(0xffb3261e);
const amber = Color(0xff7a4a00);
const success = Color(0xff1e6b45);
const muted = Color(0xff4a5a6c);
const line = Color(0xffd3d9e0);
const canvas = Color(0xffeceff2);
const surface = Color(0xfff8f9fa);
const surfaceSunken = Color(0xfff1f3f5);
const ink = Color(0xff142233);
const cautionFill = Color(0xfffbefd5);

/// Bundled for devices without a Myanmar Unicode font.
const myanmarFont = 'NotoSansMyanmar';

const radius = 6.0;
final corner = BorderRadius.circular(radius);

ThemeData get appTheme {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: blue,
        dynamicSchemeVariant: DynamicSchemeVariant.neutral,
      ).copyWith(
        primary: blue,
        onPrimary: surface,
        secondary: navy,
        onSecondary: surface,
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLowest: surface,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: surfaceSunken,
        surfaceContainerHighest: surfaceSunken,
        outline: muted,
        outlineVariant: line,
        error: danger,
        onError: surface,
        shadow: Colors.transparent,
        surfaceTint: Colors.transparent,
      );
  final shape = RoundedRectangleBorder(borderRadius: corner);
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamilyFallback: const [myanmarFont],
  );
  return base.copyWith(
    scaffoldBackgroundColor: canvas,
    canvasColor: surface,
    dividerColor: line,
    splashFactory: NoSplash.splashFactory,
    textTheme: base.textTheme
        .apply(
          bodyColor: ink,
          displayColor: ink,
          fontFamilyFallback: const [myanmarFont],
        )
        .copyWith(
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: ink,
            fontFamilyFallback: const [myanmarFont],
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: ink,
            fontFamilyFallback: const [myanmarFont],
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: ink,
            fontFamilyFallback: const [myanmarFont],
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            height: 1.45,
            color: ink,
            fontFamilyFallback: const [myanmarFont],
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: corner,
        side: const BorderSide(color: line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: corner,
        side: const BorderSide(color: line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: surface,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        side: BorderSide(color: line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: navy,
      contentTextStyle: const TextStyle(color: surface),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: shape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: corner,
        side: const BorderSide(color: line),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(surface),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: corner,
            side: const BorderSide(color: line),
          ),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(borderRadius: corner),
      enabledBorder: OutlineInputBorder(
        borderRadius: corner,
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: corner,
        borderSide: const BorderSide(color: blue, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        elevation: 0,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        side: const BorderSide(color: line),
        foregroundColor: ink,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 44),
        shape: shape,
        foregroundColor: blue,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(elevation: 0, shape: shape),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: shape,
        side: const BorderSide(color: line),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape,
      side: const BorderSide(color: line),
      backgroundColor: surface,
      elevation: 0,
      pressElevation: 0,
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: blue),
    listTileTheme: ListTileThemeData(shape: shape),
    dividerTheme: const DividerThemeData(color: line, space: 24),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: navy, borderRadius: corner),
      textStyle: const TextStyle(color: surface),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: shape,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: blue),
  );
}
