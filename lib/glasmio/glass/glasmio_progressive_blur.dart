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
    required super.child,
  });

  final double blurHeight;

  @override
  RenderObject createRenderObject(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return _RenderGlasmioProgressiveTopBlur(
      blurHeight: blurHeight,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      dark: glasmio.isDark,
      veilColor: glasmio.groupedBackground,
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
      ..veilColor = glasmio.groupedBackground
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
    sigmaX: 4.0,
    sigmaY: 4.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurPhone = ui.ImageFilter.blur(
    sigmaX: 12.0,
    sigmaY: 12.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurTablet = ui.ImageFilter.blur(
    sigmaX: 8.0,
    sigmaY: 8.0,
    tileMode: ui.TileMode.clamp,
  );

  static const _nearMaskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xCCFFFFFF),
    Color(0x4DFFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _nearMaskStops = <double>[0.0, 0.48, 0.72, 0.88, 1.0];

  static const _farMaskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0x99FFFFFF),
    Color(0x24FFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _farMaskStops = <double>[0.0, 0.34, 0.58, 0.78, 0.94];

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
      ui.Image? stripImage;
      if (!_disableBlur && firstChild != null) {
        final double sampleRatio = (_devicePixelRatio * 0.5).clamp(0.75, 1.5);
        final int imgW = (_size.width * sampleRatio).ceil().clamp(1, 2048);
        final int imgH = (h * sampleRatio).ceil().clamp(1, 2048);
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
        try {
          stripImage = scene.toImageSync(imgW, imgH);
        } catch (_) {
          stripImage = null;
        } finally {
          scene.dispose();
        }
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      try {
        _paintDefocusOverlay(canvas, stripImage, _size.width, h);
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
  ) {
    final rect = Rect.fromLTWH(0, 0, width, height);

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
          rect,
          Paint()
            ..filterQuality = FilterQuality.low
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
          rect,
          Paint()
            ..filterQuality = FilterQuality.low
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

    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [
            _veilColor.withValues(alpha: _disableBlur ? 0.98 : (_dark ? 0.72 : 0.72)),
            _veilColor.withValues(alpha: _disableBlur ? 0.90 : (_dark ? 0.48 : 0.46)),
            _veilColor.withValues(alpha: _disableBlur ? 0.50 : (_dark ? 0.20 : 0.18)),
            _veilColor.withValues(alpha: _disableBlur ? 0.14 : 0.04),
            _veilColor.withValues(alpha: 0.0),
          ],
          const [0.0, 0.38, 0.68, 0.88, 1.0],
        ),
    );
  }
}
