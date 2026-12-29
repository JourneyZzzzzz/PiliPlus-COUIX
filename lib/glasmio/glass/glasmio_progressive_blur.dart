import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_backdrop.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:material_ui/material_ui.dart';

/// Skia-native progressive top-edge optical defocus blur for scrolling pages
/// beneath floating Glasmio header bars (mirrors Glasmio's ProgressiveBackdropBlur).
///
/// Pre-blurs and alpha-masks a downsampled strip (`<= 360x72`) asynchronously
/// on the raster thread so 120Hz scrolling executes zero `toImageSync` stalls,
/// zero per-frame `saveLayer` allocations, and zero full-resolution blur passes.
class GlasmioProgressiveTopBlur extends SingleChildRenderObjectWidget {
  const GlasmioProgressiveTopBlur({
    super.key,
    required this.blurHeight,
    this.backgroundColor,
    required super.child,
  });

  final double blurHeight;
  final Color? backgroundColor;

  @override
  RenderObject createRenderObject(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return _RenderGlasmioProgressiveTopBlur(
      blurHeight: blurHeight,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      dark: glasmio.isDark,
      veilColor: backgroundColor ?? glasmio.groupedBackground,
      disableBlur: MediaQuery.disableAnimationsOf(context),
      isTablet: MediaQuery.sizeOf(context).shortestSide >= 600,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioProgressiveTopBlur renderObject,
  ) {
    final glasmio = GlasmioColors.of(context);
    renderObject
      ..blurHeight = blurHeight
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..dark = glasmio.isDark
      ..veilColor = backgroundColor ?? glasmio.groupedBackground
      ..disableBlur = MediaQuery.disableAnimationsOf(context)
      ..isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  }
}

class _RenderGlasmioProgressiveTopBlur extends RenderProxyBox {
  _RenderGlasmioProgressiveTopBlur({
    required double blurHeight,
    required double devicePixelRatio,
    required bool dark,
    required Color veilColor,
    required bool disableBlur,
    required bool isTablet,
  }) : _blurHeight = blurHeight,
       _devicePixelRatio = devicePixelRatio,
       _dark = dark,
       _veilColor = veilColor,
       _disableBlur = disableBlur,
       _isTablet = isTablet;

  double _blurHeight;
  set blurHeight(double value) {
    if (_blurHeight == value) return;
    _blurHeight = value;
    markNeedsCompositedLayerUpdate();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsCompositedLayerUpdate();
  }

  bool _dark;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    markNeedsCompositedLayerUpdate();
  }

  Color _veilColor;
  set veilColor(Color value) {
    if (_veilColor == value) return;
    _veilColor = value;
    markNeedsCompositedLayerUpdate();
  }

  bool _disableBlur;
  set disableBlur(bool value) {
    if (_disableBlur == value) return;
    _disableBlur = value;
    markNeedsCompositedLayerUpdate();
  }

  bool _isTablet;
  set isTablet(bool value) {
    if (_isTablet == value) return;
    _isTablet = value;
    markNeedsCompositedLayerUpdate();
  }

  void _onAsyncStripReady() {
    if (attached) {
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioProgressiveTopBlurLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioProgressiveTopBlurLayer();
    nextLayer
      ..onCaptureReady = _onAsyncStripReady
      ..size = size
      ..blurHeight = _blurHeight
      ..devicePixelRatio = _devicePixelRatio
      ..dark = _dark
      ..veilColor = _veilColor
      ..disableBlur = _disableBlur
      ..isTablet = _isTablet;
    return nextLayer;
  }
}

class _GlasmioProgressiveTopBlurLayer extends OffsetLayer {
  static const _maskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xD6FFFFFF),
    Color(0x8AFFFFFF),
    Color(0x3DFFFFFF),
    Color(0x10FFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _maskStops = <double>[0.0, 0.36, 0.52, 0.66, 0.80, 0.91, 1.0];

  // Refresh blurred top strip asynchronously at ~30Hz max during 120Hz scroll,
  // with a trailing timer snapping to the exact resting content once scroll stops.
  static const int _kMinCaptureIntervalUs = 33000;

  VoidCallback? _onCaptureReady;
  set onCaptureReady(VoidCallback? value) => _onCaptureReady = value;

  ui.Image? _cachedMaskedStrip;
  double _cachedVisibleSrcHeight = 0.0;
  ui.Picture? _lastPicture;
  int _lastCaptureUs = 0;
  bool _paramsDirty = true;
  bool _captureInFlight = false;
  bool _presentingAsyncStrip = false;
  bool _disposed = false;
  Timer? _trailingTimer;

  Size _size = Size.zero;
  set size(Size value) {
    if (_size == value) return;
    _size = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  double _blurHeight = 0.0;
  set blurHeight(double value) {
    if (_blurHeight == value) return;
    _blurHeight = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  double _devicePixelRatio = 1.0;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  bool _dark = false;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  Color _veilColor = const Color(0xFFF2F2F6);
  set veilColor(Color value) {
    if (_veilColor == value) return;
    _veilColor = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  bool _disableBlur = false;
  set disableBlur(bool value) {
    if (_disableBlur == value) return;
    _disableBlur = value;
    _paramsDirty = true;
    if (value) {
      _trailingTimer?.cancel();
      _trailingTimer = null;
      final old = _cachedMaskedStrip;
      _cachedMaskedStrip = null;
      if (old != null) {
        SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    markNeedsAddToScene();
  }

  bool _isTablet = false;
  set isTablet(bool value) {
    if (_isTablet == value) return;
    _isTablet = value;
    _paramsDirty = true;
    markNeedsAddToScene();
  }

  @override
  bool get alwaysNeedsAddToScene => !_disableBlur;

  @override
  void dispose() {
    _disposed = true;
    _trailingTimer?.cancel();
    _trailingTimer = null;
    _cachedMaskedStrip?.dispose();
    _cachedMaskedStrip = null;
    _lastPicture?.dispose();
    _lastPicture = null;
    _onCaptureReady = null;
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    addChildrenToScene(builder);

    // Never re-run offscreen strip capture when an enclosing or sibling
    // GlasmioBackdropSource is snapshotting children for glass refraction.
    if (GlasmioBackdropCaptureGuard.isCapturing) {
      builder.pop();
      return;
    }

    final double h = _blurHeight.clamp(0.0, _size.height);
    if (h > 1.0 && _size.width > 1.0) {
      if (_paramsDirty || _lastPicture == null) {
        _rebuildOverlayPicture(_size.width, h);
      }
      if (_lastPicture != null) {
        builder.addPicture(Offset.zero, _lastPicture!);
      }

      final bool justPresenting = _presentingAsyncStrip;
      _presentingAsyncStrip = false;

      if (!justPresenting &&
          !_disableBlur &&
          firstChild != null &&
          !_captureInFlight) {
        final int nowUs = DateTime.now().microsecondsSinceEpoch;
        final int elapsedUs = nowUs - _lastCaptureUs;
        if (!_paramsDirty &&
            _cachedMaskedStrip != null &&
            elapsedUs < _kMinCaptureIntervalUs) {
          if (_trailingTimer == null) {
            final int waitUs = (_kMinCaptureIntervalUs - elapsedUs) + 2000;
            _trailingTimer = Timer(Duration(microseconds: waitUs), () {
              _trailingTimer = null;
              if (!_disposed) _onCaptureReady?.call();
            });
          }
        } else {
          _trailingTimer?.cancel();
          _trailingTimer = null;
          _scheduleAsyncStripCapture(
            width: _size.width,
            visibleHeight: h,
            nowUs: nowUs,
          );
        }
      }
      _paramsDirty = false;
    }

    builder.pop();
  }

  void _scheduleAsyncStripCapture({
    required double width,
    required double visibleHeight,
    required int nowUs,
  }) {
    final double captureH = (visibleHeight + 18.0).clamp(
      visibleHeight,
      _size.height,
    );
    // Optical defocus carries only low-frequency color; cap strip to <= 360x72
    // and pre-blur + pre-mask at that tiny resolution asynchronously on raster.
    final double maxRatioByWidth = 360.0 / math.max(width, 1.0);
    final double sampleRatio = math.min(
      (_devicePixelRatio * 0.25).clamp(0.28, 0.65),
      maxRatioByWidth.clamp(0.18, 0.65),
    );
    final int imgW = (width * sampleRatio).ceil().clamp(1, 360);
    final int imgH = (captureH * sampleRatio).ceil().clamp(1, 72);
    final double maskH = ((visibleHeight / math.max(captureH, 1.0)) * imgH)
        .clamp(1.0, imgH.toDouble());
    final double scaledSigma = ((_isTablet ? 9.0 : 11.0) * sampleRatio).clamp(
      1.6,
      8.0,
    );
    final Color capturedVeil = _veilColor;

    final snapBuilder = ui.SceneBuilder();
    final scale = Float64List(16)
      ..[0] = sampleRatio
      ..[5] = sampleRatio
      ..[10] = 1.0
      ..[15] = 1.0;
    snapBuilder.pushTransform(scale);
    GlasmioBackdropCaptureGuard.enter();
    try {
      addChildrenToScene(snapBuilder);
    } finally {
      GlasmioBackdropCaptureGuard.exit();
    }
    snapBuilder.pop();
    final ui.Scene scene = snapBuilder.build();

    _captureInFlight = true;
    _lastCaptureUs = nowUs;

    unawaited(
      _rasterizeMaskedStripAsync(
        scene: scene,
        imgW: imgW,
        imgH: imgH,
        maskH: maskH,
        scaledSigma: scaledSigma,
        veilColor: capturedVeil,
      ).then((maskedStrip) {
        _captureInFlight = false;
        if (_disposed) {
          maskedStrip?.dispose();
          return;
        }
        if (maskedStrip == null) return;
        final ui.Image? old = _cachedMaskedStrip;
        _cachedMaskedStrip = maskedStrip;
        _cachedVisibleSrcHeight = maskH;
        final double h = _blurHeight.clamp(0.0, _size.height);
        if (h > 1.0 && _size.width > 1.0) {
          _rebuildOverlayPicture(_size.width, h);
        }
        if (old != null) {
          SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
        }
        _presentingAsyncStrip = true;
        _onCaptureReady?.call();
      }),
    );
  }

  Future<ui.Image?> _rasterizeMaskedStripAsync({
    required ui.Scene scene,
    required int imgW,
    required int imgH,
    required double maskH,
    required double scaledSigma,
    required Color veilColor,
  }) async {
    final ui.Image rawStrip;
    try {
      rawStrip = await scene.toImage(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
    }

    if (_disposed) {
      rawStrip.dispose();
      return null;
    }

    final tinyRect = Rect.fromLTWH(0, 0, imgW.toDouble(), imgH.toDouble());
    final compRec = ui.PictureRecorder();
    Canvas(compRec)
      ..saveLayer(tinyRect, Paint())
      ..drawRect(tinyRect, Paint()..color = veilColor)
      ..drawImage(
        rawStrip,
        Offset.zero,
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: scaledSigma,
            sigmaY: scaledSigma,
            tileMode: ui.TileMode.clamp,
          ),
      )
      ..drawRect(
        tinyRect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, maskH),
            _maskColors,
            _maskStops,
          ),
      )
      ..restore();
    final ui.Picture compPic = compRec.endRecording();

    try {
      return await compPic.toImage(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      compPic.dispose();
      rawStrip.dispose();
    }
  }

  void _rebuildOverlayPicture(double width, double height) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Rect.fromLTWH(0, 0, width, height);

    final ui.Image? strip = _cachedMaskedStrip;
    if (!_disableBlur && strip != null) {
      final double srcH = _cachedVisibleSrcHeight.clamp(
        1.0,
        strip.height.toDouble(),
      );
      canvas.drawImageRect(
        strip,
        Rect.fromLTWH(0, 0, strip.width.toDouble(), srcH),
        rect,
        Paint()..filterQuality = FilterQuality.low,
      );
    }

    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [
            _veilColor.withValues(
              alpha: _disableBlur ? 0.96 : (_dark ? 0.54 : 0.50),
            ),
            _veilColor.withValues(
              alpha: _disableBlur ? 0.88 : (_dark ? 0.34 : 0.30),
            ),
            _veilColor.withValues(
              alpha: _disableBlur ? 0.62 : (_dark ? 0.14 : 0.12),
            ),
            _veilColor.withValues(alpha: _disableBlur ? 0.28 : 0.03),
            _veilColor.withValues(alpha: 0.0),
          ],
          const [0.0, 0.38, 0.64, 0.84, 1.0],
        ),
    );

    final ui.Picture next = recorder.endRecording();
    _lastPicture?.dispose();
    _lastPicture = next;
  }
}
