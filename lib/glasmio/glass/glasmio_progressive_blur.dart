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
    return _RenderGlasmioProgressiveEdgeBlur(
      blurHeight: blurHeight,
      dark: glasmio.isDark,
      veilColor: backgroundColor ?? glasmio.groupedBackground,
      disableBlur: MediaQuery.disableAnimationsOf(context),
      fromBottom: false,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioProgressiveEdgeBlur renderObject,
  ) {
    final glasmio = GlasmioColors.of(context);
    renderObject
      ..blurHeight = blurHeight
      ..dark = glasmio.isDark
      ..veilColor = backgroundColor ?? glasmio.groupedBackground
      ..disableBlur = MediaQuery.disableAnimationsOf(context)
      ..fromBottom = false;
  }
}

/// Zero-lag Apple HIG bottom `scrollEdgeEffect` feathered veil beneath a
/// floating bottom Liquid Glass tab bar on Skia (`EnableImpeller=false`).
///
/// Softens high-contrast scrolling cards and thumbnail text right around the
/// bottom floating chrome while skipping itself during ancestor
/// [GlasmioBackdropSource] captures so the glass pill refracts live colors.
class GlasmioProgressiveBottomBlur extends SingleChildRenderObjectWidget {
  const GlasmioProgressiveBottomBlur({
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
    return _RenderGlasmioProgressiveEdgeBlur(
      blurHeight: blurHeight,
      dark: glasmio.isDark,
      veilColor: backgroundColor ?? glasmio.systemBackground,
      disableBlur: MediaQuery.disableAnimationsOf(context),
      fromBottom: true,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioProgressiveEdgeBlur renderObject,
  ) {
    final glasmio = GlasmioColors.of(context);
    renderObject
      ..blurHeight = blurHeight
      ..dark = glasmio.isDark
      ..veilColor = backgroundColor ?? glasmio.systemBackground
      ..disableBlur = MediaQuery.disableAnimationsOf(context)
      ..fromBottom = true;
  }
}

class _RenderGlasmioProgressiveEdgeBlur extends RenderProxyBox {
  _RenderGlasmioProgressiveEdgeBlur({
    required double blurHeight,
    required bool dark,
    required Color veilColor,
    required bool disableBlur,
    required bool fromBottom,
  }) : _blurHeight = blurHeight,
       _dark = dark,
       _veilColor = veilColor,
       _disableBlur = disableBlur,
       _fromBottom = fromBottom;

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

  bool _fromBottom;
  set fromBottom(bool value) {
    if (_fromBottom == value) return;
    _fromBottom = value;
    markNeedsCompositedLayerUpdate();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioProgressiveEdgeBlurLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioProgressiveEdgeBlurLayer();
    nextLayer
      ..size = size
      ..blurHeight = _blurHeight
      ..dark = _dark
      ..veilColor = _veilColor
      ..disableBlur = _disableBlur
      ..fromBottom = _fromBottom;
    return nextLayer;
  }
}

class _GlasmioProgressiveEdgeBlurLayer extends OffsetLayer {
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

  bool _fromBottom = false;
  set fromBottom(bool value) {
    if (_fromBottom == value) return;
    _fromBottom = value;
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
        final Offset veilOffset = _fromBottom
            ? Offset(0.0, _size.height - h)
            : Offset.zero;
        builder.addPicture(veilOffset, _veilPicture!);
      }
    }

    builder.pop();
  }

  void _rebuildVeilPicture(double width, double height) {
    final recorder = ui.PictureRecorder();
    final rect = Rect.fromLTWH(0.0, 0.0, width, height);
    final List<double> alphas = _fromBottom
        ? (_disableBlur
              ? const <double>[0.68, 0.56, 0.40, 0.22, 0.10, 0.03, 0.0]
              : (_dark
                    ? const <double>[0.56, 0.44, 0.30, 0.16, 0.06, 0.015, 0.0]
                    : const <double>[0.60, 0.48, 0.32, 0.17, 0.07, 0.02, 0.0]))
        : (_disableBlur
              ? const <double>[0.98, 0.94, 0.80, 0.56, 0.30, 0.10, 0.0]
              : (_dark
                    ? const <double>[0.95, 0.88, 0.72, 0.44, 0.19, 0.05, 0.0]
                    : const <double>[0.94, 0.87, 0.70, 0.42, 0.18, 0.05, 0.0]));
    final Offset start = _fromBottom ? Offset(0.0, height) : Offset.zero;
    final Offset end = _fromBottom ? Offset.zero : Offset(0.0, height);
    Canvas(recorder).drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          start,
          end,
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
