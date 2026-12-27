import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_backdrop.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Skia-native progressive top-edge optical defocus blur for scrolling pages
/// beneath floating Glasmio header bars (mirrors Glasmio's ProgressiveBackdropBlur).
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
  static final _blurPhone = ui.ImageFilter.blur(
    sigmaX: 11.0,
    sigmaY: 11.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _blurTablet = ui.ImageFilter.blur(
    sigmaX: 9.0,
    sigmaY: 9.0,
    tileMode: ui.TileMode.clamp,
  );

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

  // Refresh blurred top strip at 60Hz max during 120Hz scrolling so scroll
  // pipelines stay locked to display refresh without redundant GPU stalls.
  static const int _kMinCaptureIntervalUs = 16000;

  ui.Picture? _lastPicture;
  int _lastCaptureUs = 0;
  bool _paramsDirty = true;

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
    _lastPicture?.dispose();
    _lastPicture = null;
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
      final int nowUs = DateTime.now().microsecondsSinceEpoch;
      if (!_paramsDirty &&
          _lastPicture != null &&
          (nowUs - _lastCaptureUs) < _kMinCaptureIntervalUs) {
        builder.addPicture(Offset.zero, _lastPicture!);
        builder.pop();
        return;
      }

      final double captureH = (h + 18.0).clamp(h, _size.height);
      ui.Image? rawStrip;
      if (!_disableBlur && firstChild != null) {
        // Optical defocus carries only low-frequency color; cap texture width
        // to <= 480px (~12x fewer pixels than 1714px on 3K tablets) with a
        // single toImageSync pass.
        final double maxRatioByWidth = 480.0 / math.max(_size.width, 1.0);
        final double sampleRatio = math.min(
          (_devicePixelRatio * 0.30).clamp(0.35, 0.75),
          maxRatioByWidth.clamp(0.20, 0.75),
        );
        final int imgW = (_size.width * sampleRatio).ceil().clamp(1, 480);
        final int imgH = (captureH * sampleRatio).ceil().clamp(1, 96);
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
        try {
          rawStrip = scene.toImageSync(imgW, imgH);
        } catch (_) {
          rawStrip = null;
        } finally {
          scene.dispose();
        }
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      try {
        _paintDefocusOverlay(canvas, rawStrip, _size.width, h, captureH);
      } finally {
        rawStrip?.dispose();
      }
      final ui.Picture picture = recorder.endRecording();
      _lastPicture?.dispose();
      _lastPicture = picture;
      _lastCaptureUs = nowUs;
      _paramsDirty = false;
      builder.addPicture(Offset.zero, picture);
    }

    builder.pop();
  }

  void _paintDefocusOverlay(
    Canvas canvas,
    ui.Image? stripImage,
    double width,
    double height,
    double captureHeight,
  ) {
    final rect = Rect.fromLTWH(0, 0, width, height);
    final captureRect = Rect.fromLTWH(0, 0, width, captureHeight);

    if (stripImage != null) {
      final srcRect = Rect.fromLTWH(
        0,
        0,
        stripImage.width.toDouble(),
        stripImage.height.toDouble(),
      );

      // Single saveLayer pass: opaque page veil + blurred strip + smooth
      // vertical fade-out mask (eliminates second toImageSync & second pass).
      canvas
        ..saveLayer(rect, Paint())
        ..drawRect(rect, Paint()..color = _veilColor)
        ..drawImageRect(
          stripImage,
          srcRect,
          captureRect,
          Paint()
            ..filterQuality = FilterQuality.low
            ..imageFilter = _isTablet ? _blurTablet : _blurPhone,
        )
        ..drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(0, height),
              _maskColors,
              _maskStops,
            ),
        )
        ..restore();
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
  }
}
