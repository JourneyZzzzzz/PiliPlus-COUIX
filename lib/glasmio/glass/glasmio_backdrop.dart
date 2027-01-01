import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart'
    show MatrixUtils, OffsetLayer, RenderBox, RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:material_ui/material_ui.dart';

/// Global registry of active Glasmio backdrop sources and surface trim hooks
/// so app lifecycle transitions (backgrounding / Android `onTrimMemory`) can
/// immediately reclaim offscreen GPU textures without leaking or crashing.
abstract final class GlasmioBackdropRegistry {
  static final Set<VoidCallback> _surfaceTrimCallbacks = <VoidCallback>{};
  static final Set<VoidCallback> _sourceTrimCallbacks = <VoidCallback>{};

  static void registerSurfaceTrimCallback(VoidCallback callback) {
    _surfaceTrimCallbacks.add(callback);
  }

  static void unregisterSurfaceTrimCallback(VoidCallback callback) {
    _surfaceTrimCallbacks.remove(callback);
  }

  static void registerSourceTrimCallback(VoidCallback callback) {
    _sourceTrimCallbacks.add(callback);
  }

  static void unregisterSourceTrimCallback(VoidCallback callback) {
    _sourceTrimCallbacks.remove(callback);
  }

  static void trimMemory() {
    // Always clear surface SkPicture references before disposing backing
    // source ui.Images so no layer can submit a picture referencing a disposed
    // Dart ui.Image handle.
    if (_surfaceTrimCallbacks.isNotEmpty) {
      for (final cb in List<VoidCallback>.of(_surfaceTrimCallbacks)) {
        cb();
      }
    }
    if (_sourceTrimCallbacks.isNotEmpty) {
      for (final cb in List<VoidCallback>.of(_sourceTrimCallbacks)) {
        cb();
      }
    }
  }
}

/// Re-entrancy guard tracking active offscreen backdrop snapshots so child
/// compositing effects (such as [GlasmioProgressiveTopBlur] and nested
/// [GlasmioSurface] layers) never recursively re-rasterize themselves during
/// sibling or ancestor glass captures.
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
  static const String _impellerBarAsset = 'shaders/liquid_glass_impeller.frag';
  static const String _impellerLensAsset =
      'shaders/liquid_glass_lens_impeller.frag';

  static ui.FragmentProgram? _barProgram;
  static ui.FragmentProgram? _lensProgram;
  static ui.FragmentProgram? _impellerBarProgram;
  static ui.FragmentProgram? _impellerLensProgram;
  static bool _loading = false;

  static final ValueNotifier<int> readyVersion = ValueNotifier<int>(0);

  static ui.FragmentProgram? get barProgram => _barProgram;
  static ui.FragmentProgram? get lensProgram => _lensProgram;
  static ui.FragmentProgram? get impellerBarProgram => _impellerBarProgram;
  static ui.FragmentProgram? get impellerLensProgram => _impellerLensProgram;
  static bool get isImpellerLiveReady =>
      ui.ImageFilter.isShaderFilterSupported && _impellerBarProgram != null;
  static bool get isReady =>
      _barProgram != null &&
      _lensProgram != null &&
      (!ui.ImageFilter.isShaderFilterSupported ||
          (_impellerBarProgram != null && _impellerLensProgram != null));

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
        ui.FragmentProgram.fromAsset(_impellerBarAsset),
        ui.FragmentProgram.fromAsset(_impellerLensAsset),
      ]);
      _barProgram = results[0];
      _lensProgram = results[1];
      _impellerBarProgram = results[2];
      _impellerLensProgram = results[3];
      readyVersion.value++;
    } catch (_) {
      // Gracefully retain fallback frosted rendering if shader asset fails.
    } finally {
      _loading = false;
    }
  }
}

/// Paired main-optical + blur-fill backdrop textures captured from one scene
/// snapshot, plus the exact logical rect & extent covered by their pixel size.
class GlasmioDualBackdropImages {
  const GlasmioDualBackdropImages({
    required this.mainBlur,
    required this.fillBlur,
    required this.capturedLogicalSize,
    required this.sharedFillImage,
    this.capturedLogicalRect = Rect.zero,
  });

  final ui.Image mainBlur;
  final ui.Image fillBlur;
  final Size capturedLogicalSize;
  final bool sharedFillImage;
  final Rect capturedLogicalRect;

  void dispose() {
    mainBlur.dispose();
    if (!sharedFillImage) {
      fillBlur.dispose();
    }
  }
}

class _SharedBackdropKey {
  const _SharedBackdropKey({
    required this.mainSigmaTenths,
    required this.fillSigmaTenths,
    required this.surfaceColor,
    required this.bandBucket,
  });

  final int mainSigmaTenths;
  final int fillSigmaTenths;
  final Color surfaceColor;
  final int bandBucket;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _SharedBackdropKey &&
          other.mainSigmaTenths == mainSigmaTenths &&
          other.fillSigmaTenths == fillSigmaTenths &&
          other.surfaceColor == surfaceColor &&
          other.bandBucket == bandBucket);

  @override
  int get hashCode =>
      Object.hash(mainSigmaTenths, fillSigmaTenths, surfaceColor, bandBucket);
}

class _SharedBackdropSlot {
  GlasmioDualBackdropImages? images;
  int revision = -1;
  int lastCaptureUs = 0;
  bool inFlight = false;
  Timer? trailingTimer;

  void dispose() {
    trailingTimer?.cancel();
    trailingTimer = null;
    images?.dispose();
    images = null;
  }
}

/// Coordinates a recorded backdrop source ([GlasmioBackdropSource]) with
/// descendant foreground glass surfaces ([GlasmioSurface]).
class GlasmioBackdropController {
  _RenderGlasmioBackdropSource? _sourceRenderObject;
  _GlasmioBackdropSourceLayer? _sourceLayer;

  final Set<RenderBox> _consumers = <RenderBox>{};
  final Set<VoidCallback> _consumerRepaintCallbacks = <VoidCallback>{};

  // Per-frame consumer rect cache keyed by scheduler frame timestamp so N
  // sibling glass pills sharing one backdrop source compute transforms once
  // per frame in O(N) instead of O(N^2).
  Duration? _cachedRectsFrameStamp;
  final List<Rect> _cachedVisibleConsumerRects = <Rect>[];

  void registerConsumer(RenderBox box, VoidCallback onBackdropUpdated) {
    _consumers.add(box);
    _consumerRepaintCallbacks.add(onBackdropUpdated);
    _cachedRectsFrameStamp = null;
  }

  void unregisterConsumer(RenderBox box, VoidCallback onBackdropUpdated) {
    _consumers.remove(box);
    _consumerRepaintCallbacks.remove(onBackdropUpdated);
    _cachedRectsFrameStamp = null;
  }

  void requestImmediateRefresh() {
    _sourceLayer?.requestImmediateRefresh();
  }

  void trimMemory() {
    _cachedRectsFrameStamp = null;
    _cachedVisibleConsumerRects.clear();
    _sourceLayer?.trimMemory();
  }

  void notifyConsumers() {
    if (_consumerRepaintCallbacks.isEmpty) return;
    final callbacks = List<VoidCallback>.of(_consumerRepaintCallbacks);
    for (final cb in callbacks) {
      cb();
    }
  }

  void markExcludeAddedToScene() {
    _sourceLayer?.markExcludeAddedToScene();
  }

  void markSampledContentAddedToScene() {
    _sourceLayer?.markSampledContentAddedToScene();
  }

  void _attach(
    _RenderGlasmioBackdropSource renderObject,
    _GlasmioBackdropSourceLayer layer,
  ) {
    _sourceRenderObject = renderObject;
    _sourceLayer = layer;
    layer.onContentRevisionChanged = notifyConsumers;
  }

  void _detach(_RenderGlasmioBackdropSource renderObject) {
    if (identical(_sourceRenderObject, renderObject)) {
      _sourceLayer?.onContentRevisionChanged = null;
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

  /// Computes the tight union rect in backdrop coordinates covering all
  /// visible glass surfaces in the same horizontal chrome band (vertical gap
  /// <= 160dp, so top-bar and bottom-bar chrome cluster into independent tiny
  /// bands on phones while unifying all top-bar pills on tablets), inflated by
  /// [padding].
  Rect? computeSharedCaptureRect(
    Rect fallbackSurfaceRect, {
    double padding = 44.0,
  }) {
    final Size hostSize = backdropSize;
    if (hostSize.width <= 1.0 || hostSize.height <= 1.0) return null;

    final Duration frameStamp = SchedulerBinding.instance.currentFrameTimeStamp;
    if (_cachedRectsFrameStamp != frameStamp) {
      _cachedRectsFrameStamp = frameStamp;
      _cachedVisibleConsumerRects.clear();
      final Rect hostBounds = Offset.zero & hostSize;
      for (final consumer in _consumers) {
        if (!consumer.attached || !consumer.hasSize) continue;
        final Size s = consumer.size;
        if (s.width <= 1.0 || s.height <= 1.0) continue;
        final Rect? r = rectInBackdrop(consumer, s);
        if (r == null || r.isEmpty || !r.overlaps(hostBounds)) {
          continue;
        }
        // When a glass surface is animating inside Transform.scale(scale < 1.0)
        // such as GlasmioPopUpMenu opening, reserve its full unscaled bounds so
        // the shared backdrop texture covers the menu cleanly from frame 0.
        final Rect fullRect;
        if (r.width < s.width - 1.0 || r.height < s.height - 1.0) {
          final double targetW = math.max(r.width, s.width);
          final double targetH = math.max(r.height, s.height);
          final double fullLeft = r.center.dx > hostSize.width * 0.5
              ? (r.right - targetW)
              : r.left;
          fullRect = Rect.fromLTWH(fullLeft, r.top, targetW, targetH);
        } else {
          fullRect = r;
        }
        _cachedVisibleConsumerRects.add(fullRect);
      }
    }

    Rect unionRect = fallbackSurfaceRect;
    for (final r in _cachedVisibleConsumerRects) {
      final double vGap = r.bottom < fallbackSurfaceRect.top
          ? (fallbackSurfaceRect.top - r.bottom)
          : (fallbackSurfaceRect.bottom < r.top
                ? (r.top - fallbackSurfaceRect.bottom)
                : 0.0);
      if (vGap <= 160.0) {
        unionRect = unionRect.expandToInclude(r);
      }
    }

    final Rect desired = unionRect.inflate(padding);
    final Rect clamped = Rect.fromLTRB(
      desired.left.clamp(0.0, hostSize.width),
      desired.top.clamp(0.0, hostSize.height),
      desired.right.clamp(0.0, hostSize.width),
      desired.bottom.clamp(0.0, hostSize.height),
    );
    if (clamped.width <= 1.0 || clamped.height <= 1.0) return null;
    return clamped;
  }

  /// Resolves a shared, non-blocking async backdrop capture covering all
  /// sibling surfaces on this source with matching blur/background parameters.
  /// Never blocks the UI thread with `toImageSync`.
  GlasmioDualBackdropImages? resolveSharedBackdrop({
    required Rect surfaceRect,
    required Rect sharedCaptureRect,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
    required double devicePixelRatio,
  }) {
    final layer = _sourceLayer;
    if (layer == null || !layer.attached || !layer.hasContent) return null;
    return layer.resolveSharedBackdrop(
      surfaceRect: surfaceRect,
      sharedCaptureRect: sharedCaptureRect,
      hostHeight: backdropSize.height,
      mainBlurSigmaLogical: mainBlurSigmaLogical,
      fillBlurSigmaLogical: fillBlurSigmaLogical,
      surfaceColor: surfaceColor,
      devicePixelRatio: devicePixelRatio,
      onReady: notifyConsumers,
    );
  }

  /// Non-blocking async per-surface dual backdrop capture (for high-clarity
  /// `clear` surfaces or widely separated surfaces). Builds the `ui.Scene`
  /// synchronously and rasterizes/blurs asynchronously on the raster thread.
  Future<GlasmioDualBackdropImages?>? captureDualBackdropAsync({
    required Rect logicalRect,
    required double sampleScale,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
  }) {
    final layer = _sourceLayer;
    if (layer == null || !layer.attached || !layer.hasContent) return null;
    return layer.captureDualBackdropAsync(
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

/// Advertises an enclosing [GlasmioBackdropSource]'s controller exclusively to
/// nested [GlasmioBackdropHost] widgets so tab pages inside `MainApp` unify
/// onto a single top-level backdrop source instead of creating duplicate nested
/// sources, while keeping [GlasmioBackdropScope] shadowed to `null` for any
/// unguarded [GlasmioSurface] inside `sampledContent`.
class _GlasmioAncestorBackdropSource extends InheritedWidget {
  const _GlasmioAncestorBackdropSource({
    required this.controller,
    required super.child,
  });

  final GlasmioBackdropController controller;

  static GlasmioBackdropController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_GlasmioAncestorBackdropSource>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(_GlasmioAncestorBackdropSource oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Excludes an overlay subtree (headers, pills, menus) from ancestor
/// [GlasmioBackdropSource] offscreen snapshots and prevents overlay-only
/// repaints/animations from bumping the ancestor source's content revision.
class GlasmioBackdropExclude extends SingleChildRenderObjectWidget {
  const GlasmioBackdropExclude({
    super.key,
    this.controller,
    required super.child,
  });

  final GlasmioBackdropController? controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlasmioBackdropExclude(
        controller:
            controller ?? _GlasmioAncestorBackdropSource.maybeOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioBackdropExclude renderObject,
  ) {
    renderObject.controller =
        controller ?? _GlasmioAncestorBackdropSource.maybeOf(context);
  }
}

class _RenderGlasmioBackdropExclude extends RenderProxyBox {
  _RenderGlasmioBackdropExclude({GlasmioBackdropController? controller})
    : _controller = controller;

  GlasmioBackdropController? _controller;
  set controller(GlasmioBackdropController? value) {
    if (identical(_controller, value)) return;
    _controller = value;
    final currentLayer = layer;
    if (currentLayer is _GlasmioBackdropExcludeLayer) {
      currentLayer.controller = value;
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioBackdropExcludeLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioBackdropExcludeLayer();
    nextLayer.controller = _controller;
    return nextLayer;
  }
}

class _GlasmioBackdropExcludeLayer extends OffsetLayer {
  GlasmioBackdropController? controller;

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (GlasmioBackdropCaptureGuard.isCapturing) {
      return;
    }
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
    controller?.markExcludeAddedToScene();
  }
}

/// Marks a page's sampled feed subtree inside a shared ancestor
/// [GlasmioBackdropSource]. Because Flutter's retained rendering only invokes
/// `addToScene` on layers whose subtree actually dirtied since the previous
/// frame (reusing `addRetained` otherwise), this reliably detects real content
/// mutations (scrolling, card paints, image decodes, tab changes) while
/// ignoring sibling [GlasmioBackdropExclude] overlay animations.
class _GlasmioSampledContentMarker extends SingleChildRenderObjectWidget {
  const _GlasmioSampledContentMarker({
    required this.controller,
    required super.child,
  });

  final GlasmioBackdropController controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlasmioSampledContent(controller: controller);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioSampledContent renderObject,
  ) {
    renderObject.controller = controller;
  }
}

class _RenderGlasmioSampledContent extends RenderProxyBox {
  _RenderGlasmioSampledContent({required GlasmioBackdropController controller})
    : _controller = controller;

  GlasmioBackdropController _controller;
  set controller(GlasmioBackdropController value) {
    if (identical(_controller, value)) return;
    _controller = value;
    final currentLayer = layer;
    if (currentLayer is _GlasmioSampledContentLayer) {
      currentLayer.controller = value;
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant _GlasmioSampledContentLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioSampledContentLayer();
    nextLayer.controller = _controller;
    return nextLayer;
  }
}

class _GlasmioSampledContentLayer extends OffsetLayer {
  GlasmioBackdropController? controller;

  @override
  void addToScene(ui.SceneBuilder builder) {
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
    builder.pop();
    controller?.markSampledContentAddedToScene();
  }
}

/// Explicit two-slot host from docs/backdrop.md:
/// - [sampledContent] records page/background content (never sees [_controller]).
/// - [overlayContent] draws glass surfaces above that recorded source.
///
/// When hosted inside an ancestor [GlasmioBackdropSource] (such as `MainApp`),
/// automatically unifies onto that single shared source and excludes
/// [overlayContent] from backdrop snapshots so all tab-level and shell-level
/// glass chrome shares one unified capture pipeline.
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
    final ancestorController = _GlasmioAncestorBackdropSource.maybeOf(context);
    if (ancestorController != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _GlasmioSampledContentMarker(
            controller: ancestorController,
            child: widget.sampledContent,
          ),
          Positioned.fill(
            child: GlasmioBackdropExclude(
              controller: ancestorController,
              child: GlasmioBackdropScope(
                controller: ancestorController,
                child: Stack(
                  fit: StackFit.expand,
                  children: [widget.overlayContent],
                ),
              ),
            ),
          ),
        ],
      );
    }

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

  /// Returns the enclosing [GlasmioBackdropSource]'s controller for imperative
  /// refresh signals (such as instant channel switches inside a tab view).
  static GlasmioBackdropController? maybeControllerOf(BuildContext context) {
    return _GlasmioAncestorBackdropSource.maybeOf(context);
  }

  @override
  Widget build(BuildContext context) {
    return _GlasmioBackdropSourceObject(
      controller: controller,
      child: _GlasmioAncestorBackdropSource(
        controller: controller,
        child: GlasmioBackdropScope(
          controller: null,
          child: child,
        ),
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
  _GlasmioBackdropSourceLayer() {
    GlasmioBackdropRegistry.registerSourceTrimCallback(trimMemory);
  }

  // Coalesced shared backdrop refresh cadence & texture budget:
  // With 512px textures and single-tap shading, 60Hz (phone) / 30Hz (wide Pad)
  // async recapture tracks live scrolling smoothly while retained rendering
  // keeps idle/toast/menu frames at 0 captures. Trailing timers always snap to
  // the exact resting frame once motion settles.
  static const int _kMinSharedRecaptureIntervalUs = 16000;
  static const int _kMinWidePadRecaptureIntervalUs = 33000;
  static const double _kMaxSharedTextureDim = 512.0;
  static const double _kMaxWidePadTextureDim = 512.0;

  int _contentRevision = 0;
  int get contentRevision => _contentRevision;
  bool _sampledContentRanThisFrame = false;
  bool _excludeRanThisFrame = false;
  bool _consumerSyncScheduled = false;
  VoidCallback? onContentRevisionChanged;
  bool _isCapturing = false;
  bool _disposed = false;

  void markExcludeAddedToScene() {
    _excludeRanThisFrame = true;
  }

  void markSampledContentAddedToScene() {
    _sampledContentRanThisFrame = true;
  }

  final Map<_SharedBackdropKey, _SharedBackdropSlot> _sharedSlots =
      <_SharedBackdropKey, _SharedBackdropSlot>{};

  bool get hasContent => firstChild != null;

  bool _shouldNotifyConsumersOnRevisionBump() {
    if (_sharedSlots.isEmpty) return true;
    for (final slot in _sharedSlots.values) {
      if (!slot.inFlight && slot.trailingTimer == null) {
        return true;
      }
    }
    return false;
  }

  void _scheduleConsumerSync() {
    if (_consumerSyncScheduled || _disposed) return;
    _consumerSyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _consumerSyncScheduled = false;
      if (!_disposed) {
        onContentRevisionChanged?.call();
      }
    });
  }

  void requestImmediateRefresh() {
    if (_disposed) return;
    for (final slot in _sharedSlots.values) {
      slot.lastCaptureUs = 0;
      slot.trailingTimer?.cancel();
      slot.trailingTimer = null;
    }
    _contentRevision++;
    _scheduleConsumerSync();
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void trimMemory() {
    if (_disposed || _sharedSlots.isEmpty) return;
    final List<GlasmioDualBackdropImages> toDispose =
        <GlasmioDualBackdropImages>[];
    for (final slot in _sharedSlots.values) {
      slot.trailingTimer?.cancel();
      slot.trailingTimer = null;
      final img = slot.images;
      if (img != null) {
        toDispose.add(img);
        slot.images = null;
      }
      slot.revision = -1;
    }
    _sharedSlots.clear();
    if (toDispose.isNotEmpty) {
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
        for (final img in toDispose) {
          img.dispose();
        }
      } else {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          for (final img in toDispose) {
            img.dispose();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    GlasmioBackdropRegistry.unregisterSourceTrimCallback(trimMemory);
    for (final slot in _sharedSlots.values) {
      slot.dispose();
    }
    _sharedSlots.clear();
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    _sampledContentRanThisFrame = false;
    _excludeRanThisFrame = false;
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
    // Under Impeller live GPU BackdropFilter, GlasmioSurface reads the live
    // framebuffer directly on the GPU — skip offscreen revision/capture work.
    if (GlasmioShaderRegistry.isImpellerLiveReady) {
      return;
    }
    // Flutter retained rendering only invokes this method when a descendant
    // layer changed. Bump revision whenever sampled content updated OR no
    // GlasmioBackdropExclude overlay ran (e.g. pages without a local host).
    if (_sampledContentRanThisFrame || !_excludeRanThisFrame) {
      _contentRevision++;
      if (_shouldNotifyConsumersOnRevisionBump()) {
        _scheduleConsumerSync();
      }
    }
  }

  GlasmioDualBackdropImages? resolveSharedBackdrop({
    required Rect surfaceRect,
    required Rect sharedCaptureRect,
    required double hostHeight,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
    required double devicePixelRatio,
    required VoidCallback onReady,
  }) {
    final int bandBucket =
        ((sharedCaptureRect.center.dy / math.max(hostHeight, 1.0)) * 3.0)
            .floor()
            .clamp(0, 2);
    final key = _SharedBackdropKey(
      mainSigmaTenths: (mainBlurSigmaLogical * 10.0).round(),
      fillSigmaTenths: (fillBlurSigmaLogical * 10.0).round(),
      surfaceColor: surfaceColor,
      bandBucket: bandBucket,
    );
    final slot = _sharedSlots.putIfAbsent(key, _SharedBackdropSlot.new);
    final GlasmioDualBackdropImages? existing = slot.images;
    final bool coversSurface =
        existing != null &&
        existing.capturedLogicalRect.left <= surfaceRect.left + 1.0 &&
        existing.capturedLogicalRect.top <= surfaceRect.top + 1.0 &&
        existing.capturedLogicalRect.right >= surfaceRect.right - 1.0 &&
        existing.capturedLogicalRect.bottom >= surfaceRect.bottom - 1.0;

    final bool needsCapture =
        existing == null ||
        !coversSurface ||
        slot.revision != _contentRevision;

    if (needsCapture && !slot.inFlight && !_isCapturing && firstChild != null) {
      final bool isWideBand = sharedCaptureRect.width > 640.0;
      final int minIntervalUs = isWideBand
          ? _kMinWidePadRecaptureIntervalUs
          : _kMinSharedRecaptureIntervalUs;
      final int nowUs = DateTime.now().microsecondsSinceEpoch;
      final int elapsedUs = nowUs - slot.lastCaptureUs;
      if (existing != null &&
          coversSurface &&
          elapsedUs < minIntervalUs) {
        if (slot.trailingTimer == null) {
          final int waitUs = (minIntervalUs - elapsedUs) + 2000;
          slot.trailingTimer = Timer(Duration(microseconds: waitUs), () {
            slot.trailingTimer = null;
            if (!_disposed) onReady();
          });
        }
      } else {
        slot.trailingTimer?.cancel();
        slot.trailingTimer = null;

        final double maxDim = math.max(
          sharedCaptureRect.width,
          sharedCaptureRect.height,
        );
        final double textureDimCap = isWideBand
            ? _kMaxWidePadTextureDim
            : _kMaxSharedTextureDim;
        final double capByMaxDim = textureDimCap / math.max(maxDim, 1.0);
        final double baseScale = isWideBand
            ? (devicePixelRatio * 0.35).clamp(0.55, 1.00)
            : (devicePixelRatio * 0.38).clamp(0.75, 1.25);
        final double sampleScale = math.min(baseScale, capByMaxDim).clamp(
          isWideBand ? 0.50 : 0.65,
          isWideBand ? 1.00 : 1.25,
        );

        final int capturedRevision = _contentRevision;
        final Future<GlasmioDualBackdropImages?>? future =
            captureDualBackdropAsync(
              logicalRect: sharedCaptureRect,
              sampleScale: sampleScale,
              mainBlurSigmaLogical: mainBlurSigmaLogical,
              fillBlurSigmaLogical: isWideBand ? 0.0 : fillBlurSigmaLogical,
              surfaceColor: surfaceColor,
            );
        if (future != null) {
          slot.inFlight = true;
          slot.lastCaptureUs = nowUs;
          unawaited(
            future.then((captured) {
              slot.inFlight = false;
              if (_disposed) {
                captured?.dispose();
                return;
              }
              if (captured == null) return;
              final GlasmioDualBackdropImages? old = slot.images;
              slot.images = captured;
              slot.revision = capturedRevision;
              if (old != null) {
                SchedulerBinding.instance.addPostFrameCallback((_) {
                  old.dispose();
                });
              }
              onReady();
            }),
          );
        }
      }
    }

    // Always retain the last valid shared backdrop while recapturing so
    // surfaces never flash to an opaque fallback during resize or motion.
    if (existing != null) {
      return existing;
    }
    // Cold-start warmup for newly opened overlays (e.g. GlasmioPopUpMenu):
    // reuse any warm sibling backdrop in the same vertical band and surface
    // color for the first frame while the exact-sigma capture finishes.
    for (final entry in _sharedSlots.entries) {
      if (entry.key.bandBucket == bandBucket &&
          entry.key.surfaceColor == surfaceColor &&
          entry.value.images != null) {
        return entry.value.images;
      }
    }
    return null;
  }

  Future<GlasmioDualBackdropImages?>? captureDualBackdropAsync({
    required Rect logicalRect,
    required double sampleScale,
    required double mainBlurSigmaLogical,
    required double fillBlurSigmaLogical,
    required Color surfaceColor,
  }) {
    if (_isCapturing ||
        _disposed ||
        firstChild == null ||
        logicalRect.width <= 1.0 ||
        logicalRect.height <= 1.0) {
      return null;
    }

    final int imgW = (logicalRect.width * sampleScale).ceil().clamp(1, 768);
    final int imgH = (logicalRect.height * sampleScale).ceil().clamp(1, 768);
    final Size capturedLogicalSize = Size(
      imgW / sampleScale,
      imgH / sampleScale,
    );

    late final ui.Scene scene;
    _isCapturing = true;
    GlasmioBackdropCaptureGuard.enter();
    try {
      final snapBuilder = ui.SceneBuilder();
      final transform = Float64List(16)
        ..[0] = sampleScale
        ..[5] = sampleScale
        ..[10] = 1.0
        ..[12] = -logicalRect.left * sampleScale
        ..[13] = -logicalRect.top * sampleScale
        ..[15] = 1.0;

      // Clip strictly to the target texture bounds so Skia culls off-band
      // layers (e.g. Dynamics cards below the top bar) during offscreen capture.
      snapBuilder.pushClipRect(
        Rect.fromLTWH(0.0, 0.0, imgW.toDouble(), imgH.toDouble()),
        clipBehavior: ui.Clip.hardEdge,
      );
      snapBuilder.pushTransform(transform);
      addChildrenToScene(snapBuilder);
      snapBuilder.pop();
      snapBuilder.pop();
      scene = snapBuilder.build();
    } finally {
      GlasmioBackdropCaptureGuard.exit();
      _isCapturing = false;
    }

    return _rasterizeDualBackdropAsync(
      scene: scene,
      logicalRect: logicalRect,
      imgW: imgW,
      imgH: imgH,
      capturedLogicalSize: capturedLogicalSize,
      mainSigma: (mainBlurSigmaLogical * sampleScale).clamp(0.0, 40.0),
      fillSigma: (fillBlurSigmaLogical * sampleScale).clamp(0.0, 56.0),
      surfaceColor: surfaceColor,
    );
  }

  Future<GlasmioDualBackdropImages?> _rasterizeDualBackdropAsync({
    required ui.Scene scene,
    required Rect logicalRect,
    required int imgW,
    required int imgH,
    required Size capturedLogicalSize,
    required double mainSigma,
    required double fillSigma,
    required Color surfaceColor,
  }) async {
    final ui.Image rawImage;
    try {
      rawImage = await scene.toImage(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
    }

    if (_disposed) {
      rawImage.dispose();
      return null;
    }

    final bounds = Rect.fromLTWH(0, 0, imgW.toDouble(), imgH.toDouble());
    ui.Image? mainImage;
    ui.Image? fillImage;
    try {
      final mainRec = ui.PictureRecorder();
      final mainPaint = Paint()..filterQuality = FilterQuality.low;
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

      if (fillSigma < 0.35) {
        final ui.Image singleMain;
        try {
          singleMain = await mainPic.toImage(imgW, imgH);
        } finally {
          mainPic.dispose();
        }
        if (_disposed) {
          singleMain.dispose();
          return null;
        }
        return GlasmioDualBackdropImages(
          mainBlur: singleMain,
          fillBlur: singleMain,
          capturedLogicalSize: capturedLogicalSize,
          sharedFillImage: true,
          capturedLogicalRect: logicalRect,
        );
      }

      // Wide ambient fill blur (8-10pt) carries only low-frequency color;
      // rasterize at half linear resolution (4x fewer pixels) in parallel.
      final int fillW = (imgW * 0.5).ceil().clamp(1, 384);
      final int fillH = (imgH * 0.5).ceil().clamp(1, 384);
      final double fillHalfSigma = (fillSigma * 0.5).clamp(0.35, 28.0);
      final fillBounds = Rect.fromLTWH(
        0,
        0,
        fillW.toDouble(),
        fillH.toDouble(),
      );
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
        final Future<ui.Image> mainFuture = mainPic.toImage(imgW, imgH).then((
          img,
        ) {
          mainImage = img;
          return img;
        });
        final Future<ui.Image> fillFuture = fillPic.toImage(fillW, fillH).then((
          img,
        ) {
          fillImage = img;
          return img;
        });
        await Future.wait<ui.Image>([mainFuture, fillFuture]);
      } finally {
        mainPic.dispose();
        fillPic.dispose();
      }

      if (_disposed) {
        mainImage?.dispose();
        fillImage?.dispose();
        return null;
      }

      return GlasmioDualBackdropImages(
        mainBlur: mainImage!,
        fillBlur: fillImage!,
        capturedLogicalSize: capturedLogicalSize,
        sharedFillImage: false,
        capturedLogicalRect: logicalRect,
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
    final int imgW = (logicalRect.width * sampleScale).ceil().clamp(1, 768);
    final int imgH = (logicalRect.height * sampleScale).ceil().clamp(1, 768);

    // Paint the opaque backdrop fill directly into the capture scene so the
    // raw snapshot completes in a single scene.toImageSync pass instead of two.
    final bgRec = ui.PictureRecorder();
    Canvas(bgRec).drawRect(
      Rect.fromLTWH(0.0, 0.0, imgW.toDouble(), imgH.toDouble()),
      Paint()..color = surfaceColor,
    );
    final ui.Picture bgPic = bgRec.endRecording();

    final snapBuilder = ui.SceneBuilder();
    final transform = Float64List(16)
      ..[0] = sampleScale
      ..[5] = sampleScale
      ..[10] = 1.0
      ..[12] = -logicalRect.left * sampleScale
      ..[13] = -logicalRect.top * sampleScale
      ..[15] = 1.0;

    snapBuilder.pushClipRect(
      Rect.fromLTWH(0.0, 0.0, imgW.toDouble(), imgH.toDouble()),
      clipBehavior: ui.Clip.hardEdge,
    );
    snapBuilder.addPicture(Offset.zero, bgPic);
    snapBuilder.pushTransform(transform);
    addChildrenToScene(snapBuilder);
    snapBuilder.pop();
    snapBuilder.pop();

    final ui.Scene scene = snapBuilder.build();
    try {
      return scene.toImageSync(imgW, imgH);
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
      bgPic.dispose();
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
