import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui'
    show DisplayFeature, DisplayFeatureState, DisplayFeatureType, Rect, Size;

import 'package:PiliPlus/glasmio/core/glasmio_adaptive.dart';
import 'package:PiliPlus/models/common/fold_inner_watch_style.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/max_screen_size.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/foundation.dart'
    show clampDouble, debugPrint, kDebugMode;
import 'package:flutter/services.dart' show EventChannel, MethodChannel;
import 'package:get/get.dart' show RxInt, Rxn;

/// Screen slot classification matching BILIDUO's Xiaomi 18 Fold (`lhasa`) model.
enum FoldableSlot {
  outerPortrait('外屏竖屏'),
  outerLandscape('外屏横屏'),
  innerLandscape('内屏横屏'),
  innerPortrait('内屏竖屏');

  final String label;
  const FoldableSlot(this.label);

  bool get isInner =>
      this == FoldableSlot.innerLandscape ||
      this == FoldableSlot.innerPortrait;

  bool get isLandscape =>
      this == FoldableSlot.innerLandscape ||
      this == FoldableSlot.outerLandscape;
}

/// Physical posture classification matching BILIDUO (`COVER`, `INNER_FLAT_*`,
/// `TABLETOP_HOVER`, `BOOK_HOVER`).
enum FoldablePosture {
  cover,
  innerFlatLandscape,
  innerFlatPortrait,
  tabletopHover,
  bookHover,
}

class FoldableNativeMetrics {
  final bool isLhasa;
  final bool isFoldable;
  final bool isInnerScreen;
  final int widthPx;
  final int heightPx;
  final int physicalWidthPx;
  final int physicalHeightPx;
  final double density;
  final int rotation;
  final FoldableSlot slot;
  final int refreshRate;

  const FoldableNativeMetrics({
    required this.isLhasa,
    required this.isFoldable,
    required this.isInnerScreen,
    required this.widthPx,
    required this.heightPx,
    required this.physicalWidthPx,
    required this.physicalHeightPx,
    required this.density,
    required this.rotation,
    required this.slot,
    required this.refreshRate,
  });

  factory FoldableNativeMetrics.fromMap(Map<dynamic, dynamic> map) {
    final slotName = map['slot'] as String?;
    final slot = switch (slotName) {
      'innerLandscape' => FoldableSlot.innerLandscape,
      'innerPortrait' => FoldableSlot.innerPortrait,
      'outerLandscape' => FoldableSlot.outerLandscape,
      _ => FoldableSlot.outerPortrait,
    };
    return FoldableNativeMetrics(
      isLhasa: map['isLhasa'] == true,
      isFoldable: map['isFoldable'] == true,
      isInnerScreen: map['isInnerScreen'] == true,
      widthPx: (map['widthPx'] as num?)?.toInt() ?? 0,
      heightPx: (map['heightPx'] as num?)?.toInt() ?? 0,
      physicalWidthPx: (map['physicalWidthPx'] as num?)?.toInt() ?? 0,
      physicalHeightPx: (map['physicalHeightPx'] as num?)?.toInt() ?? 0,
      density: (map['density'] as num?)?.toDouble() ?? 1.0,
      rotation: (map['rotation'] as num?)?.toInt() ?? 0,
      slot: slot,
      refreshRate: (map['refreshRate'] as num?)?.toInt() ?? 120,
    );
  }
}

/// Central Xiaomi 18 Fold (`lhasa`) & Android foldable coordinator.
///
/// Bridges native `MainActivity` display/orientation/LTPO events with Dart-side
/// grid column counts, dual-pane video layout, and half-folded hover mode.
abstract final class FoldableUtils {
  static const MethodChannel _methodChannel = MethodChannel(
    'com.example.piliplus/foldable',
  );
  static const EventChannel _eventChannel = EventChannel(
    'com.example.piliplus/foldable_events',
  );

  static const double kDefaultDualPaneRightFraction = 0.38;
  static const double kMinDualPaneRightFraction = 0.24;
  static const double kMaxDualPaneRightFraction = 0.56;

  static StreamSubscription<dynamic>? _subscription;
  static bool _initialized = false;

  static final Rxn<FoldableNativeMetrics> nativeMetrics =
      Rxn<FoldableNativeMetrics>();

  /// Increments whenever native display state or user foldable preferences change.
  static final RxInt revision = RxInt(0);

  static bool _isTabletopHover = false;
  static bool _isVideoPageActive = false;
  static int _activeVideoPageCount = 0;
  static bool _isVideoPlaying = false;
  static double _videoFps = 0.0;

  static bool get isTabletopHover => _isTabletopHover;

  static void enterVideoPage() {
    _activeVideoPageCount += 1;
    syncVideoState(isVideoPageActive: true);
  }

  static void leaveVideoPage() {
    if (_activeVideoPageCount > 0) {
      _activeVideoPageCount -= 1;
    }
    if (_activeVideoPageCount == 0) {
      syncVideoState(isVideoPageActive: false, isTabletopHover: false);
    }
  }

  static bool get isFoldableDevice =>
      Platform.isAndroid &&
      (AndroidHelper.isFoldable ||
          (nativeMetrics.value?.isFoldable ?? false) ||
          (nativeMetrics.value?.isLhasa ?? false));

  static bool get isLhasa =>
      Platform.isAndroid && (nativeMetrics.value?.isLhasa ?? false);

  static bool get isAdaptationActive =>
      Platform.isAndroid && isFoldableDevice && Pref.foldAutoAdaptation;

  static bool get isInnerScreen => nativeMetrics.value?.isInnerScreen ?? false;

  static bool get isAutoDualPaneActive => isAdaptationActive && isInnerScreen;

  static bool get shouldAutoCinemaOnInnerLandscape {
    if (!isAdaptationActive) return false;
    if (Pref.foldInnerWatchStyle != FoldInnerWatchStyle.cinema) return false;
    final slot = nativeMetrics.value?.slot;
    return slot == FoldableSlot.innerLandscape && !_isTabletopHover;
  }

  static void _bumpRevision() {
    revision.value++;
    GlasmioAdaptivePolicy.hardwareVersion.value++;
  }

  static Future<void> init() async {
    if (_initialized || !Platform.isAndroid) return;
    _initialized = true;
    GlasmioAdaptivePolicy.feedGridColumnsOverride = columnsForViewport;
    try {
      final raw = await _methodChannel.invokeMethod<dynamic>('getMetrics');
      if (raw is Map) {
        nativeMetrics.value = FoldableNativeMetrics.fromMap(raw);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('FoldableUtils.getMetrics error: $e');
    }

    await syncNativePolicy();

    try {
      _subscription = _eventChannel.receiveBroadcastStream().listen(
        (event) {
          if (event is Map) {
            nativeMetrics.value = FoldableNativeMetrics.fromMap(event);
            MaxScreenSize.refresh();
            _bumpRevision();
          }
        },
        onError: (Object error) {
          if (kDebugMode) debugPrint('FoldableUtils event error: $error');
        },
      );
    } catch (e) {
      if (kDebugMode) debugPrint('FoldableUtils listen error: $e');
    }
  }

  static void notifyPrefsChanged() {
    _bumpRevision();
    syncNativePolicy();
  }

  static Future<void> syncNativePolicy() async {
    if (!Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod<void>('updatePolicy', {
        'foldAutoAdaptation': Pref.foldAutoAdaptation,
        'outerLockPortrait': Pref.foldOuterLockPortrait,
        'dynamicRefreshRate': Pref.foldDynamicRefreshRate,
      });
    } catch (_) {}
  }

  static Future<void> syncVideoState({
    bool? isVideoPageActive,
    bool? isPlaying,
    double? videoFps,
    bool? isTabletopHover,
  }) async {
    if (isVideoPageActive != null) _isVideoPageActive = isVideoPageActive;
    if (isPlaying != null) _isVideoPlaying = isPlaying;
    if (videoFps != null) _videoFps = videoFps;
    if (isTabletopHover != null) _isTabletopHover = isTabletopHover;

    if (!Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod<dynamic>('updateVideoState', {
        'isVideoPageActive': _isVideoPageActive,
        'isPlaying': _isVideoPlaying,
        'videoFps': _videoFps,
        'isTabletopHover': _isTabletopHover,
      });
    } catch (_) {}
  }

  static void setTabletopHover(bool value) {
    if (_isTabletopHover == value) return;
    _isTabletopHover = value;
    syncVideoState(isTabletopHover: value);
  }

  /// Resolves the active screen slot using native Xiaomi 18 Fold physical
  /// metrics first, falling back to viewport size (`shortestSide >= 512dp`).
  static FoldableSlot resolveSlot(Size viewportSize) {
    final metrics = nativeMetrics.value;
    final bool inner = metrics != null
        ? metrics.isInnerScreen
        : viewportSize.shortestSide >= 512.0;
    final bool landscape = viewportSize.width >= viewportSize.height;
    if (inner) {
      return landscape
          ? FoldableSlot.innerLandscape
          : FoldableSlot.innerPortrait;
    }
    return landscape ? FoldableSlot.outerLandscape : FoldableSlot.outerPortrait;
  }

  /// Extracts a valid half-opened fold/hinge rect from Flutter's DisplayFeatures.
  static Rect? extractHalfOpenedHinge(
    List<DisplayFeature> displayFeatures,
    Size viewportSize,
  ) {
    if (viewportSize.isEmpty) return null;
    for (final feature in displayFeatures) {
      if ((feature.type == DisplayFeatureType.hinge ||
              feature.type == DisplayFeatureType.fold) &&
          feature.state == DisplayFeatureState.postureHalfOpened) {
        final Rect b = feature.bounds;
        if (b.width <= 0 && b.height <= 0) continue;
        final bool isHorizontal = b.width > b.height;
        if (isHorizontal) {
          if (b.top > viewportSize.height * 0.2 &&
              b.bottom < viewportSize.height * 0.8) {
            return b;
          }
        } else {
          if (b.left > viewportSize.width * 0.2 &&
              b.right < viewportSize.width * 0.8) {
            return b;
          }
        }
      }
    }
    return null;
  }

  static FoldablePosture resolvePosture(
    Size viewportSize,
    Rect? halfOpenedHinge,
  ) {
    if (halfOpenedHinge != null) {
      return halfOpenedHinge.width > halfOpenedHinge.height
          ? FoldablePosture.tabletopHover
          : FoldablePosture.bookHover;
    }
    final slot = resolveSlot(viewportSize);
    return switch (slot) {
      FoldableSlot.innerLandscape => FoldablePosture.innerFlatLandscape,
      FoldableSlot.innerPortrait => FoldablePosture.innerFlatPortrait,
      FoldableSlot.outerPortrait || FoldableSlot.outerLandscape =>
        FoldablePosture.cover,
    };
  }

  /// Returns configured fixed column count (2..4) for the given screen slot,
  /// or `null` when set to 0 (follow PiliPlus's recommendCardWidth).
  static int? columnsForSlot(FoldableSlot slot) {
    if (!isAdaptationActive) return null;
    final int cols = switch (slot) {
      FoldableSlot.innerLandscape => Pref.foldColsInnerLandscape,
      FoldableSlot.innerPortrait => Pref.foldColsInnerPortrait,
      FoldableSlot.outerPortrait || FoldableSlot.outerLandscape =>
        Pref.foldColsOuter,
    };
    if (cols < 2 || cols > 4) return null;
    return cols;
  }

  static int? columnsForViewport(Size viewportSize) {
    if (!isAdaptationActive) return null;
    return columnsForSlot(resolveSlot(viewportSize));
  }

  static Future<void> setColumnsForSlot(FoldableSlot slot, int columns) async {
    final int clamped = columns == 0 ? 0 : columns.clamp(2, 4);
    final String key = switch (slot) {
      FoldableSlot.innerLandscape => SettingBoxKey.foldColsInnerLandscape,
      FoldableSlot.innerPortrait => SettingBoxKey.foldColsInnerPortrait,
      FoldableSlot.outerPortrait || FoldableSlot.outerLandscape =>
        SettingBoxKey.foldColsOuter,
    };
    await GStorage.setting.put(key, clamped);
    _bumpRevision();
  }

  static Future<void> setDualPaneRightFraction(double fraction) async {
    final clamped = clampDouble(
      fraction,
      kMinDualPaneRightFraction,
      kMaxDualPaneRightFraction,
    );
    await GStorage.setting.put(
      SettingBoxKey.foldDualPaneRightFraction,
      clamped,
    );
    _bumpRevision();
  }

  static Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _initialized = false;
  }
}
