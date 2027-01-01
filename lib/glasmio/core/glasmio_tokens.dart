import 'package:flutter/foundation.dart' show immutable;
import 'package:material_ui/material_ui.dart';

/// Glasmio scene material presets calibrated from docs/native-materials.md
/// and NavigationMaterialRenderer.kt.
enum GlasmioMaterialPreset {
  /// Navigation bars, floating search pills, 44x44 header buttons, toasts.
  regularSmall,

  /// Menus, alerts, compact overlays.
  regularMedium,

  /// Bottom sheets and large floating panels (dark maxLuma = 0.35).
  regularLarge,

  /// High-clarity glass retaining background detail.
  clear,
}

/// GPU uniform parameters resolved from [GlasmioMaterialPreset] and brightness.
///
/// Calibrated directly from NEORUAA/Glasmio recovered iOS 27 QuartzCore AIR:
/// - `docs/native-materials.md` (Regular light/dark/clear table + blur-fill)
/// - `NavigationMaterialRenderer.kt` (`maxLuma`, `faceMatrix`, `faceFill`)
/// - `NavigationGlassFilter.kt` (`D*min(C,F) + L*max(C,F)` + outer-ray gate)
@immutable
class GlasmioMaterialRecipe {
  const GlasmioMaterialRecipe({
    required this.mainBlurSigma,
    required this.fillBlurSigma,
    required this.saturation,
    required this.blackPoint,
    required this.whitePoint,
    required this.faceFillAlpha,
    required this.luminanceRollOff,
    required this.fillDarken,
    required this.fillLighten,
    required this.fillNormal,
    required this.outerOpacity,
    required this.clearFraction,
    required this.refractionScale,
    required this.fallbackSurfaceAlpha,
  });

  final double mainBlurSigma;
  final double fillBlurSigma;
  final double saturation;
  final double blackPoint;
  final double whitePoint;
  final double faceFillAlpha;
  final double luminanceRollOff;
  final double fillDarken;
  final double fillLighten;
  final double fillNormal;
  final double outerOpacity;
  final double clearFraction;
  final double refractionScale;
  final double fallbackSurfaceAlpha;

  static GlasmioMaterialRecipe resolve(
    GlasmioMaterialPreset preset, {
    required bool dark,
  }) {
    // Exact NEORUAA/Glasmio recovered iOS 27 QuartzCore AIR material table
    // (docs/native-materials.md, NavigationMaterialRenderer.kt, GlassDiffusion.kt):
    //   Regular light:        blur=5, sat=1.2,  black/white=0.4/1.03,   fill=0.2, maxLuma=1.0  (rollOff=0.0)
    //   Regular dark, small:  blur=5, sat=1.3,  black/white=0.125/1.125,fill=0.0, maxLuma=0.6  (rollOff=0.40)
    //   Regular dark, large:  blur=5, sat=1.3,  black/white=0.125/1.125,fill=0.0, maxLuma=0.35 (rollOff=0.65)
    //   Clear:                blur=0.75,sat=1.06,black/white=0.125/1.08,fill=0.0, maxLuma=1.0, outerOpacity=0.0
    // Default diffusion = 0.5 -> blur-fill weights: D=0.9 (dark) / L=0.9 (light), N=0.5.
    return switch (preset) {
      GlasmioMaterialPreset.regularSmall => dark
          ? const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.30,
              blackPoint: 0.125,
              whitePoint: 1.125,
              faceFillAlpha: 0.0,
              luminanceRollOff: 0.40,
              fillDarken: 0.90,
              fillLighten: 0.0,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.76,
            )
          : const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.20,
              blackPoint: 0.40,
              whitePoint: 1.03,
              faceFillAlpha: 0.20,
              luminanceRollOff: 0.0,
              fillDarken: 0.0,
              fillLighten: 0.90,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.82,
            ),
      GlasmioMaterialPreset.regularMedium => dark
          ? const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.30,
              blackPoint: 0.125,
              whitePoint: 1.125,
              faceFillAlpha: 0.0,
              luminanceRollOff: 0.65,
              fillDarken: 0.90,
              fillLighten: 0.0,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.82,
            )
          : const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.20,
              blackPoint: 0.40,
              whitePoint: 1.03,
              faceFillAlpha: 0.20,
              luminanceRollOff: 0.0,
              fillDarken: 0.0,
              fillLighten: 0.90,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.86,
            ),
      GlasmioMaterialPreset.regularLarge => dark
          ? const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.30,
              blackPoint: 0.125,
              whitePoint: 1.125,
              faceFillAlpha: 0.0,
              luminanceRollOff: 0.65,
              fillDarken: 0.90,
              fillLighten: 0.0,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.86,
            )
          : const GlasmioMaterialRecipe(
              mainBlurSigma: 5.0,
              fillBlurSigma: 8.0,
              saturation: 1.20,
              blackPoint: 0.40,
              whitePoint: 1.03,
              faceFillAlpha: 0.20,
              luminanceRollOff: 0.0,
              fillDarken: 0.0,
              fillLighten: 0.90,
              fillNormal: 0.50,
              outerOpacity: 0.60,
              clearFraction: 0.0,
              refractionScale: 1.0,
              fallbackSurfaceAlpha: 0.90,
            ),
      GlasmioMaterialPreset.clear => const GlasmioMaterialRecipe(
          mainBlurSigma: 0.75,
          fillBlurSigma: 0.0,
          saturation: 1.06,
          blackPoint: 0.125,
          whitePoint: 1.08,
          faceFillAlpha: 0.0,
          luminanceRollOff: 0.0,
          fillDarken: 0.0,
          fillLighten: 0.0,
          fillNormal: 0.0,
          outerOpacity: 0.0,
          clearFraction: 1.0,
          refractionScale: 1.0,
          fallbackSurfaceAlpha: 0.44,
        ),
    };
  }
}

/// Glasmio continuous-curvature shape scale from GlasmioTheme.kt &
/// docs/design-reference.md.
abstract final class GlasmioShapes {
  static const double extraSmallRadius = 8.0;
  static const double smallRadius = 16.0;
  static const double mediumRadius = 26.0;
  static const double alertRadius = 34.0;
  static const double menuRadius = 34.0;
  static const double largeRadius = 38.0;
  static const double extraLargeRadius = 44.0;

  static RoundedSuperellipseBorder continuous(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(radius)),
    side: side,
  );

  static const RoundedSuperellipseBorder extraSmall = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(extraSmallRadius)),
  );
  static const RoundedSuperellipseBorder small = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(smallRadius)),
  );
  static const RoundedSuperellipseBorder medium = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(mediumRadius)),
  );
  static const RoundedSuperellipseBorder alert = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(alertRadius)),
  );
  static const RoundedSuperellipseBorder sheetTop = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(largeRadius)),
  );
}

/// Glasmio spacing & geometry tokens from GlasmioTheme.kt & docs/design-reference.md.
abstract final class GlasmioSpacing {
  static const double compact = 8.0;
  static const double regular = 16.0;
  static const double section = 32.0;

  static const double headerButtonSize = 44.0;
  static const double bottomBarHeight = 62.0;
  static const double listRowMinHeight = 52.0;
  static const double sectionTitleMinHeight = 39.0;
  static const double switchTrackWidth = 63.0;
  static const double switchTrackHeight = 28.0;
  static const double switchKnobWidth = 37.0;
  static const double switchKnobHeight = 24.0;
  static const double alertWidth = 300.0;
  static const double menuWidth = 238.0;
}

/// Glasmio semantic color tokens (GlassTokens.kt) exposed via Flutter [ThemeExtension].
@immutable
class GlasmioColors extends ThemeExtension<GlasmioColors> {
  const GlasmioColors({
    required this.isDark,
    required this.accent,
    required this.content,
    required this.secondaryContent,
    required this.tertiaryContent,
    required this.groupedBackground,
    required this.elevatedBackground,
    required this.separator,
    required this.subtleStroke,
    required this.systemGreen,
    required this.destructive,
    required this.systemGray4,
    required this.systemGray5,
    required this.segmentedBackground,
  });

  factory GlasmioColors.fromBrightness({
    required bool isDark,
    required Color accent,
  }) {
    return GlasmioColors(
      isDark: isDark,
      accent: accent,
      // Softened iOS ink: avoids harsh #000000 heaviness on Android CJK fonts.
      content: isDark ? const Color(0xF2FFFFFF) : const Color(0xFF1C1C1E),
      secondaryContent: isDark
          ? const Color(0x9EEBEBF5)
          : const Color(0x8A1C1C1E),
      tertiaryContent: isDark
          ? const Color(0x52EBEBF5)
          : const Color(0x5C3C3C43),
      groupedBackground: isDark ? Colors.black : const Color(0xFFF2F2F6),
      elevatedBackground: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      separator: isDark ? const Color(0x2BFFFFFF) : const Color(0xFFE6E6E6),
      subtleStroke: isDark ? const Color(0x2BFFFFFF) : const Color(0xA3FFFFFF),
      // docs/design-reference.md: iOS system green independent of host accent.
      systemGreen: isDark ? const Color(0xFF30D158) : const Color(0xFF34C759),
      destructive: isDark ? const Color(0xFFFF4245) : const Color(0xFFFF383C),
      systemGray4: isDark ? const Color(0xFF3A3A3C) : const Color(0xFFD1D1D6),
      systemGray5: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA),
      segmentedBackground: isDark
          ? const Color(0x1FFFFFFF)
          : const Color(0x1F767680),
    );
  }

  final bool isDark;
  final Color accent;
  final Color content;
  final Color secondaryContent;
  final Color tertiaryContent;
  final Color groupedBackground;
  final Color elevatedBackground;
  final Color separator;
  final Color subtleStroke;
  final Color systemGreen;
  final Color destructive;
  final Color systemGray4;
  final Color systemGray5;
  final Color segmentedBackground;

  /// Pure iOS `systemBackground` for frameless feeds (Home, Dynamics, Detail),
  /// distinct from [groupedBackground] (`#F2F2F6`) used by inset grouped tables.
  Color get systemBackground => isDark ? Colors.black : Colors.white;

  static GlasmioColors of(BuildContext context) {
    final ext = Theme.of(context).extension<GlasmioColors>();
    if (ext != null) return ext;
    final scheme = ColorScheme.of(context);
    return GlasmioColors.fromBrightness(
      isDark: scheme.brightness == Brightness.dark,
      accent: scheme.primary,
    );
  }

  @override
  GlasmioColors copyWith({
    bool? isDark,
    Color? accent,
    Color? content,
    Color? secondaryContent,
    Color? tertiaryContent,
    Color? groupedBackground,
    Color? elevatedBackground,
    Color? separator,
    Color? subtleStroke,
    Color? systemGreen,
    Color? destructive,
    Color? systemGray4,
    Color? systemGray5,
    Color? segmentedBackground,
  }) {
    return GlasmioColors(
      isDark: isDark ?? this.isDark,
      accent: accent ?? this.accent,
      content: content ?? this.content,
      secondaryContent: secondaryContent ?? this.secondaryContent,
      tertiaryContent: tertiaryContent ?? this.tertiaryContent,
      groupedBackground: groupedBackground ?? this.groupedBackground,
      elevatedBackground: elevatedBackground ?? this.elevatedBackground,
      separator: separator ?? this.separator,
      subtleStroke: subtleStroke ?? this.subtleStroke,
      systemGreen: systemGreen ?? this.systemGreen,
      destructive: destructive ?? this.destructive,
      systemGray4: systemGray4 ?? this.systemGray4,
      systemGray5: systemGray5 ?? this.systemGray5,
      segmentedBackground: segmentedBackground ?? this.segmentedBackground,
    );
  }

  @override
  GlasmioColors lerp(ThemeExtension<GlasmioColors>? other, double t) {
    if (other is! GlasmioColors) return this;
    return GlasmioColors(
      isDark: t < 0.5 ? isDark : other.isDark,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      content: Color.lerp(content, other.content, t) ?? content,
      secondaryContent:
          Color.lerp(secondaryContent, other.secondaryContent, t) ??
          secondaryContent,
      tertiaryContent:
          Color.lerp(tertiaryContent, other.tertiaryContent, t) ??
          tertiaryContent,
      groupedBackground:
          Color.lerp(groupedBackground, other.groupedBackground, t) ??
          groupedBackground,
      elevatedBackground:
          Color.lerp(elevatedBackground, other.elevatedBackground, t) ??
          elevatedBackground,
      separator: Color.lerp(separator, other.separator, t) ?? separator,
      subtleStroke:
          Color.lerp(subtleStroke, other.subtleStroke, t) ?? subtleStroke,
      systemGreen: Color.lerp(systemGreen, other.systemGreen, t) ?? systemGreen,
      destructive: Color.lerp(destructive, other.destructive, t) ?? destructive,
      systemGray4: Color.lerp(systemGray4, other.systemGray4, t) ?? systemGray4,
      systemGray5: Color.lerp(systemGray5, other.systemGray5, t) ?? systemGray5,
      segmentedBackground:
          Color.lerp(segmentedBackground, other.segmentedBackground, t) ??
          segmentedBackground,
    );
  }
}
