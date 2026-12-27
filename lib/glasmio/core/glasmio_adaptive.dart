import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Responsive width tiers modeled after cilicili's `AdaptiveLayoutPolicy`
/// for seamless phone portrait, phone landscape, foldable inner/outer displays,
/// and tablet layouts.
enum GlasmioWidthTier {
  compact,
  medium,
  expanded,
  wide,
}

/// Unified adaptive layout policy shared across Home, Dynamics, Mine/Settings,
/// Video Detail, and navigation chrome.
abstract final class GlasmioAdaptivePolicy {
  static const double formListMaxWidth = 680.0;
  static const double readableListMaxWidth = 760.0;
  static const double multiColumnFeedMaxWidth = 1360.0;
  static const double videoSplitMinWidth = 640.0;
  static const double videoSplitMinHeight = 340.0;

  static bool isLandscape(Size size) => size.width > size.height;

  /// Wide Pad/tablet landscape (>= 900x600) docks the full interactive Liquid
  /// Glass navigation capsule at the top-center (matching cilicili's iPad bar)
  /// so all 4-5 card columns remain completely unobstructed.
  static bool useTopCenterPadNav(Size size) =>
      size.width >= 900.0 && size.height >= 600.0;

  /// Detects unfolded foldable inner displays (near-square large aspect ratio).
  static bool isUnfoldedInnerDisplay(Size size) {
    final double minSide = math.min(size.width, size.height);
    final double maxSide = math.max(size.width, size.height);
    return minSide >= 540.0 && maxSide >= 640.0 && (maxSide / minSide) <= 1.55;
  }

  static GlasmioWidthTier widthTier(Size size) {
    final double w = math.max(size.width, 0.0);
    if (w < 560.0) return GlasmioWidthTier.compact;
    if (w < 840.0) return GlasmioWidthTier.medium;
    if (w < 1120.0) return GlasmioWidthTier.expanded;
    return GlasmioWidthTier.wide;
  }

  /// Responsive page horizontal edge inset.
  static double horizontalInset(Size size) {
    return switch (widthTier(size)) {
      GlasmioWidthTier.compact => 16.0,
      GlasmioWidthTier.medium => 20.0,
      GlasmioWidthTier.expanded => 24.0,
      GlasmioWidthTier.wide => 28.0,
    };
  }

  /// Multi-column video feed column count (2 -> 3 -> 4 -> 5), enforcing even
  /// columns on landscape unfolded foldables so cards never straddle the hinge.
  static int feedGridColumns(Size size) {
    final double w = math.max(size.width, 0.0);
    int cols;
    if (w < 560.0) {
      cols = 2;
    } else if (w < 820.0) {
      cols = 3;
    } else if (w < 1120.0) {
      cols = 4;
    } else {
      cols = 5;
    }
    if (isUnfoldedInnerDisplay(size) && isLandscape(size) && cols > 2 && cols.isOdd) {
      cols -= 1;
    }
    return cols;
  }

  /// Whether Master-Detail split views (such as Settings) should display
  /// a persistent primary menu sidebar on the left and the active secondary
  /// detail page on the right.
  static bool shouldUseMasterDetail(Size size) =>
      size.width >= 760.0 && size.height >= 480.0;

  /// Clamped sidebar width for Master-Detail split views (iPadOS standard).
  static double masterDetailSidebarWidth(double totalWidth) =>
      (totalWidth * 0.34).roundToDouble().clamp(300.0, 380.0);

  /// Multi-column Dynamics grid count:
  /// - Portrait compact phone (< 600dp): 1 column
  /// - Compact landscape / Fold portrait (600..839dp): 2 columns
  /// - Wide tablet / Fold unfolded (>= 840dp): 3 columns (spacious cards)
  static int dynamicWaterfallColumns(Size size) {
    final double w = math.max(size.width, 0.0);
    if (w < 600.0) return 1;
    if (w < 840.0) return 2;
    return 3;
  }

  /// Centers forms, grouped Mine/Settings cards, and single-column lists at a
  /// comfortable reading width on wide landscape screens.
  static double readableHorizontalMargin(
    double availableWidth, {
    double baseInset = 16.0,
    double maxContentWidth = formListMaxWidth,
  }) {
    final double base = math.max(baseInset, 0.0);
    if (availableWidth <= 0.0 || maxContentWidth <= 0.0) return base;
    return math.max(base, ((availableWidth - maxContentWidth) * 0.5).floorToDouble());
  }

  /// Whether Video Detail should render in side-by-side two-column split mode.
  static bool shouldUseVideoSplit(Size size) {
    return isLandscape(size) &&
        size.width >= videoSplitMinWidth &&
        size.height >= videoSplitMinHeight;
  }

  /// Two-column Video Detail widths (left player+intro+related, right comments),
  /// modeled on cilicili's ~64% / 36% split ratio.
  static ({double playerWidth, double rightWidth}) videoSplitWidths(
    double totalWidth,
  ) {
    final double safeTotal = math.max(totalWidth, videoSplitMinWidth);
    final double rightWidth = safeTotal >= 760.0
        ? (safeTotal * 0.36).roundToDouble().clamp(300.0, 420.0)
        : (safeTotal * 0.40).roundToDouble().clamp(260.0, 340.0);
    final double playerWidth = math.max(safeTotal - rightWidth, 320.0);
    return (
      playerWidth: playerWidth,
      rightWidth: math.max(safeTotal - playerWidth, 260.0),
    );
  }
}
