import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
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
  static final _nearBlur = ui.ImageFilter.blur(
    sigmaX: 5.0,
    sigmaY: 5.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurPhone = ui.ImageFilter.blur(
    sigmaX: 14.0,
    sigmaY: 14.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurTablet = ui.ImageFilter.blur(
    sigmaX: 10.0,
    sigmaY: 10.0,
    tileMode: ui.TileMode.clamp,
  );

  static const _nearMaskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xE0FFFFFF),
    Color(0x9EFFFFFF),
    Color(0x52FFFFFF),
    Color(0x1CFFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _nearMaskStops = <double>[0.0, 0.40, 0.56, 0.70, 0.82, 0.92, 1.0];

  static const _farMaskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xC2FFFFFF),
    Color(0x6EFFFFFF),
    Color(0x28FFFFFF),
    Color(0x08FFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _farMaskStops = <double>[0.0, 0.34, 0.48, 0.62, 0.76, 0.88, 1.0];

  ui.Picture? _lastPicture;

  Size _size = Size.zero;
  set size(Size value) {
    if (_size == value) return;
    _size = value;
    markNeedsAddToScene();
  }

  double _blurHeight = 0.0;
  set blurHeight(double value) {
    if (_blurHeight == value) return;
    _blurHeight = value;
    markNeedsAddToScene();
  }

  double _devicePixelRatio = 1.0;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsAddToScene();
  }

  bool _dark = false;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    markNeedsAddToScene();
  }

  Color _veilColor = const Color(0xFFF2F2F6);
  set veilColor(Color value) {
    if (_veilColor == value) return;
    _veilColor = value;
    markNeedsAddToScene();
  }

  bool _disableBlur = false;
  set disableBlur(bool value) {
    if (_disableBlur == value) return;
    _disableBlur = value;
    markNeedsAddToScene();
  }

  bool _isTablet = false;
  set isTablet(bool value) {
    if (_isTablet == value) return;
    _isTablet = value;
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

    final double h = _blurHeight.clamp(0.0, _size.height);
    if (h > 1.0 && _size.width > 1.0) {
      // Sample 24dp below h so Gaussian kernels never clamp at the blur tail edge.
      final double captureH = (h + 24.0).clamp(h, _size.height);
      ui.Image? stripImage;
      if (!_disableBlur && firstChild != null) {
        final double sampleRatio = (_devicePixelRatio * 0.5).clamp(0.75, 1.5);
        final int imgW = (_size.width * sampleRatio).ceil().clamp(1, 2048);
        final int imgH = (captureH * sampleRatio).ceil().clamp(1, 2048);
        final snapBuilder = ui.SceneBuilder();
        final scale = Float64List(16)
          ..[0] = sampleRatio
          ..[5] = sampleRatio
          ..[10] = 1.0
          ..[15] = 1.0;
        snapBuilder.pushTransform(scale);
        addChildrenToScene(snapBuilder);
        snapBuilder.pop();
        final ui.Scene scene = snapBuilder.build();
        ui.Image? rawStrip;
        try {
          rawStrip = scene.toImageSync(imgW, imgH);
        } catch (_) {
          rawStrip = null;
        } finally {
          scene.dispose();
        }
        // Composite over opaque page background BEFORE Gaussian blurring so
        // transparent scroll-view gaps become opaque; otherwise blurred text
        // has low alpha and sharp underlying text bleeds straight through.
        if (rawStrip != null) {
          final compRec = ui.PictureRecorder();
          Canvas(compRec)
            ..drawRect(
              Rect.fromLTWH(0, 0, imgW.toDouble(), imgH.toDouble()),
              Paint()..color = _veilColor,
            )
            ..drawImage(rawStrip, Offset.zero, Paint());
          final ui.Picture compPic = compRec.endRecording();
          try {
            stripImage = compPic.toImageSync(imgW, imgH);
          } catch (_) {
            stripImage = null;
          } finally {
            compPic.dispose();
            rawStrip.dispose();
          }
        }
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      try {
        _paintDefocusOverlay(canvas, stripImage, _size.width, h, captureH);
      } finally {
        stripImage?.dispose();
      }
      final ui.Picture picture = recorder.endRecording();
      _lastPicture?.dispose();
      _lastPicture = picture;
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

      canvas
        ..saveLayer(rect, Paint())
        ..drawImageRect(
          stripImage,
          srcRect,
          captureRect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..imageFilter = _nearBlur,
        )
        ..drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(0, height),
              _nearMaskColors,
              _nearMaskStops,
            ),
        )
        ..restore()
        ..saveLayer(rect, Paint())
        ..drawImageRect(
          stripImage,
          srcRect,
          captureRect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..imageFilter = _isTablet ? _farBlurTablet : _farBlurPhone,
        )
        ..drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(0, height),
              _farMaskColors,
              _farMaskStops,
            ),
        )
        ..restore();
    }

    // Subtle legibility veil (docs/components.md: progressive blur preserves
    // sampled colors so floating header glass orbs retain live color & optics).
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [
            _veilColor.withValues(alpha: _disableBlur ? 0.96 : (_dark ? 0.54 : 0.50)),
            _veilColor.withValues(alpha: _disableBlur ? 0.88 : (_dark ? 0.34 : 0.30)),
            _veilColor.withValues(alpha: _disableBlur ? 0.62 : (_dark ? 0.14 : 0.12)),
            _veilColor.withValues(alpha: _disableBlur ? 0.28 : 0.03),
            _veilColor.withValues(alpha: 0.0),
          ],
          const [0.0, 0.38, 0.64, 0.84, 1.0],
        ),
    );
  }
}
