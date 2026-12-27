import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart'
    show MatrixUtils, OffsetLayer, RenderBox, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Re-entrancy guard tracking active offscreen backdrop snapshots so child
/// compositing effects (such as [GlasmioProgressiveTopBlur]) never recursively
/// re-rasterize themselves during sibling or ancestor glass captures.
abstract final class GlasmioBackdropCaptureGuard {
  static int _depth = 0;

  static bool get isCapturing => _depth > 0;

  static void enter() => _depth++;

  static void exit() {
    if (_depth > 0) _depth--;
  }
}

/// Loads and caches the shared Glasmio GLSL fragment programs once app-wide.
class GlasmioShaderRegistry {
  GlasmioShaderRegistry._();

  static const String _barAsset = 'shaders/liquid_glass_bar.frag';
  static const String _lensAsset = 'shaders/liquid_glass_lens.frag';

  static ui.FragmentProgram? _barProgram;
  static ui.FragmentProgram? _lensProgram;
  static bool _loading = false;

  static final ValueNotifier<int> readyVersion = ValueNotifier<int>(0);

  static ui.FragmentProgram? get barProgram => _barProgram;
  static ui.FragmentProgram? get lensProgram => _lensProgram;
  static bool get isReady => _barProgram != null && _lensProgram != null;

  static void ensureLoaded() {
    if (_loading || isReady) return;
    _loading = true;
    unawaited(_loadInternal());
  }

  static Future<void> _loadInternal() async {
    try {
      final results = await Future.wait<ui.FragmentProgram>([
        ui.FragmentProgram.fromAsset(_barAsset),
        ui.FragmentProgram.fromAsset(_lensAsset),
      ]);
      _barProgram = results[0];
      _lensProgram = results[1];
      readyVersion.value++;
    } catch (_) {
      // Gracefully retain fallback frosted rendering if shader asset fails.
    } finally {
      _loading = false;
    }
  }
}

/// Paired main-optical + blur-fill backdrop textures captured from one scene
/// snapshot, plus the exact logical extent covered by their integer pixel size.
class GlasmioDualBackdropImages {
  const GlasmioDualBackdropImages({
    required this.mainBlur,
    required this.fillBlur,
    required this.capturedLogicalSize,
    required this.sharedFillImage,
  });

  final ui.Image mainBlur;
  final ui.Image fillBlur;
  final Size capturedLogicalSize;
  final bool sharedFillImage;

  void dispose() {
    mainBlur.dispose();
    if (!sharedFillImage) {
      fillBlur.dispose();
    }
  }
}

/// Coordinates a recorded backdrop source ([GlasmioBackdropSource]) with
/// descendant foreground glass surfaces ([GlasmioSurface]).
class GlasmioBackdropController {
  _RenderGlasmioBackdropSource? _sourceRenderObject;
  _GlasmioBackdropSourceLayer? _sourceLayer;

  void _attach(
    _RenderGlasmioBackdropSource renderObject,
    _GlasmioBackdropSourceLayer layer,
  ) {
    _sourceRenderObject = renderObject;
    _sourceLayer = layer;
  }

  void _detach(_RenderGlasmioBackdropSource renderObject) {
    if (identical(_sourceRenderObject, renderObject)) {
      _sourceRenderObject = null;
      _sourceLayer = null;
    }
  }

  int get contentRevision => _sourceLayer?.contentRevision ?? -1;

  bool get isAvailable {
    final ro = _sourceRenderObject;
    final layer = _sourceLayer;
    return ro != null &&
        layer != null &&
        ro.attached &&
        ro.hasSize &&
        layer.attached &&
        layer.hasContent;
  }

  Rect? rectInBackdrop(RenderBox consumer, Size localSize) {
    final source = _sourceRenderObject;
    if (source == null ||
        !source.attached ||
        !source.hasSize ||
        !consumer.attached ||
        !consumer.hasSize) {
      return null;
    }
    try {
      final transform = consumer.getTransformTo(source);
      return MatrixUtils.transformRect(transform, Offset.zero & localSize);
    } catch (_) {
      return null;
    }
  }

  Size get backdropSize => _sourceRenderObject?.size ?? Size.zero;

  GlasmioDualBackdropImages? captureDualBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
  }) {
    final layer = _sourceLayer;
    if (layer == null || !layer.attached || !layer.hasContent) return null;
    return layer.captureDualBackdrop(
      logicalRect: logicalRect,
      sampleScale: sampleScale,
      mainBlurSigmaLogical: mainBlurSigmaLogical,
      fillBlurSigmaLogical: fillBlurSigmaLogical,
      surfaceColor: surfaceColor,
    );
  }

  ui.Image? captureRawBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required Color surfaceColor,
  }) {
    final layer = _sourceLayer;
    if (layer == null || !layer.attached || !layer.hasContent) return null;
    return layer.captureRawBackdrop(
      logicalRect: logicalRect,
      sampleScale: sampleScale,
      surfaceColor: surfaceColor,
    );
  }
}

/// Provides a [GlasmioBackdropController] to descendant glass surfaces
/// (mirrors Glasmio's `LocalGlassBackdrop`).
class GlasmioBackdropScope extends InheritedWidget {
  const GlasmioBackdropScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final GlasmioBackdropController? controller;

  static GlasmioBackdropController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlasmioBackdropScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(GlasmioBackdropScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Explicit two-slot host from docs/backdrop.md:
/// - [sampledContent] records page/background content (never sees [_controller]).
/// - [overlayContent] draws glass surfaces above that recorded source.
class GlasmioBackdropHost extends StatefulWidget {
  const GlasmioBackdropHost({
    super.key,
    required this.sampledContent,
    required this.overlayContent,
  });

  final Widget sampledContent;
  final Widget overlayContent;

  @override
  State<GlasmioBackdropHost> createState() => _GlasmioBackdropHostState();
}

class _GlasmioBackdropHostState extends State<GlasmioBackdropHost> {
  final _controller = GlasmioBackdropController();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GlasmioBackdropSource(
          controller: _controller,
          child: widget.sampledContent,
        ),
        GlasmioBackdropScope(
          controller: _controller,
          child: widget.overlayContent,
        ),
      ],
    );
  }
}

/// Marks a subtree as the live recorded backdrop source for sibling/overlay
/// glass surfaces. Automatically shadows any ancestor [GlasmioBackdropScope]
/// to `null` inside its subtree so descendant glass surfaces can never
/// recursively capture their own enclosing source layer.
class GlasmioBackdropSource extends StatelessWidget {
  const GlasmioBackdropSource({
    super.key,
    required this.controller,
    required this.child,
  });

  final GlasmioBackdropController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _GlasmioBackdropSourceObject(
      controller: controller,
      child: GlasmioBackdropScope(
        controller: null,
        child: child,
      ),
    );
  }
}

class _GlasmioBackdropSourceObject extends SingleChildRenderObjectWidget {
  const _GlasmioBackdropSourceObject({
    required this.controller,
    required super.child,
  });

  final GlasmioBackdropController controller;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGlasmioBackdropSource(controller: controller);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioBackdropSource renderObject,
  ) {
    renderObject.controller = controller;
  }
}

class _RenderGlasmioBackdropSource extends RenderProxyBox {
  _RenderGlasmioBackdropSource({required GlasmioBackdropController controller})
    : _controller = controller;

  GlasmioBackdropController _controller;
  set controller(GlasmioBackdropController value) {
    if (identical(_controller, value)) return;
    _controller._detach(this);
    _controller = value;
    final currentLayer = layer;
    if (attached && currentLayer is _GlasmioBackdropSourceLayer) {
      _controller._attach(this, currentLayer);
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioBackdropSourceLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioBackdropSourceLayer();
    _controller._attach(this, nextLayer);
    return nextLayer;
  }

  @override
  void detach() {
    _controller._detach(this);
    super.detach();
  }
}

class _GlasmioBackdropSourceLayer extends OffsetLayer {
  int _contentRevision = 0;
  int get contentRevision => _contentRevision;
  bool _isCapturing = false;

  bool get hasContent => firstChild != null;

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
    _contentRevision++;
  }

  GlasmioDualBackdropImages? captureDualBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
  }) {
    if (_isCapturing ||
        firstChild == null ||
        logicalRect.width <= 1.0 ||
        logicalRect.height <= 1.0) {
      return null;
    }
    _isCapturing = true;
    GlasmioBackdropCaptureGuard.enter();
    try {
      return _captureDualBackdropInner(
        logicalRect: logicalRect,
        sampleScale: sampleScale,
        mainBlurSigmaLogical: mainBlurSigmaLogical,
        fillBlurSigmaLogical: fillBlurSigmaLogical,
        surfaceColor: surfaceColor,
      );
    } finally {
      GlasmioBackdropCaptureGuard.exit();
      _isCapturing = false;
    }
  }

  GlasmioDualBackdropImages? _captureDualBackdropInner({
    required Rect logicalRect,
    required double sampleScale,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
  }) {

    final int imgW = (logicalRect.width * sampleScale).ceil().clamp(1, 2048);
    final int imgH = (logicalRect.height * sampleScale).ceil().clamp(1, 2048);
    final Size capturedLogicalSize = Size(
      imgW / sampleScale,
      imgH / sampleScale,
    );

    final snapBuilder = ui.SceneBuilder();
    final transform = Float64List(16)
      ..[0] = sampleScale
      ..[5] = sampleScale
      ..[10] = 1.0
      ..[12] = -logicalRect.left * sampleScale
      ..[13] = -logicalRect.top * sampleScale
      ..[15] = 1.0;

    snapBuilder.pushTransform(transform);
    addChildrenToScene(snapBuilder);
    snapBuilder.pop();

    final ui.Scene scene = snapBuilder.build();
    ui.Image? rawImage;
    try {
      rawImage = scene.toImageSync(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
    }

    final bounds = Rect.fromLTWH(0, 0, imgW.toDouble(), imgH.toDouble());
    final double mainSigma = (mainBlurSigmaLogical * sampleScale).clamp(
      0.0,
      40.0,
    );
    final double fillSigma = (fillBlurSigmaLogical * sampleScale).clamp(
      0.0,
      56.0,
    );

    ui.Image? mainImage;
    ui.Image? fillImage;
    try {
      final mainRec = ui.PictureRecorder();
      final mainPaint = Paint()..filterQuality = FilterQuality.medium;
      if (mainSigma >= 0.35) {
        mainPaint.imageFilter = ui.ImageFilter.blur(
          sigmaX: mainSigma,
          sigmaY: mainSigma,
          tileMode: ui.TileMode.clamp,
        );
      }
      Canvas(mainRec)
        ..drawRect(bounds, Paint()..color = surfaceColor)
        ..drawImage(rawImage, Offset.zero, mainPaint);
      final ui.Picture mainPic = mainRec.endRecording();
      try {
        mainImage = mainPic.toImageSync(imgW, imgH);
      } finally {
        mainPic.dispose();
      }

      if (fillSigma < 0.35) {
        return GlasmioDualBackdropImages(
          mainBlur: mainImage,
          fillBlur: mainImage,
          capturedLogicalSize: capturedLogicalSize,
          sharedFillImage: true,
        );
      }

      // Wide ambient fill blur (8-10pt) carries only low-frequency color;
      // rasterize at half linear resolution (4x fewer pixels) for free speed.
      final int fillW = (imgW * 0.5).ceil().clamp(1, 512);
      final int fillH = (imgH * 0.5).ceil().clamp(1, 512);
      final double fillHalfSigma = (fillSigma * 0.5).clamp(0.35, 28.0);
      final fillBounds = Rect.fromLTWH(0, 0, fillW.toDouble(), fillH.toDouble());
      final fillRec = ui.PictureRecorder();
      Canvas(fillRec)
        ..drawRect(fillBounds, Paint()..color = surfaceColor)
        ..drawImageRect(
          rawImage,
          bounds,
          fillBounds,
          Paint()
            ..filterQuality = FilterQuality.low
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: fillHalfSigma,
              sigmaY: fillHalfSigma,
              tileMode: ui.TileMode.clamp,
            ),
        );
      final ui.Picture fillPic = fillRec.endRecording();
      try {
        fillImage = fillPic.toImageSync(fillW, fillH);
      } finally {
        fillPic.dispose();
      }

      return GlasmioDualBackdropImages(
        mainBlur: mainImage,
        fillBlur: fillImage,
        capturedLogicalSize: capturedLogicalSize,
        sharedFillImage: false,
      );
    } catch (_) {
      mainImage?.dispose();
      fillImage?.dispose();
      return null;
    } finally {
      rawImage.dispose();
    }
  }

  ui.Image? captureRawBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required Color surfaceColor,
  }) {
    if (_isCapturing ||
        firstChild == null ||
        logicalRect.width <= 1.0 ||
        logicalRect.height <= 1.0) {
      return null;
    }
    _isCapturing = true;
    GlasmioBackdropCaptureGuard.enter();
    try {
      return _captureRawBackdropInner(
        logicalRect: logicalRect,
        sampleScale: sampleScale,
        surfaceColor: surfaceColor,
      );
    } finally {
      GlasmioBackdropCaptureGuard.exit();
      _isCapturing = false;
    }
  }

  ui.Image? _captureRawBackdropInner({
    required Rect logicalRect,
    required double sampleScale,
    required Color surfaceColor,
  }) {

    final int imgW = (logicalRect.width * sampleScale).ceil().clamp(1, 2048);
    final int imgH = (logicalRect.height * sampleScale).ceil().clamp(1, 2048);

    final snapBuilder = ui.SceneBuilder();
    final transform = Float64List(16)
      ..[0] = sampleScale
      ..[5] = sampleScale
      ..[10] = 1.0
      ..[12] = -logicalRect.left * sampleScale
      ..[13] = -logicalRect.top * sampleScale
      ..[15] = 1.0;

    snapBuilder.pushTransform(transform);
    addChildrenToScene(snapBuilder);
    snapBuilder.pop();

    final ui.Scene scene = snapBuilder.build();
    ui.Image? rawImage;
    try {
      rawImage = scene.toImageSync(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
    }

    final bounds = Rect.fromLTWH(0, 0, imgW.toDouble(), imgH.toDouble());
    try {
      final rec = ui.PictureRecorder();
      Canvas(rec)
        ..drawRect(bounds, Paint()..color = surfaceColor)
        ..drawImage(rawImage, Offset.zero, Paint());
      final ui.Picture pic = rec.endRecording();
      try {
        return pic.toImageSync(imgW, imgH);
      } finally {
        pic.dispose();
      }
    } catch (_) {
      return null;
    } finally {
      rawImage.dispose();
    }
  }
}

/// Space a scrolling page reserves at its start for an overlaid glass header.
class GlasmioHeaderInset extends InheritedWidget {
  const GlasmioHeaderInset({
    super.key,
    required this.height,
    required super.child,
  });

  final double height;

  static double of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<GlasmioHeaderInset>()
            ?.height ??
        0.0;
  }

  @override
  bool updateShouldNotify(GlasmioHeaderInset oldWidget) =>
      height != oldWidget.height;
}
