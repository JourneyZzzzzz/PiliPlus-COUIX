import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Wraps a scrolling feed and composites a true progressive optical defocus
/// blur over its top [blurHeight] strip.
///
/// Works identically on both Android Skia (`EnableImpeller = false`) and
/// Impeller without multi-strip banding or hard bottom edges:
/// - The live feed still renders normally through Flutter's retained layer tree.
/// - Only the compact top `[0 .. blurHeight]` slice is rasterized at half DPR
///   (so cards below [blurHeight] can never bleed upward at scroll == 0).
/// - Two `BlendMode.dstIn` gradient-masked Gaussian blur passes (`sigma 4.5`
///   and `sigma 14.0`) plus a matching surface mist gradient fade seamlessly to
///   exact zero right at `y = blurHeight`.
class TopDefocusBlur extends SingleChildRenderObjectWidget {
  const TopDefocusBlur({
    super.key,
    required this.blurHeight,
    required super.child,
  });

  final double blurHeight;

  @override
  RenderObject createRenderObject(BuildContext context) {
    final dark = ColorScheme.of(context).brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    return _RenderTopDefocusBlur(
      blurHeight: blurHeight,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      dark: dark,
      disableBlur: reduced,
      isTablet: isTablet,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderTopDefocusBlur renderObject,
  ) {
    renderObject
      ..blurHeight = blurHeight
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..dark = ColorScheme.of(context).brightness == Brightness.dark
      ..disableBlur = MediaQuery.disableAnimationsOf(context)
      ..isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  }
}

class _RenderTopDefocusBlur extends RenderProxyBox {
  _RenderTopDefocusBlur({
    required double blurHeight,
    required double devicePixelRatio,
    required bool dark,
    required bool disableBlur,
    required bool isTablet,
  }) : _blurHeight = blurHeight,
       _devicePixelRatio = devicePixelRatio,
       _dark = dark,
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
    required covariant _TopDefocusLayer? oldLayer,
  }) {
    final layer = oldLayer ?? _TopDefocusLayer();
    layer
      ..size = size
      ..blurHeight = _blurHeight
      ..devicePixelRatio = _devicePixelRatio
      ..dark = _dark
      ..disableBlur = _disableBlur
      ..isTablet = _isTablet;
    return layer;
  }
}

class _TopDefocusLayer extends OffsetLayer {
  static final _nearBlur = ui.ImageFilter.blur(
    sigmaX: 4.5,
    sigmaY: 4.5,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurPhone = ui.ImageFilter.blur(
    sigmaX: 14.0,
    sigmaY: 14.0,
    tileMode: ui.TileMode.clamp,
  );
  static final _farBlurTablet = ui.ImageFilter.blur(
    sigmaX: 9.0,
    sigmaY: 9.0,
    tileMode: ui.TileMode.clamp,
  );

  static const _nearMaskColors = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xCCFFFFFF),
    Color(0x52FFFFFF),
    Color(0x00FFFFFF),
  ];
  static const _nearMaskStops = <double>[0.0, 0.50, 0.72, 0.88, 1.0];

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

  double _blurHeight = 0;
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
    // 1. Render the live scrolling feed at native 120Hz speed.
    addChildrenToScene(builder);

    final double h = _blurHeight.clamp(0.0, _size.height);
    if (h > 1.0 && _size.width > 1.0) {
      ui.Image? stripImage;
      if (!_disableBlur) {
        final double sampleRatio = (_devicePixelRatio * 0.5).clamp(0.75, 1.5);
        final int imgW = (_size.width * sampleRatio).ceil();
        final int imgH = (h * sampleRatio).ceil();
        if (imgW > 0 && imgH > 0) {
          final snapBuilder = ui.SceneBuilder();
          final scale = Matrix4.diagonal3Values(sampleRatio, sampleRatio, 1.0);
          snapBuilder.pushTransform(scale.storage);
          // Reuses retained child layers already built in step 1.
          addChildrenToScene(snapBuilder);
          snapBuilder.pop();
          final scene = snapBuilder.build();
          try {
            stripImage = scene.toImageSync(imgW, imgH);
          } finally {
            scene.dispose();
          }
        }
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      try {
        _paintDefocusOverlay(canvas, stripImage, _size.width, h);
      } finally {
        stripImage?.dispose();
      }
      final picture = recorder.endRecording();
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

      // Stage 1: gentle near-focus blur that fades seamlessly to 0 at y = height.
      canvas.saveLayer(rect, Paint());
      canvas.drawImageRect(
        stripImage,
        srcRect,
        rect,
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = _nearBlur,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, height),
            _nearMaskColors,
            _nearMaskStops,
          ),
      );
      canvas.restore();

      // Stage 2: deeper optical defocus smoothly blended over the upper header.
      canvas.saveLayer(rect, Paint());
      canvas.drawImageRect(
        stripImage,
        srcRect,
        rect,
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = _isTablet ? _farBlurTablet : _farBlurPhone,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, height),
            _farMaskColors,
            _farMaskStops,
          ),
      );
      canvas.restore();
    }

    // Stage 3: subtle surface mist veil fading cleanly to transparent at y = height.
    final tint = _dark ? const Color(0xff0C0C0E) : const Color(0xffF6F7F9);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [
            tint.withValues(alpha: _disableBlur ? .98 : (_dark ? .78 : .76)),
            tint.withValues(alpha: _disableBlur ? .90 : (_dark ? .56 : .52)),
            tint.withValues(alpha: _disableBlur ? .54 : (_dark ? .24 : .20)),
            tint.withValues(alpha: _disableBlur ? .16 : (_dark ? .06 : .05)),
            tint.withValues(alpha: 0),
          ],
          const [0.0, 0.36, 0.66, 0.86, 1.0],
        ),
    );
  }
}

class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.capsule = false,
    this.borderRadius = 32,
    this.refract = false,
  });

  final Widget child;
  final bool capsule;
  final double borderRadius;
  final bool refract;

  @override
  Widget build(BuildContext context) {
    final dark = ColorScheme.of(context).brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final capsuleTint = dark ? const Color(0xff1A1A20) : Colors.white;
    if (!capsule) {
      return child;
    }
    final disableCapsuleBlur = reduced || isTablet;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: disableCapsuleBlur
                    ? _capsuleSurface(capsuleTint, dark, solid: true)
                    : BackdropFilter(
                        filter: _capsuleBlur,
                        child: _capsuleSurface(capsuleTint, dark, solid: false),
                      ),
              ),
            ),
            child,
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CapsuleHighlight(dark, borderRadius),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _capsuleSurface(Color tint, bool dark, {required bool solid}) {
    final boost = solid ? .24 : 0.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: ((dark ? .68 : .74) + boost).clamp(0.0, 1.0)),
            tint.withValues(alpha: ((dark ? .50 : .56) + boost).clamp(0.0, 1.0)),
            tint.withValues(alpha: ((dark ? .62 : .68) + boost).clamp(0.0, 1.0)),
          ],
        ),
      ),
    );
  }

  static final _capsuleBlur = ui.ImageFilter.blur(
    sigmaX: 10,
    sigmaY: 10,
    tileMode: ui.TileMode.clamp,
  );
}

class _CapsuleHighlight extends CustomPainter {
  const _CapsuleHighlight(this.dark, this.radius);
  final bool dark;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(.5);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .45, 1],
        colors: [
          Colors.white.withValues(alpha: dark ? .46 : .92),
          Colors.white.withValues(alpha: dark ? .08 : .18),
          Colors.white.withValues(alpha: dark ? .26 : .68),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, rimPaint);

    if (!dark) {
      final outerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5
        ..color = Colors.black.withValues(alpha: .06);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
        outerPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CapsuleHighlight old) =>
      old.dark != dark || old.radius != radius;
}
