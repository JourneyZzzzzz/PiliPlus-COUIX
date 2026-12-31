import 'dart:async' show unawaited;
import 'dart:io' show Platform, exit;

import 'package:PiliPlus/glasmio/core/glasmio_adaptive.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart' show PlPlayerController;
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart'
    show fullMode, portraitUpMode;
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/foldable_utils.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart' show WidgetsBinding, Size;
import 'package:nativeapi/nativeapi.dart' as nativeapi show Size;
import 'package:win32/win32.dart' as kernel32;

abstract final class DeviceUtils {
  static final int sdkInt = AndroidHelper.sdkInt();

  static final isChromeOS = Platform.isAndroid && AndroidHelper.isChromeOS;

  static final bool isFoldableHardware =
      Platform.isAndroid && AndroidHelper.isFoldable;

  static const MethodChannel _displayMetricsChannel = MethodChannel(
    'com.example.piliplus/display_metrics',
  );

  /// Initializes native hardware form-factor signals (hinge sensor
  /// synchronously via JNI, plus physical diagonal inches via MethodChannel).
  static void initDisplayMetrics() {
    if (!Platform.isAndroid) return;
    GlasmioAdaptivePolicy.updateHardwareHints(
      hasHingeSensor: isFoldableHardware,
    );
    unawaited(refreshDisplayMetrics());
  }

  /// Refreshes physical screen diagonal inches from Android `DisplayMetrics`
  /// (safe no-op on non-Android or if the engine channel is unavailable).
  static Future<void> refreshDisplayMetrics() async {
    if (!Platform.isAndroid) return;
    try {
      final Map<Object?, Object?>? raw = await _displayMetricsChannel
          .invokeMethod<Map<Object?, Object?>>('getDisplayMetrics');
      if (raw == null) return;
      final Object? hinge = raw['hasHingeSensor'];
      final Object? diag = raw['diagonalInches'];
      GlasmioAdaptivePolicy.updateHardwareHints(
        hasHingeSensor: hinge is bool ? hinge : isFoldableHardware,
        physicalDiagonalInches: diag is num ? diag.toDouble() : null,
      );
      if (PlPlayerController.instance?.isFullScreen.value != true) {
        applyDefaultOrientation();
      }
    } catch (_) {
      // Keep hinge sensor hint + dp-geometry fallback if channel fails.
    }
  }

  static bool? _lastAppliedAllowLandscape;

  /// Whether the current viewport allows landscape feed browsing (desktop,
  /// ChromeOS, tablets, and unfolded foldables only — regular phones and
  /// folded cover screens remain portrait outside fullscreen video).
  static bool get allowsLandscapeFeed {
    if (PlatformUtils.isDesktop || isChromeOS) return true;
    if (FoldableUtils.isAdaptationActive) {
      if (FoldableUtils.isInnerScreen) return true;
      return !Pref.foldOuterLockPortrait;
    }
    return GlasmioAdaptivePolicy.allowsLandscapeFeed(size);
  }

  /// Applies the form-factor-appropriate default screen orientation and keeps
  /// [GlobalData.horizontalScreen] in sync (portrait lock on regular phones
  /// and folded cover screens; unconstrained rotation on unfolded foldables
  /// and tablets).
  ///
  /// When [force] is `false` (e.g. from `didChangeMetrics`), skips redundant
  /// platform orientation calls if the policy hasn't changed. Pass `force: true`
  /// on startup and when exiting fullscreen video playback.
  static Future<void>? applyDefaultOrientation({bool force = false}) {
    if (!PlatformUtils.isMobile || isChromeOS) return null;
    final Size currentSize = size;
    if (currentSize.shortestSide <= 0) return null;
    final bool allowLandscape = allowsLandscapeFeed;
    GlobalData().horizontalScreen = allowLandscape;
    if (!force && _lastAppliedAllowLandscape == allowLandscape) {
      return null;
    }
    _lastAppliedAllowLandscape = allowLandscape;
    return allowLandscape ? fullMode() : portraitUpMode();
  }

  static bool get isTablet {
    if (FoldableUtils.isAdaptationActive && FoldableUtils.isInnerScreen) {
      return true;
    }
    return size.shortestSide >= 600;
  }

  static Size get size {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize / view.devicePixelRatio;
  }

  static String get platformName => PlatformUtils.isDesktop
      ? 'desktop'
      : isTablet
      ? 'pad'
      : 'phone';

  static void exitApp() {
    if (Platform.isWindows) {
      // flutter_inappwebview
      // 6.2.0-beta.2+ https://github.com/pichillilorenzo/flutter_inappwebview/issues/2482
      // 6.1.5 https://github.com/pichillilorenzo/flutter_inappwebview/issues/2512#issuecomment-3031039587
      final hProcess = kernel32.GetCurrentProcess();
      kernel32.TerminateProcess(hProcess, 0);
    } else {
      exit(0);
    }
  }

  // Linux 的 workArea 不含顶栏、窗口间隙与标题栏，固定 400×720 的最小
  // 尺寸会把窗口顶出屏幕（Wayland 平铺合成器尤其明显）。其余平台维持原行为。
  static nativeapi.Size get desktopMinSize => Platform.isLinux
      ? const nativeapi.Size(width: 0, height: 0)
      : const nativeapi.Size(width: 400, height: 720);
}
