import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/rendering.dart'
    show MatrixUtils, OffsetLayer, RenderBox, RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// Loads and caches the Glasmio-ported Flutter GLSL fragment programs once.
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
      // Gracefully keep fallback frosted rendering if shaders fail to load.
    } finally {
      _loading = false;
    }
  }
}

/// Coordinates a backdrop capture host ([GlassBackdropSource]) with one or more
/// foreground liquid glass surfaces (navigation bar, menus, sheets).
class GlassBackdropController {
  _RenderGlassBackdropSource? _sourceRenderObject;
  _GlassBackdropSourceLayer? _sourceLayer;

  void _attach(
    _RenderGlassBackdropSource renderObject,
    _GlassBackdropSourceLayer layer,
  ) {
    _sourceRenderObject = renderObject;
    _sourceLayer = layer;
  }

  void _detach(_RenderGlassBackdropSource renderObject) {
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

  /// Transforms [localSize] from [consumer] into backdrop-source logical space.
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

  /// Captures [logicalRect] from the backdrop subtree at [sampleScale] ONCE and
  /// produces both a crisp sharp image (for curved-rim refraction) and a
  /// lightly frosted image (for glass interior clarity) over opaque [surfaceColor].
  DualBackdropImages? captureDualBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required double blurSigmaLogical,
    required Color surfaceColor,
  }) {
    final layer = _sourceLayer;
    if (layer == null || !layer.attached || !layer.hasContent) return null;
    return layer.captureDualBackdrop(
      logicalRect: logicalRect,
      sampleScale: sampleScale,
      blurSigmaLogical: blurSigmaLogical,
      surfaceColor: surfaceColor,
    );
  }
}

/// Exposes a [GlassBackdropController] to descendant liquid glass surfaces.
class GlassBackdropScope extends InheritedWidget {
  const GlassBackdropScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final GlassBackdropController controller;

  static GlassBackdropController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlassBackdropScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(GlassBackdropScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Wraps the live background content (e.g. [MainLayout.body]) so foreground
/// Glasmio glass layers can sample compact blurred slices on the same frame.
class GlassBackdropSource extends SingleChildRenderObjectWidget {
  const GlassBackdropSource({
    super.key,
    required this.controller,
    required super.child,
  });

  final GlassBackdropController controller;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGlassBackdropSource(controller: controller);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlassBackdropSource renderObject,
  ) {
    renderObject.controller = controller;
  }
}

class _RenderGlassBackdropSource extends RenderProxyBox {
  _RenderGlassBackdropSource({required GlassBackdropController controller})
    : _controller = controller;

  GlassBackdropController _controller;
  set controller(GlassBackdropController value) {
    if (identical(_controller, value)) return;
    _controller._detach(this);
    _controller = value;
    final currentLayer = layer;
    if (attached && currentLayer is _GlassBackdropSourceLayer) {
      _controller._attach(this, currentLayer);
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlassBackdropSourceLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlassBackdropSourceLayer();
    _controller._attach(this, nextLayer);
    return nextLayer;
  }

  @override
  void detach() {
    _controller._detach(this);
    super.detach();
  }
}

/// Paired crisp + lightly frosted backdrop textures captured from a single
/// scene snapshot for Glasmio's variable-clarity refraction shader.
class DualBackdropImages {
  const DualBackdropImages({required this.sharp, required this.blurred});

  final ui.Image sharp;
  final ui.Image blurred;

  void dispose() {
    sharp.dispose();
    blurred.dispose();
  }
}

class _GlassBackdropSourceLayer extends OffsetLayer {
  int _contentRevision = 0;
  int get contentRevision => _contentRevision;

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

  DualBackdropImages? captureDualBackdrop({
    required Rect logicalRect,
    required double sampleScale,
    required double blurSigmaLogical,
    required Color surfaceColor,
  }) {
    if (firstChild == null ||
        logicalRect.width <= 1.0 ||
        logicalRect.height <= 1.0) {
      return null;
    }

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
    final double sigma = (blurSigmaLogical * sampleScale).clamp(0.5, 24.0);

    ui.Image? sharpImage;
    ui.Image? blurredImage;
    try {
      // Pass 1: crisp opaque backdrop for razor-sharp rim refraction & prism dispersion.
      final sharpRec = ui.PictureRecorder();
      Canvas(sharpRec)
        ..drawRect(bounds, Paint()..color = surfaceColor)
        ..drawImage(rawImage, Offset.zero, Paint());
      final ui.Picture sharpPic = sharpRec.endRecording();
      try {
        sharpImage = sharpPic.toImageSync(imgW, imgH);
      } finally {
        sharpPic.dispose();
      }

      // Pass 2: gentle 2.2dp frosted backdrop for legible glass interior.
      final blurRec = ui.PictureRecorder();
      Canvas(blurRec)
        ..drawRect(bounds, Paint()..color = surfaceColor)
        ..drawImage(
          rawImage,
          Offset.zero,
          Paint()
            ..filterQuality = FilterQuality.low
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: ui.TileMode.clamp,
            ),
        );
      final ui.Picture blurPic = blurRec.endRecording();
      try {
        blurredImage = blurPic.toImageSync(imgW, imgH);
      } finally {
        blurPic.dispose();
      }

      return DualBackdropImages(sharp: sharpImage, blurred: blurredImage);
    } catch (_) {
      sharpImage?.dispose();
      blurredImage?.dispose();
      return null;
    } finally {
      rawImage.dispose();
    }
  }
}

/// Live geometry and optical state of the active dragging magnifying lens.
@immutable
class GlasmioLensState {
  const GlasmioLensState({
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.height,
    required this.lift,
    required this.velocity,
  });

  static const GlasmioLensState resting = GlasmioLensState(
    centerX: 0,
    centerY: 0,
    width: 0,
    height: 0,
    lift: 0,
    velocity: 0,
  );

  final double centerX;
  final double centerY;
  final double width;
  final double height;
  final double lift;
  final double velocity;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GlasmioLensState &&
            other.centerX == centerX &&
            other.centerY == centerY &&
            other.width == width &&
            other.height == height &&
            other.lift == lift &&
            other.velocity == velocity);
  }

  @override
  int get hashCode =>
      Object.hash(centerX, centerY, width, height, lift, velocity);
}

/// Renders a Glasmio iOS 27 Liquid Glass bar surface behind [child] (sampling
/// the live backdrop from [GlassBackdropScope]) and, when [lens] is lifted,
/// composites a real magnifying chromatic-refraction lens over [child].
class GlasmioGlassBarContainer extends StatefulWidget {
  const GlasmioGlassBarContainer({
    super.key,
    required this.cornerRadius,
    required this.lens,
    required this.child,
    this.pressProgress = 0.0,
    this.disableGlass = false,
  });

  final double cornerRadius;
  final GlasmioLensState lens;
  final double pressProgress;
  final bool disableGlass;
  final Widget child;

  @override
  State<GlasmioGlassBarContainer> createState() =>
      _GlasmioGlassBarContainerState();
}

class _GlasmioGlassBarContainerState extends State<GlasmioGlassBarContainer> {
  @override
  void initState() {
    super.initState();
    GlasmioShaderRegistry.ensureLoaded();
    GlasmioShaderRegistry.readyVersion.addListener(_onShadersReady);
  }

  @override
  void dispose() {
    GlasmioShaderRegistry.readyVersion.removeListener(_onShadersReady);
    super.dispose();
  }

  void _onShadersReady() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.of(context);
    final dark = scheme.brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final controller = GlassBackdropScope.maybeOf(context);

    return _GlasmioGlassBarRenderWidget(
      controller: controller,
      cornerRadius: widget.cornerRadius,
      dark: dark,
      surfaceColor: scheme.surface,
      devicePixelRatio: dpr,
      pressProgress: widget.pressProgress,
      disableGlass: widget.disableGlass || reduced,
      lens: widget.lens,
      shaderVersion: GlasmioShaderRegistry.readyVersion.value,
      child: widget.child,
    );
  }
}

class _GlasmioGlassBarRenderWidget extends SingleChildRenderObjectWidget {
  const _GlasmioGlassBarRenderWidget({
    required this.controller,
    required this.cornerRadius,
    required this.dark,
    required this.surfaceColor,
    required this.devicePixelRatio,
    required this.pressProgress,
    required this.disableGlass,
    required this.lens,
    required this.shaderVersion,
    required super.child,
  });

  final GlassBackdropController? controller;
  final double cornerRadius;
  final bool dark;
  final Color surfaceColor;
  final double devicePixelRatio;
  final double pressProgress;
  final bool disableGlass;
  final GlasmioLensState lens;
  final int shaderVersion;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGlasmioGlassBar(
      controller: controller,
      cornerRadius: cornerRadius,
      dark: dark,
      surfaceColor: surfaceColor,
      devicePixelRatio: devicePixelRatio,
      pressProgress: pressProgress,
      disableGlass: disableGlass,
      lens: lens,
      shaderVersion: shaderVersion,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioGlassBar renderObject,
  ) {
    renderObject
      ..controller = controller
      ..cornerRadius = cornerRadius
      ..dark = dark
      ..surfaceColor = surfaceColor
      ..devicePixelRatio = devicePixelRatio
      ..pressProgress = pressProgress
      ..disableGlass = disableGlass
      ..lens = lens
      ..shaderVersion = shaderVersion;
  }
}

class _RenderGlasmioGlassBar extends RenderProxyBox {
  _RenderGlasmioGlassBar({
    required GlassBackdropController? controller,
    required double cornerRadius,
    required bool dark,
    required Color surfaceColor,
    required double devicePixelRatio,
    required double pressProgress,
    required bool disableGlass,
    required GlasmioLensState lens,
    required int shaderVersion,
  }) : _controller = controller,
       _cornerRadius = cornerRadius,
       _dark = dark,
       _surfaceColor = surfaceColor,
       _devicePixelRatio = devicePixelRatio,
       _pressProgress = pressProgress,
       _disableGlass = disableGlass,
       _lens = lens,
       _shaderVersion = shaderVersion;

  GlassBackdropController? _controller;
  set controller(GlassBackdropController? value) {
    if (identical(_controller, value)) return;
    _controller = value;
    markNeedsCompositedLayerUpdate();
  }

  double _cornerRadius;
  set cornerRadius(double value) {
    if (_cornerRadius == value) return;
    _cornerRadius = value;
    markNeedsCompositedLayerUpdate();
  }

  bool _dark;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    markNeedsCompositedLayerUpdate();
  }

  Color _surfaceColor;
  set surfaceColor(Color value) {
    if (_surfaceColor == value) return;
    _surfaceColor = value;
    markNeedsCompositedLayerUpdate();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsCompositedLayerUpdate();
  }

  double _pressProgress;
  set pressProgress(double value) {
    if (_pressProgress == value) return;
    _pressProgress = value;
    markNeedsCompositedLayerUpdate();
  }

  bool _disableGlass;
  set disableGlass(bool value) {
    if (_disableGlass == value) return;
    _disableGlass = value;
    markNeedsCompositedLayerUpdate();
  }

  GlasmioLensState _lens;
  set lens(GlasmioLensState value) {
    if (_lens == value) return;
    _lens = value;
    markNeedsCompositedLayerUpdate();
  }

  int _shaderVersion;
  set shaderVersion(int value) {
    if (_shaderVersion == value) return;
    _shaderVersion = value;
    markNeedsCompositedLayerUpdate();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioGlassBarLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioGlassBarLayer();
    nextLayer
      ..ownerRenderBox = this
      ..controller = _controller
      ..size = size
      ..cornerRadius = _cornerRadius
      ..dark = _dark
      ..surfaceColor = _surfaceColor
      ..devicePixelRatio = _devicePixelRatio
      ..pressProgress = _pressProgress
      ..disableGlass = _disableGlass
      ..lens = _lens
      ..shaderVersion = _shaderVersion;
    return nextLayer;
  }
}

class _BackdropCaptureResult {
  const _BackdropCaptureResult({
    required this.images,
    required this.captureOrigin,
    required this.captureSize,
  });

  final DualBackdropImages images;
  final Offset captureOrigin;
  final Size captureSize;
}

class _GlasmioGlassBarLayer extends OffsetLayer {
  // Padding around the bar for monotonic convex refraction + 3.6dp blur support.
  static const double _kBackdropPadding = 22.0;
  // Balanced interior frost sigma (3.6dp softens feed text while keeping rim crisp).
  static const double _kRegularBlurSigma = 3.6;
  // Overflow margin around the bar so the lifted lens droplet never clips.
  static const double _kLensSnapshotPadding = 12.0;

  RenderBox? _ownerRenderBox;
  set ownerRenderBox(RenderBox? value) {
    _ownerRenderBox = value;
  }

  GlassBackdropController? _controller;
  set controller(GlassBackdropController? value) {
    if (identical(_controller, value)) return;
    _controller = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  Size _size = Size.zero;
  set size(Size value) {
    if (_size == value) return;
    _size = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  double _cornerRadius = 30.0;
  set cornerRadius(double value) {
    if (_cornerRadius == value) return;
    _cornerRadius = value;
    markNeedsAddToScene();
  }

  bool _dark = false;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  Color _surfaceColor = Colors.white;
  set surfaceColor(Color value) {
    if (_surfaceColor == value) return;
    _surfaceColor = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  double _devicePixelRatio = 1.0;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  double _pressProgress = 0.0;
  set pressProgress(double value) {
    if (_pressProgress == value) return;
    _pressProgress = value;
    markNeedsAddToScene();
  }

  bool _disableGlass = false;
  set disableGlass(bool value) {
    if (_disableGlass == value) return;
    _disableGlass = value;
    if (value) _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  GlasmioLensState _lens = GlasmioLensState.resting;
  set lens(GlasmioLensState value) {
    if (_lens == value) return;
    _lens = value;
    markNeedsAddToScene();
  }

  int _shaderVersion = 0;
  set shaderVersion(int value) {
    if (_shaderVersion == value) return;
    _shaderVersion = value;
    markNeedsAddToScene();
  }

  // Cached dual backdrop snapshots; reused when body hasn't scrolled
  // (e.g. while dragging the magnifying lens over a stationary feed).
  DualBackdropImages? _cachedBackdropImages;
  int _cachedRevision = -1;
  Rect? _cachedCaptureRect;
  Offset _cachedCaptureOrigin = Offset.zero;

  ui.Picture? _lastBarPicture;
  ui.Picture? _lastLensPicture;

  // Keep compositing in sync with live scrolling backdrop on the exact same
  // frame. When nothing on screen is animating, Flutter schedules 0 frames.
  @override
  bool get alwaysNeedsAddToScene => !_disableGlass;

  void _invalidateBackdropCache() {
    _cachedBackdropImages?.dispose();
    _cachedBackdropImages = null;
    _cachedRevision = -1;
    _cachedCaptureRect = null;
  }

  @override
  void dispose() {
    _invalidateBackdropCache();
    _lastBarPicture?.dispose();
    _lastBarPicture = null;
    _lastLensPicture?.dispose();
    _lastLensPicture = null;
    _ownerRenderBox = null;
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );

    final bool validSize = _size.width > 1.0 && _size.height > 1.0;
    final ui.FragmentProgram? barProgram = GlasmioShaderRegistry.barProgram;
    final ui.FragmentProgram? lensProgram = GlasmioShaderRegistry.lensProgram;

    ui.Picture? barPicture;
    if (validSize) {
      if (!_disableGlass && barProgram != null) {
        final capture = _resolveBackdropCapture();
        if (capture != null) {
          barPicture = _recordBarGlassPicture(barProgram, capture);
        }
      }
      barPicture ??= _recordFallbackBarPicture();
      _lastBarPicture?.dispose();
      _lastBarPicture = barPicture;
      builder.addPicture(Offset.zero, barPicture);
    }

    // Render bar's child widgets (resting indicator + tab icons & labels).
    addChildrenToScene(builder);

    // Composite lifted magnifying refraction lens ON TOP when pressing/dragging.
    if (validSize &&
        !_disableGlass &&
        lensProgram != null &&
        _lens.lift > 0.005 &&
        _lens.width > 2.0 &&
        _lens.height > 2.0) {
      final ui.Image? barSnapshot = _captureBarContentForLens(barPicture);
      if (barSnapshot != null) {
        try {
          final ui.Picture lensPicture = _recordLensPicture(
            lensProgram,
            barSnapshot,
          );
          _lastLensPicture?.dispose();
          _lastLensPicture = lensPicture;
          builder.addPicture(Offset.zero, lensPicture);
        } finally {
          barSnapshot.dispose();
        }
      }
    } else {
      _lastLensPicture?.dispose();
      _lastLensPicture = null;
    }

    builder.pop();
  }

  _BackdropCaptureResult? _resolveBackdropCapture() {
    final controller = _controller;
    final owner = _ownerRenderBox;
    if (controller == null || owner == null || !controller.isAvailable) {
      return null;
    }

    final Rect? barRect = controller.rectInBackdrop(owner, _size);
    if (barRect == null || barRect.isEmpty) return null;

    final Size hostSize = controller.backdropSize;
    if (hostSize.width <= 1.0 || hostSize.height <= 1.0) return null;

    // Skip capture completely if the bar has slid off-screen (hideBottomBar).
    final hostBounds = Offset.zero & hostSize;
    if (!barRect.overlaps(hostBounds)) {
      return null;
    }

    final Rect desired = barRect.inflate(_kBackdropPadding);
    final Rect captureRect = Rect.fromLTRB(
      desired.left.clamp(0.0, hostSize.width),
      desired.top.clamp(0.0, hostSize.height),
      desired.right.clamp(0.0, hostSize.width),
      desired.bottom.clamp(0.0, hostSize.height),
    );
    if (captureRect.width <= 1.0 || captureRect.height <= 1.0) return null;

    final int revision = controller.contentRevision;
    final Offset captureOrigin = barRect.topLeft - captureRect.topLeft;

    final bool cacheHit =
        _cachedBackdropImages != null &&
        _cachedRevision == revision &&
        _cachedCaptureRect != null &&
        (_cachedCaptureRect!.left - captureRect.left).abs() < 0.25 &&
        (_cachedCaptureRect!.top - captureRect.top).abs() < 0.25 &&
        (_cachedCaptureRect!.width - captureRect.width).abs() < 0.25 &&
        (_cachedCaptureRect!.height - captureRect.height).abs() < 0.25;

    if (cacheHit) {
      return _BackdropCaptureResult(
        images: _cachedBackdropImages!,
        captureOrigin: _cachedCaptureOrigin,
        captureSize: _cachedCaptureRect!.size,
      );
    }

    // Crisp capture scale (0.65x DPR, bounded 1.0..1.75) so curved-rim refraction
    // bends thumbnail edges sharply while staying tiny (~240x80 px) for 120Hz.
    final double sampleScale = (_devicePixelRatio * 0.65).clamp(1.0, 1.75);
    final DualBackdropImages? captured = controller.captureDualBackdrop(
      logicalRect: captureRect,
      sampleScale: sampleScale,
      blurSigmaLogical: _kRegularBlurSigma,
      surfaceColor: _surfaceColor,
    );
    if (captured == null) return null;

    _cachedBackdropImages?.dispose();
    _cachedBackdropImages = captured;
    _cachedRevision = revision;
    _cachedCaptureRect = captureRect;
    _cachedCaptureOrigin = captureOrigin;

    return _BackdropCaptureResult(
      images: captured,
      captureOrigin: captureOrigin,
      captureSize: captureRect.size,
    );
  }

  ui.Picture _recordBarGlassPicture(
    ui.FragmentProgram program,
    _BackdropCaptureResult capture,
  ) {
    final ui.FragmentShader shader = program.fragmentShader()
      // Slot 0, 1: uSize
      ..setFloat(0, _size.width)
      ..setFloat(1, _size.height)
      // Slot 2, 3: uCaptureOrigin
      ..setFloat(2, capture.captureOrigin.dx)
      ..setFloat(3, capture.captureOrigin.dy)
      // Slot 4, 5: uCaptureSize
      ..setFloat(4, capture.captureSize.width)
      ..setFloat(5, capture.captureSize.height)
      // Slot 6: uCornerRadius
      ..setFloat(6, _cornerRadius)
      // Slot 7: uDark
      ..setFloat(7, _dark ? 1.0 : 0.0)
      // Slot 8: uPressProgress
      ..setFloat(8, _pressProgress.clamp(0.0, 1.0))
      // Slot 9: uDpr
      ..setFloat(9, _devicePixelRatio)
      // Sampler 0: uBackdropSharp, Sampler 1: uBackdropBlur
      ..setImageSampler(0, capture.images.sharp)
      ..setImageSampler(1, capture.images.blurred);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & _size,
      Paint()..shader = shader,
    );
    return recorder.endRecording();
  }

  ui.Picture _recordFallbackBarPicture() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Offset.zero & _size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(_cornerRadius));
    final fillColor = _dark
        ? const Color(0xD81C1C22)
        : const Color(0xE8F7F8FA);
    canvas
      ..drawRRect(rrect, Paint()..color = fillColor)
      ..drawRRect(
        rrect.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: _dark ? 0.22 : 0.85),
      );
    return recorder.endRecording();
  }

  ui.Image? _captureBarContentForLens(ui.Picture? barGlassPicture) {
    const double pad = _kLensSnapshotPadding;
    final double scale = _devicePixelRatio.clamp(1.0, 2.0);
    final double snapW = _size.width + pad * 2.0;
    final double snapH = _size.height + pad * 2.0;
    final int imgW = (snapW * scale).ceil().clamp(1, 2048);
    final int imgH = (snapH * scale).ceil().clamp(1, 2048);

    // Paint the cached live backdrop behind the bar snapshot so that when the
    // lifted droplet bulges past the bar's rounded edge, refracted rays sample
    // the real feed instead of transparent black.
    ui.Picture? backdropFillPicture;
    final cachedBg = _cachedBackdropImages?.sharp;
    final cachedRect = _cachedCaptureRect;
    if (cachedBg != null && cachedRect != null) {
      final bgRecorder = ui.PictureRecorder();
      final bgCanvas = Canvas(bgRecorder);
      final srcRect = Rect.fromLTWH(
        0,
        0,
        cachedBg.width.toDouble(),
        cachedBg.height.toDouble(),
      );
      final dstRect = Rect.fromLTWH(
        -_cachedCaptureOrigin.dx,
        -_cachedCaptureOrigin.dy,
        cachedRect.width,
        cachedRect.height,
      );
      bgCanvas.drawImageRect(
        cachedBg,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.low,
      );
      backdropFillPicture = bgRecorder.endRecording();
    }

    final snapBuilder = ui.SceneBuilder();
    final transform = Float64List(16)
      ..[0] = scale
      ..[5] = scale
      ..[10] = 1.0
      ..[12] = pad * scale
      ..[13] = pad * scale
      ..[15] = 1.0;

    snapBuilder.pushTransform(transform);
    if (backdropFillPicture != null) {
      snapBuilder.addPicture(Offset.zero, backdropFillPicture);
    }
    if (barGlassPicture != null) {
      snapBuilder.addPicture(Offset.zero, barGlassPicture);
    }
    addChildrenToScene(snapBuilder);
    snapBuilder.pop();

    final ui.Scene scene = snapBuilder.build();
    try {
      return scene.toImageSync(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
      backdropFillPicture?.dispose();
    }
  }

  ui.Picture _recordLensPicture(
    ui.FragmentProgram program,
    ui.Image barSnapshot,
  ) {
    const double pad = _kLensSnapshotPadding;
    final double snapW = _size.width + pad * 2.0;
    final double snapH = _size.height + pad * 2.0;

    final ui.FragmentShader shader = program.fragmentShader()
      // Slot 0, 1: uSnapshotOrigin
      ..setFloat(0, -pad)
      ..setFloat(1, -pad)
      // Slot 2, 3: uSnapshotSize
      ..setFloat(2, snapW)
      ..setFloat(3, snapH)
      // Slot 4, 5: uLensCenter
      ..setFloat(4, _lens.centerX)
      ..setFloat(5, _lens.centerY)
      // Slot 6, 7: uLensSize
      ..setFloat(6, _lens.width)
      ..setFloat(7, _lens.height)
      // Slot 8: uLift
      ..setFloat(8, _lens.lift.clamp(0.0, 1.0))
      // Slot 9: uDark
      ..setFloat(9, _dark ? 1.0 : 0.0)
      // Slot 10: uDpr
      ..setFloat(10, _devicePixelRatio)
      // Slot 11: uVelocity
      ..setFloat(11, _lens.velocity.clamp(-1.0, 1.0))
      // Sampler 0: uBarContent
      ..setImageSampler(0, barSnapshot);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(-pad, -pad, snapW, snapH),
      Paint()..shader = shader,
    );
    return recorder.endRecording();
  }
}
