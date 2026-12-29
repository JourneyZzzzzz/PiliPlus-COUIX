import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_backdrop.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Skia-native progressive top-edge optical defocus blur for scrolling pages
/// beneath floating Glasmio header bars.
///
/// Executes synchronously on the GPU raster thread via stacked clipped
/// `BackdropFilter` bands (`sigma_total = sqrt(sum(sigma_i^2))`) plus a cached
/// vertical veil gradient: zero `toImage`/`toImageSync` readbacks, zero frame
/// lag at 120Hz, zero stale ghosting/flashing, and tightly bounded blur reach.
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
      ..dark = glasmio.isDark
      ..veilColor = backgroundColor ?? glasmio.groupedBackground
      ..disableBlur = MediaQuery.disableAnimationsOf(context)
      ..isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  }
}

class _RenderGlasmioProgressiveTopBlur extends RenderProxyBox {
  _RenderGlasmioProgressiveTopBlur({
    required double blurHeight,
    required bool dark,
    required Color veilColor,
    required bool disableBlur,
    required bool isTablet,
  }) : _blurHeight = blurHeight,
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
      ..dark = _dark
      ..veilColor = _veilColor
      ..disableBlur = _disableBlur
      ..isTablet = _isTablet;
    return nextLayer;
  }
}

class _GlasmioProgressiveTopBlurLayer extends OffsetLayer {
  // Cumulative Gaussian bands ordered bottom-most (largest clip, gentlest blur)
  // to top-most (status bar, deepest optical defocus).
  // Phone cumulative sigma:  1.00 -> 1.97 -> 3.26 -> 5.01 dp
  // Tablet cumulative sigma: 0.90 -> 1.75 -> 2.89 -> 4.39 dp
  static const List<double> _bandFractions = <double>[0.86, 0.72, 0.58, 0.42];

  static final List<ui.ImageFilter> _phoneBandFilters = <ui.ImageFilter>[
    ui.ImageFilter.blur(sigmaX: 1.0, sigmaY: 1.0, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 1.7, sigmaY: 1.7, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 3.8, sigmaY: 3.8, tileMode: ui.TileMode.clamp),
  ];

  static final List<ui.ImageFilter> _tabletBandFilters = <ui.ImageFilter>[
    ui.ImageFilter.blur(sigmaX: 0.9, sigmaY: 0.9, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 2.3, sigmaY: 2.3, tileMode: ui.TileMode.clamp),
    ui.ImageFilter.blur(sigmaX: 3.3, sigmaY: 3.3, tileMode: ui.TileMode.clamp),
  ];

  final List<ui.ClipRectEngineLayer?> _clipLayers =
      List<ui.ClipRectEngineLayer?>.filled(_bandFractions.length, null);
  final List<ui.BackdropFilterEngineLayer?> _blurLayers =
      List<ui.BackdropFilterEngineLayer?>.filled(_bandFractions.length, null);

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
    if (value) {
      _clearBandLayers();
    }
    markNeedsAddToScene();
  }

  bool _isTablet = false;
  set isTablet(bool value) {
    if (_isTablet == value) return;
    _isTablet = value;
    _clearBandLayers();
    markNeedsAddToScene();
  }

  void _clearBandLayers() {
    for (int i = 0; i < _bandFractions.length; i++) {
      _clipLayers[i]?.dispose();
      _clipLayers[i] = null;
      _blurLayers[i]?.dispose();
      _blurLayers[i] = null;
    }
  }

  @override
  void dispose() {
    _clearBandLayers();
    _veilPicture?.dispose();
    _veilPicture = null;
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    // During ancestor GlasmioBackdropSource snapshots, pass straight through
    // without touching retained engineLayer handles or blurring glass samples.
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
      if (!_disableBlur) {
        final filters = _isTablet ? _tabletBandFilters : _phoneBandFilters;
        for (int i = 0; i < _bandFractions.length; i++) {
          final double bandH = h * _bandFractions[i];
          if (bandH <= 1.0) {
            _clipLayers[i]?.dispose();
            _clipLayers[i] = null;
            _blurLayers[i]?.dispose();
            _blurLayers[i] = null;
            continue;
          }
          final prevClip = _clipLayers[i];
          final nextClip = builder.pushClipRect(
            Rect.fromLTWH(0.0, 0.0, _size.width, bandH),
            clipBehavior: ui.Clip.hardEdge,
            oldLayer: prevClip,
          );
          if (!identical(prevClip, nextClip)) {
            prevClip?.dispose();
          }
          _clipLayers[i] = nextClip;

          final prevBlur = _blurLayers[i];
          final nextBlur = builder.pushBackdropFilter(
            filters[i],
            oldLayer: prevBlur,
          );
          if (!identical(prevBlur, nextBlur)) {
            prevBlur?.dispose();
          }
          _blurLayers[i] = nextBlur;
          builder.pop();
          builder.pop();
        }
      }

      if (_paramsDirty || _veilPicture == null) {
        _rebuildVeilPicture(_size.width, h);
        _paramsDirty = false;
      }
      if (_veilPicture != null) {
        builder.addPicture(Offset.zero, _veilPicture!);
      }
    } else {
      _clearBandLayers();
    }

    builder.pop();
  }

  void _rebuildVeilPicture(double width, double height) {
    final recorder = ui.PictureRecorder();
    final rect = Rect.fromLTWH(0.0, 0.0, width, height);
    Canvas(recorder).drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0.0, height),
          [
            _veilColor.withValues(
              alpha: _disableBlur ? 0.96 : (_dark ? 0.60 : 0.56),
            ),
            _veilColor.withValues(
              alpha: _disableBlur ? 0.88 : (_dark ? 0.40 : 0.38),
            ),
            _veilColor.withValues(
              alpha: _disableBlur ? 0.62 : (_dark ? 0.20 : 0.18),
            ),
            _veilColor.withValues(alpha: _disableBlur ? 0.28 : 0.04),
            _veilColor.withValues(alpha: 0.0),
          ],
          const [0.0, 0.36, 0.62, 0.84, 1.0],
        ),
    );
    final ui.Picture next = recorder.endRecording();
    _veilPicture?.dispose();
    _veilPicture = next;
  }
}
