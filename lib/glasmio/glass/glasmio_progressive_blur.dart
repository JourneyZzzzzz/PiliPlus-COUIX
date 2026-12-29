import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_backdrop.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Zero-lag, zero-banding top-edge feathered veil for scrolling pages beneath
/// floating Glasmio header bars on Skia (`EnableImpeller=false`).
///
/// Draws a single cached smooth cubic-eased linear gradient picture over the
/// status bar and upper header zone with zero `BackdropFilter` `saveLayer`
/// resolves and zero `toImage`/`toImageSync` readbacks — keeping 120Hz
/// scrolling completely lockstep while skipping the veil during ancestor
/// [GlasmioBackdropSource] captures so floating Liquid Glass pills refract the
/// vivid underlying content cleanly.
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
      dark: glasmio.isDark,
      veilColor: backgroundColor ?? glasmio.groupedBackground,
      disableBlur: MediaQuery.disableAnimationsOf(context),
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
      ..dark = glasmio.isDark
      ..veilColor = backgroundColor ?? glasmio.groupedBackground
      ..disableBlur = MediaQuery.disableAnimationsOf(context);
  }
}

class _RenderGlasmioProgressiveTopBlur extends RenderProxyBox {
  _RenderGlasmioProgressiveTopBlur({
    required double blurHeight,
    required bool dark,
    required Color veilColor,
    required bool disableBlur,
  }) : _blurHeight = blurHeight,
       _dark = dark,
       _veilColor = veilColor,
       _disableBlur = disableBlur;

  double _blurHeight;
  set blurHeight(double value) {
    if (_blurHeight == value) return;
    _blurHeight = value;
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
      ..dark = _dark
      ..veilColor = _veilColor
      ..disableBlur = _disableBlur;
    return nextLayer;
  }
}

class _GlasmioProgressiveTopBlurLayer extends OffsetLayer {
  static const List<double> _veilStops = <double>[
    0.0,
    0.26,
    0.46,
    0.64,
    0.78,
    0.90,
    1.0,
  ];

  ui.Picture? _veilPicture;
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

  @override
  void dispose() {
    _veilPicture?.dispose();
    _veilPicture = null;
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    // During ancestor GlasmioBackdropSource snapshots, pass straight through
    // so floating glass pills refract the vivid underlying feed cleanly.
    if (GlasmioBackdropCaptureGuard.isCapturing) {
      builder.pushOffset(offset.dx, offset.dy);
      addChildrenToScene(builder);
      builder.pop();
      return;
    }

    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    addChildrenToScene(builder);

    final double h = _blurHeight.clamp(0.0, _size.height);
    if (h > 1.0 && _size.width > 1.0) {
      if (_paramsDirty || _veilPicture == null) {
        _rebuildVeilPicture(_size.width, h);
        _paramsDirty = false;
      }
      if (_veilPicture != null) {
        builder.addPicture(Offset.zero, _veilPicture!);
      }
    }

    builder.pop();
  }

  void _rebuildVeilPicture(double width, double height) {
    final recorder = ui.PictureRecorder();
    final rect = Rect.fromLTWH(0.0, 0.0, width, height);
    final List<double> alphas = _disableBlur
        ? const <double>[0.98, 0.94, 0.80, 0.56, 0.30, 0.10, 0.0]
        : (_dark
              ? const <double>[0.95, 0.88, 0.72, 0.44, 0.19, 0.05, 0.0]
              : const <double>[0.94, 0.87, 0.70, 0.42, 0.18, 0.05, 0.0]);
    Canvas(recorder).drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0.0, height),
          <Color>[
            for (final double a in alphas) _veilColor.withValues(alpha: a),
          ],
          _veilStops,
        ),
    );
    final ui.Picture next = recorder.endRecording();
    _veilPicture?.dispose();
    _veilPicture = next;
  }
}
