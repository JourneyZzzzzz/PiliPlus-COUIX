import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/font_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoThemeData;
import 'package:flex_seed_scheme/flex_seed_scheme.dart' show FlexSchemeVariant;
import 'package:flutter/foundation.dart' show PlatformDispatcher;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

abstract final class ThemeUtils {
  /// Locked Bilibili Pink brand accent (light / dark legible pair).
  static const Color brandPink = Color(0xFFFB7299);
  static const Color brandPinkDark = Color(0xFFFF7AA2);

  static late ThemeData lightTheme;

  static late ThemeData darkTheme;

  static late ThemeMode themeMode;

  static ThemeData get theme {
    if (themeMode == .dark ||
        (themeMode == .system &&
            PlatformDispatcher.instance.platformBrightness == .dark)) {
      return darkTheme;
    }
    return lightTheme;
  }

  static bool get isDarkMode => theme.isDark;

  static String themeUrl(bool isDark) =>
      'native.theme=${isDark ? 2 : 1}&night=${isDark ? 1 : 0}';

  static (ThemeData, ThemeData) buildBrandThemes() {
    final lightScheme = brandPink.asColorSchemeSeed(
      FlexSchemeVariant.vivid,
      Brightness.light,
    );
    final darkScheme = brandPink.asColorSchemeSeed(
      FlexSchemeVariant.vivid,
      Brightness.dark,
    );
    return (
      lightTheme = getThemeData(colorScheme: lightScheme),
      darkTheme = getThemeData(colorScheme: darkScheme, isDark: true),
    );
  }

  static ThemeData getThemeData({
    required ColorScheme colorScheme,
    bool isDark = false,
  }) {
    final fontWeight = Pref.appFontWeight;
    final fontFamily = FontUtils.fontFamily;
    final Color accentPink = isDark ? brandPinkDark : brandPink;
    final glasmio = GlasmioColors.fromBrightness(
      isDark: isDark,
      accent: accentPink,
    );

    // Align Material surfaces with Glasmio iOS 27 neutral hierarchy and
    // strictly constrain Bilibili Pink (#FB7299) to intentional emphasis roles
    // (primary / active focus), preventing pastel-pink washes across skeletons,
    // chips, search fields, and secondary containers.
    final resolvedScheme = colorScheme.copyWith(
      primary: accentPink,
      onPrimary: Colors.white,
      primaryContainer: isDark
          ? const Color(0xFF332028)
          : const Color(0xFFFDF0F3),
      onPrimaryContainer: accentPink,
      secondary: isDark
          ? const Color(0xFFAEAEB2)
          : const Color(0xFF636366),
      onSecondary: isDark ? Colors.black : Colors.white,
      secondaryContainer: isDark
          ? const Color(0xFF262629)
          : const Color(0xFFEFEFF4),
      onSecondaryContainer: glasmio.content,
      tertiary: isDark
          ? const Color(0xFF8E8E93)
          : const Color(0xFF6E6E73),
      onTertiary: isDark ? Colors.black : Colors.white,
      tertiaryContainer: isDark
          ? const Color(0xFF222226)
          : const Color(0xFFF2F2F7),
      onTertiaryContainer: glasmio.content,
      onSurface: glasmio.content,
      onSurfaceVariant: glasmio.secondaryContent,
      onInverseSurface: isDark
          ? const Color(0xFF1F1F23)
          : const Color(0xFFF2F2F7),
      inverseSurface: isDark
          ? const Color(0xFFF2F2F7)
          : const Color(0xFF1C1C1E),
      inversePrimary: accentPink,
      outline: isDark
          ? const Color(0xFF636366)
          : const Color(0xFF8E8E93),
      surfaceTint: Colors.transparent,
      surface: glasmio.groupedBackground,
      surfaceContainerLowest: glasmio.elevatedBackground,
      surfaceContainerLow: glasmio.elevatedBackground,
      surfaceContainer: glasmio.elevatedBackground,
      surfaceContainerHigh: isDark
          ? const Color(0xFF242426)
          : const Color(0xFFF7F7FA),
      surfaceContainerHighest: isDark
          ? const Color(0xFF2C2C2E)
          : const Color(0xFFEBEBF0),
      outlineVariant: glasmio.separator,
    );

    TextTheme? textTheme;
    if (fontWeight != .normal) {
      final textStyle = TextStyle(fontWeight: fontWeight);
      textTheme = TextTheme(
        displayLarge: textStyle,
        displayMedium: textStyle,
        displaySmall: textStyle,
        headlineLarge: textStyle,
        headlineMedium: textStyle,
        headlineSmall: textStyle,
        titleLarge: textStyle,
        titleMedium: textStyle,
        titleSmall: textStyle,
        bodyLarge: textStyle,
        bodyMedium: textStyle,
        bodySmall: textStyle,
        labelLarge: textStyle,
        labelMedium: textStyle,
        labelSmall: textStyle,
      );
    }

    final Color pressOverlay = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: resolvedScheme,
      scaffoldBackgroundColor: glasmio.groupedBackground,
      canvasColor: glasmio.groupedBackground,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: pressOverlay,
      hoverColor: isDark
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.black.withValues(alpha: 0.035),
      focusColor: pressOverlay,
      fontFamily: fontFamily,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[glasmio],
      dividerTheme: DividerThemeData(
        color: glasmio.separator,
        thickness: 0.5,
        space: 0.5,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        titleSpacing: 6,
        centerTitle: false,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: glasmio.content),
        actionsIconTheme: IconThemeData(color: glasmio.content),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          systemStatusBarContrastEnforced: false,
        ),
        titleTextStyle: TextStyle(
          fontSize: 17.5,
          fontWeight: fontWeight == FontWeight.normal
              ? FontWeight.w600
              : fontWeight,
          fontFamily: fontFamily,
          color: glasmio.content,
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const GlasmioNavOrbIcon(
          icon: Icons.arrow_back_ios_new_rounded,
          size: 17.0,
        ),
        closeButtonIconBuilder: (_) => const GlasmioNavOrbIcon(
          icon: Icons.close_rounded,
          size: 19.0,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        dividerHeight: 0,
        labelColor: glasmio.content,
        unselectedLabelColor: glasmio.secondaryContent,
        labelStyle: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          fontFamily: fontFamily,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
          fontFamily: fontFamily,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelPadding: const EdgeInsets.symmetric(horizontal: 14),
        indicator: GlasmioTabPillIndicator(
          color: glasmio.segmentedBackground,
        ),
        splashBorderRadius: const BorderRadius.all(Radius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        surfaceTintColor: Colors.transparent,
        backgroundColor: glasmio.elevatedBackground,
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: GlasmioShapes.medium,
        actionTextColor: resolvedScheme.primary,
        closeIconColor: resolvedScheme.secondary,
        backgroundColor: isDark
            ? const Color(0xE6222226)
            : const Color(0xECFFFFFF),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: fontWeight,
          color: glasmio.content,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.10),
        color: isDark ? const Color(0xC61A1A20) : const Color(0xDCFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(GlasmioShapes.mediumRadius),
          ),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.86),
            width: 0.8,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: glasmio.elevatedBackground,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(GlasmioShapes.smallRadius),
          ),
          side: BorderSide(
            color: glasmio.separator.withValues(alpha: isDark ? 0.45 : 0.28),
            width: 0.5,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        highlightElevation: 3,
        hoverElevation: 2,
        focusElevation: 2,
        backgroundColor: isDark
            ? const Color(0xDC222228)
            : const Color(0xECFFFFFF),
        foregroundColor: glasmio.content,
        splashColor: Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.black.withValues(alpha: 0.08),
            width: 0.7,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: glasmio.segmentedBackground,
        selectedColor: glasmio.accent.withValues(alpha: isDark ? 0.24 : 0.14),
        side: BorderSide(
          color: glasmio.separator.withValues(alpha: 0.40),
          width: 0.5,
        ),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontSize: 13.5,
          color: glasmio.content,
          fontFamily: fontFamily,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: const CircleBorder(),
        side: BorderSide(color: glasmio.tertiaryContent, width: 1.5),
      ),
      progressIndicatorTheme: isDark
          ? ProgressIndicatorThemeData(
              // ignore: deprecated_member_use
              year2023: false,
              refreshBackgroundColor: glasmio.elevatedBackground,
            )
          // ignore: deprecated_member_use
          : const ProgressIndicatorThemeData(year2023: false),
      dialogTheme: DialogThemeData(
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(GlasmioShapes.alertRadius),
          ),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.82),
            width: 0.9,
          ),
        ),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: fontWeight == FontWeight.normal
              ? FontWeight.w600
              : fontWeight,
          fontFamily: fontFamily,
          color: glasmio.content,
        ),
        backgroundColor: isDark
            ? const Color(0xCC1A1A20)
            : const Color(0xE4FFFFFF),
        constraints: const BoxConstraints(minWidth: 270, maxWidth: 340),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark
            ? const Color(0xCE18181E)
            : const Color(0xE4FFFFFF),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        dragHandleColor: glasmio.tertiaryContent,
        dragHandleSize: const Size(36, 5),
        shape: GlasmioShapes.sheetTop,
      ),
      // ignore: deprecated_member_use
      sliderTheme: SliderThemeData(
        year2023: false,
        trackHeight: 4.0,
        activeTrackColor: glasmio.accent,
        inactiveTrackColor: glasmio.segmentedBackground,
        thumbColor: Colors.white,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 9.5,
          elevation: 2.0,
          pressedElevation: 3.0,
        ),
        overlayShape: SliderComponentShape.noOverlay,
        overlayColor: Colors.transparent,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: TextStyle(
          fontSize: 13,
          color: glasmio.content,
          fontFamily: fontFamily,
          fontWeight: fontWeight,
        ),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xE628282C) : const Color(0xEEFFFFFF),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.black.withValues(alpha: 0.08),
            width: 0.7,
          ),
        ),
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        primaryColor: resolvedScheme.primary,
        selectionHandleColor: resolvedScheme.primary,
      ),
      switchTheme: SwitchThemeData(
        padding: .zero,
        materialTapTargetSize: .shrinkWrap,
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return glasmio.systemGreen;
          }
          return isDark ? const Color(0x52787880) : const Color(0x29787880);
        }),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
      ),
      listTileTheme: ListTileThemeData(
        controlAffinity: .leading,
        selectedColor: glasmio.accent,
        selectedTileColor: glasmio.segmentedBackground,
        iconColor: glasmio.secondaryContent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          backgroundColor: WidgetStatePropertyAll(glasmio.segmentedBackground),
          foregroundColor: WidgetStatePropertyAll(glasmio.content),
          overlayColor: WidgetStatePropertyAll(pressOverlay),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStatePropertyAll(pressOverlay),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStatePropertyAll(pressOverlay),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStatePropertyAll(
            BorderSide(color: glasmio.separator, width: 1.0),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStatePropertyAll(pressOverlay),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: GlasmioParallaxPageTransitionsBuilder(),
        },
      ),
    );
    if (isDark && Pref.isPureBlackTheme) {
      return darkenTheme(theme);
    }
    return theme;
  }

  static ThemeData darkenTheme(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final color = colorScheme.surfaceContainerHighest.darken(0.7);
    return theme.copyWith(
      canvasColor: Colors.black,
      scaffoldBackgroundColor: Colors.black,
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: Colors.black,
      ),
      cardTheme: theme.cardTheme.copyWith(
        color: const Color(0xFF141416),
      ),
      dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: const Color(0xBF141418),
      ),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: const Color(0xCC121216),
      ),
      bottomNavigationBarTheme: theme.bottomNavigationBarTheme.copyWith(
        backgroundColor: color,
      ),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        backgroundColor: color,
      ),
      navigationRailTheme: theme.navigationRailTheme.copyWith(
        backgroundColor: Colors.black,
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(
        color: const Color(0xBF16161A),
      ),
      colorScheme: colorScheme.copyWith(
        primary: colorScheme.primary.darken(0.1),
        onPrimary: colorScheme.onPrimary.darken(0.1),
        primaryContainer: colorScheme.primaryContainer.darken(0.1),
        onPrimaryContainer: colorScheme.onPrimaryContainer.darken(0.1),
        inversePrimary: colorScheme.inversePrimary.darken(0.1),
        secondary: colorScheme.secondary.darken(0.05),
        onSecondary: colorScheme.onSecondary.darken(0.05),
        secondaryContainer: colorScheme.secondaryContainer.darken(0.05),
        onSecondaryContainer: colorScheme.onSecondaryContainer.darken(0.05),
        error: colorScheme.error.darken(0.05),
        surface: Colors.black,
        onSurface: colorScheme.onSurface.darken(0.15),
        surfaceTint: colorScheme.surfaceTint.darken(),
        inverseSurface: colorScheme.inverseSurface.darken(),
        onInverseSurface: colorScheme.onInverseSurface.darken(),
        surfaceContainer: const Color(0xFF141416),
        surfaceContainerHigh: const Color(0xFF1C1C1E),
        surfaceContainerHighest: colorScheme.surfaceContainerHighest.darken(
          0.4,
        ),
      ),
    );
  }
}
