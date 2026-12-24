import 'package:flutter/material.dart';

import 'palette.dart';

/// Shorthand for the theme, so call sites name a role instead of a colour.
extension ThemeRoles on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
}

/// Builds the app's look around [palette].
///
/// Everything visual that is not specific to one widget belongs here. Widgets
/// refer to colours and text styles by role and never spell them out.
ThemeData buildTheme(Palette palette) {
  final colors = ColorScheme.fromSeed(
    seedColor: palette.primary,
    primary: palette.primary,
    onPrimary: Colors.white,
    secondary: palette.accent,
    secondaryContainer: palette.tint,
    onSecondaryContainer: palette.primary,
    surface: Colors.white,
  );
  const background = Color(0xFFF8F9FA);
  final base = ThemeData(
    colorScheme: colors,
    fontFamily: 'Source Han Serif CN',
    scaffoldBackgroundColor: background,
  );
  // Sizes are normally filled in when a widget looks the theme up. The styles
  // handed to component themes below never go through that, so do it here.
  final sized = Typography.material2021().englishLike.merge(base.textTheme);
  final texts = sized.copyWith(
    displayLarge: sized.displayLarge?.copyWith(
      fontSize: 64,
      height: 1,
      fontWeight: .w700,
      color: colors.primary,
    ),
    headlineMedium: sized.headlineMedium?.copyWith(
      fontSize: 30,
      height: 1.35,
      fontWeight: .w900,
    ),
    titleLarge: sized.titleLarge?.copyWith(fontWeight: .w700),
    titleMedium: sized.titleMedium?.copyWith(fontWeight: .w600),
    bodyLarge: sized.bodyLarge?.copyWith(height: 1.7),
    bodySmall: sized.bodySmall?.copyWith(color: colors.onSurfaceVariant),
    labelSmall: sized.labelSmall?.copyWith(
      fontWeight: .w700,
      letterSpacing: 1.2,
      color: colors.primary,
    ),
  );

  RoundedRectangleBorder rounded(double radius) =>
      RoundedRectangleBorder(borderRadius: .circular(radius));
  Color? whenSelected(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) ? colors.primary : null;

  return base.copyWith(
    textTheme: texts,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: colors.primary,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: texts.titleLarge?.copyWith(color: colors.primary),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      margin: .zero,
      elevation: 5,
      shadowColor: colors.primary.withValues(alpha: 0.18),
      clipBehavior: Clip.antiAlias,
      shape: rounded(20),
    ),
    chipTheme: ChipThemeData(
      shape: rounded(10),
      side: BorderSide(color: colors.outlineVariant),
      backgroundColor: colors.surface,
      selectedColor: colors.secondaryContainer,
      labelStyle: texts.bodyMedium,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      shape: rounded(24),
      titleTextStyle: texts.titleLarge,
      contentTextStyle: texts.bodyMedium,
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: 0.5),
      space: 1,
      thickness: 1,
    ),
    drawerTheme: DrawerThemeData(backgroundColor: colors.surface, width: 340),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: rounded(12)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      elevation: 2,
      shape: rounded(16),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      // One border that adapts, rather than one per state: a field that wants
      // none can then simply say so.
      border: WidgetStateInputBorder.resolveWith(
        (states) => OutlineInputBorder(
          borderRadius: .circular(12),
          borderSide: states.contains(WidgetState.focused)
              ? BorderSide(color: colors.primary, width: 2)
              : BorderSide(color: colors.outlineVariant),
        ),
      ),
      contentPadding: const .symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: colors.outline),
    ),
    listTileTheme: ListTileThemeData(iconColor: colors.primary),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: background,
      indicatorColor: colors.secondaryContainer,
      elevation: 0,
      iconTheme: .resolveWith(
        (states) => IconThemeData(color: whenSelected(states)),
      ),
      labelTextStyle: .resolveWith(
        (states) => texts.labelMedium?.copyWith(color: whenSelected(states)),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: colors.secondaryContainer,
      labelType: .all,
      selectedIconTheme: IconThemeData(color: colors.primary),
      selectedLabelTextStyle: texts.labelMedium?.copyWith(
        color: colors.primary,
      ),
      unselectedLabelTextStyle: texts.labelMedium,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      shape: rounded(14),
    ),
    snackBarTheme: SnackBarThemeData(behavior: .floating, shape: rounded(12)),
  );
}
