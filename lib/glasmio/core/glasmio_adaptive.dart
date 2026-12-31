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

/// Physical display form factor classified from logical dp dimensions.
enum GlasmioDeviceForm {
  phone,
  foldable,
  tablet;

  String get label => switch (this) {
    GlasmioDeviceForm.phone => '手机',
    GlasmioDeviceForm.foldable => '折叠屏',
    GlasmioDeviceForm.tablet => '平板',
  };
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

  /// Notifies adaptive listeners when native hardware display hints arrive
  /// or refresh (e.g. physical diagonal inches after foldable posture change).
  static final ValueNotifier<int> hardwareVersion = ValueNotifier<int>(0);

  static bool? _hasHingeSensor;
  static double? _physicalDiagonalInches;

  static bool? get hasHingeSensor => _hasHingeSensor;
  static double? get physicalDiagonalInches => _physicalDiagonalInches;

  /// Updates cached native hardware signals (Android `FEATURE_SENSOR_HINGE_ANGLE`
  /// and validated physical diagonal inches from `DisplayMetrics`).
  static void updateHardwareHints({
    bool? hasHingeSensor,
    double? physicalDiagonalInches,
  }) {
    bool changed = false;
    if (hasHingeSensor != null && _hasHingeSensor != hasHingeSensor) {
      _hasHingeSensor = hasHingeSensor;
      changed = true;
    }
    if (physicalDiagonalInches != null &&
        physicalDiagonalInches.isFinite &&
        physicalDiagonalInches >= 3.0 &&
        physicalDiagonalInches <= 30.0) {
      if (_physicalDiagonalInches == null ||
          (_physicalDiagonalInches! - physicalDiagonalInches).abs() > 0.05) {
        _physicalDiagonalInches = physicalDiagonalInches;
        changed = true;
      }
    }
    if (changed) {
      hardwareVersion.value++;
    }
  }

  /// Short diagnostic tag describing the active hardware detection signals
  /// for display in Settings (e.g. `7.9" 铰链` or `11.5"`).
  static String hardwareTelemetryTag(Size screenSize) {
    final parts = <String>[];
    final double? diag = _physicalDiagonalInches;
    if (diag != null && diag >= 3.0 && diag <= 30.0) {
      parts.add('${diag.toStringAsFixed(1)}"');
    }
    if (_hasHingeSensor == true) {
      parts.add(
        math.min(screenSize.width, screenSize.height) < 540.0
            ? '折叠外屏'
            : '铰链识别',
      );
    }
    return parts.join(' ');
  }

  /// Classifies the active viewport into phone, unfolded foldable inner
  /// display, or tablet using a 4-tier hardware + physical + dp hierarchy:
  /// 1. Compact viewport (`shortestSide < 540dp`): phone (also covers folded
  ///    cover screens and narrow split-screen windows).
  /// 2. Android `FEATURE_SENSOR_HINGE_ANGLE` (`_hasHingeSensor == true`):
  ///    unfolded foldable — accurately captures wide 4:3 / 16:10 foldables
  ///    (e.g. Pura X, Xiaomi 18 Fold, Mix Fold, Find N, Z Fold) whose dp
  ///    aspect ratio overlaps small tablets.
  /// 3. Physical screen diagonal in inches (`DisplayMetrics`):
  ///    `>= 8.2"` -> tablet (8.3" iPad mini, 8.8" Y700, 11"–14" Pads);
  ///    `6.2"..8.2"` with `shortestSide >= 540dp` -> foldable fallback.
  /// 4. Cross-platform dp-geometry fallback (iOS / desktop / unknown ROMs):
  ///    near-square (`ratio <= 1.38 && longestSide < 960dp`) -> foldable;
  ///    otherwise tablet.
  static GlasmioDeviceForm deviceForm(Size screenSize) {
    final double minSide = math.min(screenSize.width, screenSize.height);
    final double maxSide = math.max(screenSize.width, screenSize.height);
    if (minSide < 540.0) return GlasmioDeviceForm.phone;

    if (_hasHingeSensor == true) {
      return GlasmioDeviceForm.foldable;
    }

    final double? diag = _physicalDiagonalInches;
    if (diag != null && diag >= 3.0 && diag <= 30.0) {
      if (diag >= 8.2) return GlasmioDeviceForm.tablet;
      if (diag >= 6.2) return GlasmioDeviceForm.foldable;
    }

    if (maxSide < 960.0 && (maxSide / math.max(minSide, 1.0)) <= 1.38) {
      return GlasmioDeviceForm.foldable;
    }
    return GlasmioDeviceForm.tablet;
  }

  /// Detects unfolded foldable inner displays (near-square large aspect ratio).
  static bool isUnfoldedInnerDisplay(Size size) =>
      deviceForm(size) == GlasmioDeviceForm.foldable;

  /// Whether the active display form factor supports landscape feed browsing:
  /// - Regular phones and folded foldable cover screens (`phone`): `false`
  ///   (main feeds stay portrait; fullscreen video still rotates freely).
  /// - Unfolded foldables (`foldable`) and tablets (`tablet`): `true`.
  static bool allowsLandscapeFeed(Size screenSize) =>
      deviceForm(screenSize) != GlasmioDeviceForm.phone;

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

  /// Allowed manual column choices for the Home feed on the detected device.
  static List<int> homeFeedColumnChoices(Size screenSize) {
    return switch (deviceForm(screenSize)) {
      GlasmioDeviceForm.foldable => const <int>[3, 4],
      GlasmioDeviceForm.tablet => const <int>[3, 4, 5],
      GlasmioDeviceForm.phone => const <int>[3, 4, 5],
    };
  }

  /// Allowed manual column choices for multi-column Dynamics (foldable & tablet).
  static List<int> dynamicsColumnChoices(Size screenSize) => const <int>[2, 3];

  /// Optional per-screen column count override registered by FoldableUtils
  /// (outer / inner portrait / inner landscape). Returns null to fall back to
  /// GlasmioAdaptivePolicy's default column logic.
  static int? Function(Size screenSize)? feedGridColumnsOverride;

  /// Multi-column Home video feed column count by dp width & device form:
  /// - Phone: 2 cols portrait (< 560dp), 3..4 cols landscape
  /// - Foldable inner display: 3 or 4 cols (auto: < 760dp -> 3, >= 760dp -> 4)
  /// - Tablet: 3, 4, or 5 cols (auto: < 840dp -> 3, < 1120dp -> 4, >= 1120dp -> 5)
  static int feedGridColumns(
    Size availSize, {
    Size? screenSize,
    int preferredColumns = 0,
  }) {
    final Size deviceSize = screenSize ?? availSize;
    final int? foldOverride = feedGridColumnsOverride?.call(deviceSize);
    if (foldOverride != null && foldOverride > 0) {
      return foldOverride;
    }
    final GlasmioDeviceForm form = deviceForm(deviceSize);
    final double w = math.max(availSize.width, 0.0);

    switch (form) {
      case GlasmioDeviceForm.phone:
        if (w < 560.0) return 2;
        if (w < 840.0) return 3;
        return 4;
      case GlasmioDeviceForm.foldable:
        if (preferredColumns > 0) {
          return preferredColumns.clamp(3, 4);
        }
        return w < 760.0 ? 3 : 4;
      case GlasmioDeviceForm.tablet:
        if (preferredColumns > 0) {
          return preferredColumns.clamp(3, 5);
        }
        if (w < 840.0) return 3;
        if (w < 1120.0) return 4;
        return 5;
    }
  }

  /// Whether Master-Detail split views (such as Settings) should display
  /// a persistent primary menu sidebar on the left and the active secondary
  /// detail page on the right.
  static bool shouldUseMasterDetail(Size size) =>
      size.width >= 760.0 && size.height >= 480.0;

  /// Clamped sidebar width for Master-Detail split views (iPadOS standard).
  static double masterDetailSidebarWidth(double totalWidth) =>
      (totalWidth * 0.34).roundToDouble().clamp(300.0, 380.0);

  /// Multi-column Dynamics waterfall column count by dp width & device form:
  /// - Portrait compact phone (< 600dp): 1 column
  /// - Foldable / Tablet / wide landscape: 2 or 3 columns
  ///   (auto: < 840dp -> 2, >= 840dp -> 3; user override clamps to 2..3)
  static int dynamicWaterfallColumns(
    Size availSize, {
    Size? screenSize,
    int preferredColumns = 0,
  }) {
    final Size deviceSize = screenSize ?? availSize;
    final GlasmioDeviceForm form = deviceForm(deviceSize);
    final double w = math.max(availSize.width, 0.0);

    if (form == GlasmioDeviceForm.phone && w < 600.0) {
      return 1;
    }
    if (preferredColumns > 0) {
      return preferredColumns.clamp(2, 3);
    }
    return w < 840.0 ? 2 : 3;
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
