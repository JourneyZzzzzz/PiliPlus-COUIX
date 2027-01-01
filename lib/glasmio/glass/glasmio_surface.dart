import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_backdrop.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/rendering.dart'
    show MatrixUtils, OffsetLayer, PipelineOwner, RenderBox, RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:material_ui/material_ui.dart';

/// Live geometry & optical state of an active magnifying control lens
/// (used by tab bars, segmented controls, and switches).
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

/// Universal Glasmio Liquid Glass surface.
///
/// - Inside a [GlasmioBackdropScope]: executes the unified dual-sampler GLSL
///   refraction + QuartzCore AIR `maxLuma`/`faceMatrix` shader on the same frame
///   with revision-cached backdrop captures.
/// - Outside a [GlasmioBackdropScope] (e.g. separate Flutter modal routes such
///   as AlertDialogs, PopupMenus, SmartDialog toasts, and BottomSheets): uses a
///   calibrated `BackdropFilter` + continuous specular rim fallback matching
///   the exact [material] recipe so modals automatically get Liquid Glass too.
class GlasmioSurface extends StatefulWidget {
  const GlasmioSurface({
    super.key,
    required this.cornerRadius,
    required this.child,
    this.material = GlasmioMaterialPreset.regularSmall,
    this.lens = GlasmioLensState.resting,
    this.pressProgress = 0.0,
    this.prominentTint,
    this.prominentOpacity = 0.78,
    this.disableGlass = false,
    this.primaryCapsule,
    this.secondaryCapsule,
    this.unionSmoothness = 0.0,
    this.transformScale = 1.0,
    this.opacity = 1.0,
  });

  final double cornerRadius;
  final Widget child;
  final GlasmioMaterialPreset material;
  final GlasmioLensState lens;
  final double pressProgress;
  final Color? prominentTint;
  final double prominentOpacity;
  final bool disableGlass;
  final Rect? primaryCapsule;
  final Rect? secondaryCapsule;
  final double unionSmoothness;
  final double transformScale;
  final double opacity;

  @override
  State<GlasmioSurface> createState() => _GlasmioSurfaceState();
}

class _GlasmioSurfaceState extends State<GlasmioSurface> {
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
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.of(context);
    final glasmio = GlasmioColors.of(context);
    final dark = scheme.brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final controller = GlasmioBackdropScope.maybeOf(context);
    final recipe = GlasmioMaterialRecipe.resolve(widget.material, dark: dark);

    final bool disabled = widget.disableGlass || reduced;
    final bool useImpellerLive =
        !disabled && GlasmioShaderRegistry.isImpellerLiveReady;
    final double clampedOpacity = widget.opacity.clamp(0.0, 1.0);
    final Widget fadedChild = clampedOpacity < 0.999
        ? Opacity(opacity: clampedOpacity, child: widget.child)
        : widget.child;

    // On non-Impeller backends, separate modal windows without an enclosing
    // GlasmioBackdropScope fall back to calibrated BackdropFilter. On Impeller,
    // ALL surfaces (including dialogs, toasts, and sheets) run live GPU Liquid Glass.
    if (controller == null && !useImpellerLive) {
      return _GlasmioModalBackdropFallback(
        cornerRadius: widget.cornerRadius,
        dark: dark,
        recipe: recipe,
        prominentTint: widget.prominentTint,
        prominentOpacity: widget.prominentOpacity,
        disableGlass: disabled,
        child: fadedChild,
      );
    }

    return _GlasmioSurfaceRenderWidget(
      controller: controller,
      cornerRadius: widget.cornerRadius,
      dark: dark,
      surfaceColor: glasmio.systemBackground,
      devicePixelRatio: dpr,
      pressProgress: widget.pressProgress,
      disableGlass: disabled,
      recipe: recipe,
      prominentTint: widget.prominentTint,
      prominentOpacity: widget.prominentOpacity,
      lens: widget.lens,
      primaryCapsule: widget.primaryCapsule,
      secondaryCapsule: widget.secondaryCapsule,
      unionSmoothness: widget.unionSmoothness,
      transformScale: widget.transformScale,
      surfaceOpacity: clampedOpacity,
      shaderVersion: GlasmioShaderRegistry.readyVersion.value,
      child: fadedChild,
    );
  }
}

class _GlasmioModalBackdropFallback extends StatelessWidget {
  const _GlasmioModalBackdropFallback({
    required this.cornerRadius,
    required this.dark,
    required this.recipe,
    required this.prominentTint,
    required this.prominentOpacity,
    required this.disableGlass,
    required this.child,
  });

  final double cornerRadius;
  final bool dark;
  final GlasmioMaterialRecipe recipe;
  final Color? prominentTint;
  final double prominentOpacity;
  final bool disableGlass;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = GlasmioShapes.continuous(cornerRadius);
    final Color baseColor = prominentTint != null
        ? prominentTint!.withValues(alpha: prominentOpacity)
        : (dark
              ? const Color(0xFF1C1C20)
              : const Color(0xFFFDFDFF))
            .withValues(alpha: disableGlass ? 0.96 : recipe.fallbackSurfaceAlpha);

    final Widget surface = DecoratedBox(
      decoration: ShapeDecoration(
        color: baseColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
          side: BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.08),
            width: 0.85,
          ),
        ),
      ),
      child: child,
    );

    if (disableGlass) {
      return ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: surface,
      );
    }

    final double sigma = (recipe.mainBlurSigma * 2.2).clamp(8.0, 20.0);
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: ui.TileMode.clamp,
        ),
        child: surface,
      ),
    );
  }
}

class _GlasmioSurfaceRenderWidget extends SingleChildRenderObjectWidget {
  const _GlasmioSurfaceRenderWidget({
    required this.controller,
    required this.cornerRadius,
    required this.dark,
    required this.surfaceColor,
    required this.devicePixelRatio,
    required this.pressProgress,
    required this.disableGlass,
    required this.recipe,
    required this.prominentTint,
    required this.prominentOpacity,
    required this.lens,
    required this.primaryCapsule,
    required this.secondaryCapsule,
    required this.unionSmoothness,
    required this.transformScale,
    required this.surfaceOpacity,
    required this.shaderVersion,
    required super.child,
  });

  final GlasmioBackdropController? controller;
  final double cornerRadius;
  final bool dark;
  final Color surfaceColor;
  final double devicePixelRatio;
  final double pressProgress;
  final bool disableGlass;
  final GlasmioMaterialRecipe recipe;
  final Color? prominentTint;
  final double prominentOpacity;
  final GlasmioLensState lens;
  final Rect? primaryCapsule;
  final Rect? secondaryCapsule;
  final double unionSmoothness;
  final double transformScale;
  final double surfaceOpacity;
  final int shaderVersion;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGlasmioSurface(
      controller: controller,
      cornerRadius: cornerRadius,
      dark: dark,
      surfaceColor: surfaceColor,
      devicePixelRatio: devicePixelRatio,
      pressProgress: pressProgress,
      disableGlass: disableGlass,
      recipe: recipe,
      prominentTint: prominentTint,
      prominentOpacity: prominentOpacity,
      lens: lens,
      primaryCapsule: primaryCapsule,
      secondaryCapsule: secondaryCapsule,
      unionSmoothness: unionSmoothness,
      transformScale: transformScale,
      surfaceOpacity: surfaceOpacity,
      shaderVersion: shaderVersion,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGlasmioSurface renderObject,
  ) {
    renderObject
      ..controller = controller
      ..cornerRadius = cornerRadius
      ..dark = dark
      ..surfaceColor = surfaceColor
      ..devicePixelRatio = devicePixelRatio
      ..pressProgress = pressProgress
      ..disableGlass = disableGlass
      ..recipe = recipe
      ..prominentTint = prominentTint
      ..prominentOpacity = prominentOpacity
      ..lens = lens
      ..primaryCapsule = primaryCapsule
      ..secondaryCapsule = secondaryCapsule
      ..unionSmoothness = unionSmoothness
      ..transformScale = transformScale
      ..surfaceOpacity = surfaceOpacity
      ..shaderVersion = shaderVersion;
  }
}

class _RenderGlasmioSurface extends RenderProxyBox {
  _RenderGlasmioSurface({
    required GlasmioBackdropController? controller,
    required double cornerRadius,
    required bool dark,
    required Color surfaceColor,
    required double devicePixelRatio,
    required double pressProgress,
    required bool disableGlass,
    required GlasmioMaterialRecipe recipe,
    required Color? prominentTint,
    required double prominentOpacity,
    required GlasmioLensState lens,
    required Rect? primaryCapsule,
    required Rect? secondaryCapsule,
    required double unionSmoothness,
    required double transformScale,
    required double surfaceOpacity,
    required int shaderVersion,
  }) : _controller = controller,
       _cornerRadius = cornerRadius,
       _dark = dark,
       _surfaceColor = surfaceColor,
       _devicePixelRatio = devicePixelRatio,
       _pressProgress = pressProgress,
       _disableGlass = disableGlass,
       _recipe = recipe,
       _prominentTint = prominentTint,
       _prominentOpacity = prominentOpacity,
       _lens = lens,
       _primaryCapsule = primaryCapsule,
       _secondaryCapsule = secondaryCapsule,
       _unionSmoothness = unionSmoothness,
       _transformScale = transformScale,
       _surfaceOpacity = surfaceOpacity,
       _shaderVersion = shaderVersion;

  GlasmioBackdropController? _controller;
  set controller(GlasmioBackdropController? value) {
    if (identical(_controller, value)) return;
    if (attached) {
      _controller?.unregisterConsumer(this, _onBackdropUpdated);
    }
    _controller = value;
    if (attached) {
      _controller?.registerConsumer(this, _onBackdropUpdated);
    }
    markNeedsCompositedLayerUpdate();
  }

  int _backdropWakeToken = 0;

  void _onBackdropUpdated() {
    if (attached) {
      _backdropWakeToken++;
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller?.registerConsumer(this, _onBackdropUpdated);
  }

  @override
  void detach() {
    _controller?.unregisterConsumer(this, _onBackdropUpdated);
    super.detach();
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

  GlasmioMaterialRecipe _recipe;
  set recipe(GlasmioMaterialRecipe value) {
    if (identical(_recipe, value)) return;
    _recipe = value;
    markNeedsCompositedLayerUpdate();
  }

  Color? _prominentTint;
  set prominentTint(Color? value) {
    if (_prominentTint == value) return;
    _prominentTint = value;
    markNeedsCompositedLayerUpdate();
  }

  double _prominentOpacity;
  set prominentOpacity(double value) {
    if (_prominentOpacity == value) return;
    _prominentOpacity = value;
    markNeedsCompositedLayerUpdate();
  }

  GlasmioLensState _lens;
  set lens(GlasmioLensState value) {
    if (_lens == value) return;
    _lens = value;
    markNeedsCompositedLayerUpdate();
  }

  Rect? _primaryCapsule;
  set primaryCapsule(Rect? value) {
    if (_primaryCapsule == value) return;
    _primaryCapsule = value;
    markNeedsCompositedLayerUpdate();
  }

  Rect? _secondaryCapsule;
  set secondaryCapsule(Rect? value) {
    if (_secondaryCapsule == value) return;
    _secondaryCapsule = value;
    markNeedsCompositedLayerUpdate();
  }

  double _unionSmoothness;
  set unionSmoothness(double value) {
    if (_unionSmoothness == value) return;
    _unionSmoothness = value;
    markNeedsCompositedLayerUpdate();
  }

  double _transformScale;
  set transformScale(double value) {
    if (_transformScale == value) return;
    _transformScale = value;
    markNeedsCompositedLayerUpdate();
  }

  double _surfaceOpacity;
  set surfaceOpacity(double value) {
    if (_surfaceOpacity == value) return;
    _surfaceOpacity = value;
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
    required covariant _GlasmioSurfaceLayer? oldLayer,
  }) {
    final nextLayer = oldLayer ?? _GlasmioSurfaceLayer();
    nextLayer
      ..ownerRenderBox = this
      ..onAsyncCaptureReady = _onBackdropUpdated
      ..controller = _controller
      ..size = size
      ..cornerRadius = _cornerRadius
      ..dark = _dark
      ..surfaceColor = _surfaceColor
      ..devicePixelRatio = _devicePixelRatio
      ..pressProgress = _pressProgress
      ..disableGlass = _disableGlass
      ..recipe = _recipe
      ..prominentTint = _prominentTint
      ..prominentOpacity = _prominentOpacity
      ..lens = _lens
      ..primaryCapsule = _primaryCapsule
      ..secondaryCapsule = _secondaryCapsule
      ..unionSmoothness = _unionSmoothness
      ..transformScale = _transformScale
      ..surfaceOpacity = _surfaceOpacity
      ..backdropWakeToken = _backdropWakeToken
      ..shaderVersion = _shaderVersion;
    return nextLayer;
  }
}

class _BackdropCaptureResult {
  const _BackdropCaptureResult({
    required this.images,
    required this.captureOrigin,
    required this.captureSize,
    required this.surfaceScale,
  });

  final GlasmioDualBackdropImages images;
  final Offset captureOrigin;
  final Size captureSize;
  final Offset surfaceScale;
}

class _GlasmioSurfaceLayer extends OffsetLayer {
  _GlasmioSurfaceLayer() {
    GlasmioBackdropRegistry.registerSurfaceTrimCallback(_onTrimMemory);
  }

  static const double _kBackdropPadding = 44.0;
  static const double _kLensSnapshotPadding = 32.0;

  RenderBox? _ownerRenderBox;
  set ownerRenderBox(RenderBox? value) => _ownerRenderBox = value;

  VoidCallback? _onAsyncCaptureReady;
  set onAsyncCaptureReady(VoidCallback? value) => _onAsyncCaptureReady = value;

  GlasmioBackdropController? _controller;
  set controller(GlasmioBackdropController? value) {
    if (identical(_controller, value)) return;
    _controller = value;
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  Size _size = Size.zero;
  set size(Size value) {
    if (_size == value) return;
    _size = value;
    _markBackdropCacheDirty();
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
    _markBackdropCacheDirty();
    markNeedsAddToScene();
  }

  Color _surfaceColor = Colors.white;
  set surfaceColor(Color value) {
    if (_surfaceColor == value) return;
    _surfaceColor = value;
    _markBackdropCacheDirty();
    markNeedsAddToScene();
  }

  double _devicePixelRatio = 1.0;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    _markBackdropCacheDirty();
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

  GlasmioMaterialRecipe _recipe = GlasmioMaterialRecipe.resolve(
    GlasmioMaterialPreset.regularSmall,
    dark: false,
  );
  set recipe(GlasmioMaterialRecipe value) {
    if (identical(_recipe, value)) return;
    if (_recipe.mainBlurSigma != value.mainBlurSigma ||
        _recipe.fillBlurSigma != value.fillBlurSigma) {
      _markBackdropCacheDirty();
    }
    _recipe = value;
    markNeedsAddToScene();
  }

  Color? _prominentTint;
  set prominentTint(Color? value) {
    if (_prominentTint == value) return;
    _prominentTint = value;
    markNeedsAddToScene();
  }

  double _prominentOpacity = 0.78;
  set prominentOpacity(double value) {
    if (_prominentOpacity == value) return;
    _prominentOpacity = value;
    markNeedsAddToScene();
  }

  GlasmioLensState _lens = GlasmioLensState.resting;
  set lens(GlasmioLensState value) {
    if (_lens == value) return;
    _lens = value;
    markNeedsAddToScene();
  }

  Rect? _primaryCapsule;
  set primaryCapsule(Rect? value) {
    if (_primaryCapsule == value) return;
    _primaryCapsule = value;
    markNeedsAddToScene();
  }

  Rect? _secondaryCapsule;
  set secondaryCapsule(Rect? value) {
    if (_secondaryCapsule == value) return;
    _secondaryCapsule = value;
    markNeedsAddToScene();
  }

  double _unionSmoothness = 0.0;
  set unionSmoothness(double value) {
    if (_unionSmoothness == value) return;
    _unionSmoothness = value;
    markNeedsAddToScene();
  }

  double _transformScale = 1.0;
  set transformScale(double value) {
    if (_transformScale == value) return;
    _transformScale = value;
    markNeedsAddToScene();
  }

  double _surfaceOpacity = 1.0;
  set surfaceOpacity(double value) {
    if (_surfaceOpacity == value) return;
    _surfaceOpacity = value;
    markNeedsAddToScene();
  }

  int _backdropWakeToken = 0;
  set backdropWakeToken(int value) {
    if (_backdropWakeToken == value) return;
    _backdropWakeToken = value;
    markNeedsAddToScene();
  }

  int _shaderVersion = 0;
  set shaderVersion(int value) {
    if (_shaderVersion == value) return;
    _shaderVersion = value;
    markNeedsAddToScene();
  }

  // Reusable Impeller live GPU shaders & engine layers (disposed in dispose()).
  ui.FragmentProgram? _impellerBarProgramRef;
  ui.FragmentShader? _impellerBarShader;
  ui.FragmentProgram? _impellerLensProgramRef;
  ui.FragmentShader? _impellerLensShader;
  ui.ClipPathEngineLayer? _impellerBlurClipLayer;
  ui.BackdropFilterEngineLayer? _impellerBlurBackdropLayer;
  ui.ClipRectEngineLayer? _impellerClipLayer;
  ui.BackdropFilterEngineLayer? _impellerBarBackdropLayer;
  ui.ClipRectEngineLayer? _impellerLensClipLayer;
  ui.BackdropFilterEngineLayer? _impellerLensBackdropLayer;

  @override
  bool get alwaysNeedsAddToScene =>
      !_disableGlass && GlasmioShaderRegistry.isImpellerLiveReady;

  GlasmioDualBackdropImages? _cachedBackdropImages;
  int _cachedRevision = -1;
  int _lastCaptureUs = 0;
  Rect? _cachedCaptureRect;
  Offset _cachedCaptureOrigin = Offset.zero;
  Offset _cachedSurfaceScale = const Offset(1.0, 1.0);
  bool _localCaptureInFlight = false;
  bool _disposed = false;
  Timer? _localTrailingTimer;

  // Coalesced async recapture cadence (~30Hz) for per-surface local captures;
  // scrolling runs at full 120Hz with zero blocking and snaps via trailing timer.
  static const int _kMinRecaptureIntervalUs = 33000;
  static const double _kMaxSharedUnionArea = 320000.0;

  ui.Picture? _lastBarPicture;
  ui.Picture? _lastLensPicture;

  // Memoization signature for `_lastBarPicture` so steady/throttled frames
  // reuse the recorded SkPicture without re-allocating FragmentShader or
  // re-uploading 37 uniforms on every 120Hz composite tick.
  bool _lastBarIsFallback = false;
  GlasmioDualBackdropImages? _lastBarImages;
  Offset _lastBarCaptureOrigin = Offset.zero;
  Size _lastBarCaptureSize = Size.zero;
  Offset _lastBarSurfaceScale = const Offset(1.0, 1.0);
  Size _lastBarSize = Size.zero;
  double _lastBarCornerRadius = -1.0;
  bool _lastBarDark = false;
  double _lastBarPressProgress = -1.0;
  double _lastBarDpr = -1.0;
  GlasmioMaterialRecipe? _lastBarRecipe;
  Color? _lastBarTint;
  double _lastBarProminentOpacity = -1.0;
  Rect? _lastBarPrimaryCapsule;
  Rect? _lastBarSecondaryCapsule;
  double _lastBarUnionSmoothness = -1.0;
  int _lastBarShaderVersion = -1;

  void _disposePictureDeferred(ui.Picture? pic) {
    if (pic == null) return;
    if (_disposed ||
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      pic.dispose();
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) => pic.dispose());
    }
  }

  void _clearBarPictureCache() {
    final old = _lastBarPicture;
    _lastBarPicture = null;
    _lastBarImages = null;
    _lastBarRecipe = null;
    _lastBarSize = Size.zero;
    _disposePictureDeferred(old);
  }

  void _onTrimMemory() {
    if (_disposed) return;
    _clearBarPictureCache();
    final oldLens = _lastLensPicture;
    _lastLensPicture = null;
    _disposePictureDeferred(oldLens);
    _invalidateBackdropCache();
    markNeedsAddToScene();
  }

  bool _matchesGlassCache(_BackdropCaptureResult capture) {
    return _lastBarPicture != null &&
        !_lastBarIsFallback &&
        identical(_lastBarImages, capture.images) &&
        _lastBarCaptureOrigin == capture.captureOrigin &&
        _lastBarCaptureSize == capture.captureSize &&
        _lastBarSurfaceScale == capture.surfaceScale &&
        _lastBarSize == _size &&
        _lastBarCornerRadius == _cornerRadius &&
        _lastBarDark == _dark &&
        _lastBarPressProgress == _pressProgress &&
        _lastBarDpr == _devicePixelRatio &&
        identical(_lastBarRecipe, _recipe) &&
        _lastBarTint == _prominentTint &&
        _lastBarProminentOpacity == _prominentOpacity &&
        _lastBarPrimaryCapsule == _primaryCapsule &&
        _lastBarSecondaryCapsule == _secondaryCapsule &&
        _lastBarUnionSmoothness == _unionSmoothness &&
        _lastBarShaderVersion == _shaderVersion;
  }

  bool _matchesFallbackCache() {
    return _lastBarPicture != null &&
        _lastBarIsFallback &&
        _lastBarSize == _size &&
        _lastBarCornerRadius == _cornerRadius &&
        _lastBarDark == _dark &&
        _lastBarTint == _prominentTint &&
        _lastBarProminentOpacity == _prominentOpacity &&
        _lastBarPrimaryCapsule == _primaryCapsule &&
        _lastBarSecondaryCapsule == _secondaryCapsule;
  }

  // Marks local cached backdrop stale WITHOUT disposing it so the surface
  // keeps rendering valid glass (never flashing opaque white fallback) until
  // the replacement async capture arrives.
  void _markBackdropCacheDirty() {
    _cachedRevision = -1;
    _cachedCaptureRect = null;
  }

  void _invalidateBackdropCache() {
    _localTrailingTimer?.cancel();
    _localTrailingTimer = null;
    final old = _cachedBackdropImages;
    _cachedBackdropImages = null;
    _cachedRevision = -1;
    _cachedCaptureRect = null;
    if (old != null) {
      if (_disposed ||
          SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
        old.dispose();
      } else {
        SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    GlasmioBackdropRegistry.unregisterSurfaceTrimCallback(_onTrimMemory);
    _localTrailingTimer?.cancel();
    _localTrailingTimer = null;
    _cachedBackdropImages?.dispose();
    _cachedBackdropImages = null;
    _lastBarPicture?.dispose();
    _lastBarPicture = null;
    _lastBarImages = null;
    _lastBarRecipe = null;
    _lastLensPicture?.dispose();
    _lastLensPicture = null;
    _impellerBarShader?.dispose();
    _impellerBarShader = null;
    _impellerBarProgramRef = null;
    _impellerLensShader?.dispose();
    _impellerLensShader = null;
    _impellerLensProgramRef = null;
    _impellerBlurClipLayer = null;
    _impellerBlurBackdropLayer = null;
    _impellerClipLayer = null;
    _impellerBarBackdropLayer = null;
    _impellerLensClipLayer = null;
    _impellerLensBackdropLayer = null;
    _ownerRenderBox = null;
    _onAsyncCaptureReady = null;
    super.dispose();
  }

  ui.Path _buildImpellerBlurClipPath() {
    final Rect primary = _primaryCapsule ?? (Offset.zero & _size);
    final double rPrimary = math.min(
      _cornerRadius,
      math.min(primary.width, primary.height) * 0.5,
    );
    final ui.Path path = GlasmioShapes.continuous(rPrimary).getOuterPath(primary);

    final Rect? secondary = _secondaryCapsule;
    if (secondary != null && secondary.width > 0.5 && secondary.height > 0.5) {
      final double rSecondary = math.min(
        _cornerRadius,
        math.min(secondary.width, secondary.height) * 0.5,
      );
      path.addPath(
        GlasmioShapes.continuous(rSecondary).getOuterPath(secondary),
        Offset.zero,
      );
      // Cover the smooth-union liquid neck bridge when capsules fuse.
      if (_unionSmoothness > 0.5) {
        final double bridgeLeft = math.min(primary.right, secondary.right) - 6.0;
        final double bridgeRight = math.max(primary.left, secondary.left) + 6.0;
        if (bridgeRight > bridgeLeft) {
          final double top = math.min(primary.top, secondary.top);
          final double bottom = math.max(primary.bottom, secondary.bottom);
          path.addRect(Rect.fromLTRB(bridgeLeft, top, bridgeRight, bottom));
        }
      }
    }
    return path;
  }

  void _addImpellerLiveToScene(
    ui.SceneBuilder builder,
    ui.FragmentProgram barProgram,
  ) {
    final double surfaceOpacity = _surfaceOpacity.clamp(0.0, 1.0);
    if (surfaceOpacity <= 0.002) {
      _impellerBlurClipLayer = null;
      _impellerBlurBackdropLayer = null;
      _impellerClipLayer = null;
      _impellerBarBackdropLayer = null;
      _impellerLensClipLayer = null;
      _impellerLensBackdropLayer = null;
      addChildrenToScene(builder);
      return;
    }

    final RenderBox? owner = _ownerRenderBox;
    if (owner == null || !owner.attached || !owner.hasSize) {
      addChildrenToScene(builder);
      return;
    }

    Rect globalRect;
    try {
      final Matrix4 transform = owner.getTransformTo(null);
      globalRect = MatrixUtils.transformRect(transform, Offset.zero & _size);
    } catch (_) {
      addChildrenToScene(builder);
      return;
    }

    if (!globalRect.left.isFinite ||
        !globalRect.top.isFinite ||
        globalRect.width <= 0.5 ||
        globalRect.height <= 0.5) {
      addChildrenToScene(builder);
      return;
    }

    final double dpr = _devicePixelRatio;
    final double originPxX = globalRect.left * dpr;
    final double originPxY = globalRect.top * dpr;
    final double scalePxX = (globalRect.width / _size.width) * dpr;
    final double scalePxY = (globalRect.height / _size.height) * dpr;

    if (!identical(_impellerBarProgramRef, barProgram)) {
      _impellerBarShader?.dispose();
      _impellerBarShader = barProgram.fragmentShader();
      _impellerBarProgramRef = barProgram;
    }
    final ui.FragmentShader barShader = _impellerBarShader!;
    final Color? tint = _prominentTint;

    // Slots 0, 1 (uTextureSize) & Sampler 0 (uBackdrop) are auto-injected by Impeller.
    barShader
      // Slot 2, 3: uSurfaceOriginPx
      ..setFloat(2, originPxX)
      ..setFloat(3, originPxY)
      // Slot 4, 5: uSurfaceScalePx
      ..setFloat(4, scalePxX)
      ..setFloat(5, scalePxY)
      // Slot 6, 7: uLogicalSize
      ..setFloat(6, _size.width)
      ..setFloat(7, _size.height)
      // Slot 8: uCornerRadius
      ..setFloat(8, _cornerRadius)
      // Slot 9: uDark
      ..setFloat(9, _dark ? 1.0 : 0.0)
      // Slot 10: uPressProgress
      ..setFloat(10, _pressProgress.clamp(0.0, 1.0))
      // Slot 11: uDpr
      ..setFloat(11, dpr)
      // Slot 12..15: uMaterialParams
      ..setFloat(12, _recipe.saturation)
      ..setFloat(13, _recipe.blackPoint)
      ..setFloat(14, _recipe.whitePoint)
      ..setFloat(15, _recipe.faceFillAlpha)
      // Slot 16..19: uOpticalParams
      ..setFloat(16, _recipe.luminanceRollOff)
      ..setFloat(17, _recipe.outerOpacity)
      ..setFloat(18, _recipe.clearFraction)
      ..setFloat(19, _recipe.refractionScale)
      // Slot 20..23: uBlurAndOpacity (fillDarken, surfaceOpacity, fillLighten, fillNormal)
      ..setFloat(20, _recipe.fillDarken)
      ..setFloat(21, surfaceOpacity)
      ..setFloat(22, _recipe.fillLighten)
      ..setFloat(23, _recipe.fillNormal)
      // Slot 24..27: uTintColor
      ..setFloat(24, tint != null ? tint.r : 0.0)
      ..setFloat(25, tint != null ? tint.g : 0.0)
      ..setFloat(26, tint != null ? tint.b : 0.0)
      ..setFloat(27, tint != null ? _prominentOpacity.clamp(0.0, 1.0) : 0.0)
      // Slot 28..31: uPrimaryCapsule
      ..setFloat(28, _primaryCapsule?.center.dx ?? 0.0)
      ..setFloat(29, _primaryCapsule?.center.dy ?? 0.0)
      ..setFloat(30, _primaryCapsule?.width ?? 0.0)
      ..setFloat(31, _primaryCapsule?.height ?? 0.0)
      // Slot 32..35: uSecondaryCapsule
      ..setFloat(32, _secondaryCapsule?.center.dx ?? 0.0)
      ..setFloat(33, _secondaryCapsule?.center.dy ?? 0.0)
      ..setFloat(34, _secondaryCapsule?.width ?? 0.0)
      ..setFloat(35, _secondaryCapsule?.height ?? 0.0)
      // Slot 36: uUnionSmoothness
      ..setFloat(36, _unionSmoothness.clamp(0.0, 64.0));

    // Share one GPU FlipBackdrop across Pass 1 hardware Gaussian blurs within a
    // GlasmioBackdropHost scope, then run Pass 2 (live 4-tap bilinear refraction
    // + chromatic bevel + QuartzCore AIR tone mapping) directly over the
    // dot-free hardware-blurred interior without triggering ImageFilter.compose
    // blur-padding coordinate offsets.
    final int? scopedBackdropId =
        _controller != null ? identityHashCode(_controller) : null;
    final double effectiveSigma =
        (_recipe.mainBlurSigma * surfaceOpacity).clamp(0.0, 24.0);
    final bool useHardwareBlurPass = effectiveSigma > 0.25;

    if (useHardwareBlurPass) {
      _impellerBlurClipLayer = builder.pushClipPath(
        _buildImpellerBlurClipPath(),
        clipBehavior: ui.Clip.antiAlias,
        oldLayer: _impellerBlurClipLayer,
      );
      _impellerBlurBackdropLayer = builder.pushBackdropFilter(
        ui.ImageFilter.blur(
          sigmaX: effectiveSigma,
          sigmaY: effectiveSigma,
          tileMode: ui.TileMode.clamp,
        ),
        oldLayer: _impellerBlurBackdropLayer,
        backdropId: scopedBackdropId,
      );
      builder.pop();
      builder.pop();
    } else {
      _impellerBlurClipLayer = null;
      _impellerBlurBackdropLayer = null;
    }

    _impellerClipLayer = builder.pushClipRect(
      Offset.zero & _size,
      clipBehavior: ui.Clip.hardEdge,
      oldLayer: _impellerClipLayer,
    );
    _impellerBarBackdropLayer = builder.pushBackdropFilter(
      ui.ImageFilter.shader(barShader),
      oldLayer: _impellerBarBackdropLayer,
      backdropId: useHardwareBlurPass ? null : scopedBackdropId,
    );
    addChildrenToScene(builder);
    builder.pop();
    builder.pop();

    // Real-time GPU magnifying droplet lens (zero toImageSync!).
    final ui.FragmentProgram? lensProgram =
        GlasmioShaderRegistry.impellerLensProgram;
    if (lensProgram != null &&
        _lens.lift > 0.005 &&
        _lens.width > 2.0 &&
        _lens.height > 2.0) {
      if (!identical(_impellerLensProgramRef, lensProgram)) {
        _impellerLensShader?.dispose();
        _impellerLensShader = lensProgram.fragmentShader();
        _impellerLensProgramRef = lensProgram;
      }
      final ui.FragmentShader lensShader = _impellerLensShader!;
      lensShader
        // Slot 2, 3: uSurfaceOriginPx
        ..setFloat(2, originPxX)
        ..setFloat(3, originPxY)
        // Slot 4, 5: uSurfaceScalePx
        ..setFloat(4, scalePxX)
        ..setFloat(5, scalePxY)
        // Slot 6, 7: uLensCenter
        ..setFloat(6, _lens.centerX)
        ..setFloat(7, _lens.centerY)
        // Slot 8, 9: uLensSize
        ..setFloat(8, _lens.width)
        ..setFloat(9, _lens.height)
        // Slot 10: uLift
        ..setFloat(10, _lens.lift.clamp(0.0, 1.0))
        // Slot 11: uDark
        ..setFloat(11, _dark ? 1.0 : 0.0)
        // Slot 12: uDpr
        ..setFloat(12, dpr)
        // Slot 13: uVelocity
        ..setFloat(13, _lens.velocity.clamp(-1.0, 1.0));

      final Rect lensClip = Rect.fromCenter(
        center: Offset(_lens.centerX, _lens.centerY),
        width: _lens.width + 44.0,
        height: _lens.height + 44.0,
      );
      _impellerLensClipLayer = builder.pushClipRect(
        lensClip,
        clipBehavior: ui.Clip.hardEdge,
        oldLayer: _impellerLensClipLayer,
      );
      _impellerLensBackdropLayer = builder.pushBackdropFilter(
        ui.ImageFilter.shader(lensShader),
        oldLayer: _impellerLensBackdropLayer,
      );
      builder.pop();
      builder.pop();
    } else {
      _impellerLensClipLayer = null;
      _impellerLensBackdropLayer = null;
    }
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );

    final bool validSize = _size.width > 1.0 && _size.height > 1.0;

    // Fast path: True same-frame Impeller GPU BackdropFilter(ImageFilter.shader).
    final ui.FragmentProgram? impellerBarProgram =
        GlasmioShaderRegistry.impellerBarProgram;
    if (validSize &&
        !_disableGlass &&
        ui.ImageFilter.isShaderFilterSupported &&
        impellerBarProgram != null) {
      _addImpellerLiveToScene(builder, impellerBarProgram);
      builder.pop();
      return;
    }

    // Never re-run glass backdrop capture or shader recording when an enclosing
    // GlasmioBackdropSource (e.g. MainApp) is snapshotting children beneath a
    // sibling navigation pill.
    if (GlasmioBackdropCaptureGuard.isCapturing) {
      if (_lastBarPicture != null) {
        builder.addPicture(Offset.zero, _lastBarPicture!);
      }
      addChildrenToScene(builder);
      builder.pop();
      return;
    }

    final ui.FragmentProgram? barProgram = GlasmioShaderRegistry.barProgram;
    final ui.FragmentProgram? lensProgram = GlasmioShaderRegistry.lensProgram;

    ui.Picture? barPicture;
    if (validSize) {
      _BackdropCaptureResult? capture;
      if (!_disableGlass && barProgram != null) {
        capture = _resolveBackdropCapture();
      }
      if (capture != null && barProgram != null) {
        if (_matchesGlassCache(capture)) {
          barPicture = _lastBarPicture;
        } else {
          final ui.Picture recorded = _recordGlassPicture(barProgram, capture);
          _disposePictureDeferred(_lastBarPicture);
          _lastBarPicture = recorded;
          _lastBarIsFallback = false;
          _lastBarImages = capture.images;
          _lastBarCaptureOrigin = capture.captureOrigin;
          _lastBarCaptureSize = capture.captureSize;
          _lastBarSurfaceScale = capture.surfaceScale;
          _lastBarSize = _size;
          _lastBarCornerRadius = _cornerRadius;
          _lastBarDark = _dark;
          _lastBarPressProgress = _pressProgress;
          _lastBarDpr = _devicePixelRatio;
          _lastBarRecipe = _recipe;
          _lastBarTint = _prominentTint;
          _lastBarProminentOpacity = _prominentOpacity;
          _lastBarPrimaryCapsule = _primaryCapsule;
          _lastBarSecondaryCapsule = _secondaryCapsule;
          _lastBarUnionSmoothness = _unionSmoothness;
          _lastBarShaderVersion = _shaderVersion;
          barPicture = recorded;
        }
      } else {
        if (_matchesFallbackCache()) {
          barPicture = _lastBarPicture;
        } else {
          final ui.Picture recorded = _recordFallbackPicture();
          _disposePictureDeferred(_lastBarPicture);
          _lastBarPicture = recorded;
          _lastBarIsFallback = true;
          _lastBarImages = null;
          _lastBarRecipe = null;
          _lastBarSize = _size;
          _lastBarCornerRadius = _cornerRadius;
          _lastBarDark = _dark;
          _lastBarTint = _prominentTint;
          _lastBarProminentOpacity = _prominentOpacity;
          _lastBarPrimaryCapsule = _primaryCapsule;
          _lastBarSecondaryCapsule = _secondaryCapsule;
          barPicture = recorded;
        }
      }
      builder.addPicture(Offset.zero, barPicture!);
    }

    addChildrenToScene(builder);

    if (validSize &&
        !_disableGlass &&
        lensProgram != null &&
        _lens.lift > 0.005 &&
        _lens.width > 2.0 &&
        _lens.height > 2.0) {
      final _LensSnapshot? barSnapshot = _captureContentForLens(barPicture);
      if (barSnapshot != null) {
        try {
          final ui.Picture lensPicture = _recordLensPicture(
            lensProgram,
            barSnapshot,
          );
          _disposePictureDeferred(_lastLensPicture);
          _lastLensPicture = lensPicture;
          builder.addPicture(Offset.zero, lensPicture);
        } finally {
          barSnapshot.image.dispose();
        }
      }
    } else if (_lastLensPicture != null) {
      _disposePictureDeferred(_lastLensPicture);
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

    final Rect? surfaceRect = controller.rectInBackdrop(owner, _size);
    if (surfaceRect == null || surfaceRect.isEmpty) return null;

    final Size hostSize = controller.backdropSize;
    if (hostSize.width <= 1.0 || hostSize.height <= 1.0) return null;

    if (!surfaceRect.overlaps(Offset.zero & hostSize)) {
      return null;
    }

    final Rect desired = surfaceRect.inflate(_kBackdropPadding);
    final Rect captureRect = Rect.fromLTRB(
      desired.left.clamp(0.0, hostSize.width),
      desired.top.clamp(0.0, hostSize.height),
      desired.right.clamp(0.0, hostSize.width),
      desired.bottom.clamp(0.0, hostSize.height),
    );
    if (captureRect.width <= 1.0 || captureRect.height <= 1.0) return null;

    final Offset surfaceScale = Offset(
      (_size.width > 0.001 ? surfaceRect.width / _size.width : 1.0).clamp(
        0.05,
        8.0,
      ),
      (_size.height > 0.001 ? surfaceRect.height / _size.height : 1.0).clamp(
        0.05,
        8.0,
      ),
    );

    // Unified shared-band async capture path for all Liquid Glass presets
    // (including crystal-clear 0.55–1.2pt recipes): sibling pills in the same
    // chrome band share one crisp, flicker-free offscreen capture with zero
    // opaque-white fallback flashes on resize or interaction.
    final Rect? sharedRect = controller.computeSharedCaptureRect(
      surfaceRect,
      padding: _kBackdropPadding,
    );
    if (sharedRect != null &&
        sharedRect.width * sharedRect.height <= _kMaxSharedUnionArea) {
      final GlasmioDualBackdropImages? shared = controller
          .resolveSharedBackdrop(
            surfaceRect: surfaceRect,
            sharedCaptureRect: sharedRect,
            mainBlurSigmaLogical: _recipe.mainBlurSigma,
            fillBlurSigmaLogical: _recipe.fillBlurSigma,
            surfaceColor: _surfaceColor,
            devicePixelRatio: _devicePixelRatio,
          );
      if (shared != null) {
        return _BackdropCaptureResult(
          images: shared,
          captureOrigin:
              surfaceRect.topLeft - shared.capturedLogicalRect.topLeft,
          captureSize: shared.capturedLogicalSize,
          surfaceScale: surfaceScale,
        );
      }
      return null;
    }

    // Per-surface non-blocking async fallback (only when a band exceeds
    // _kMaxSharedUnionArea).
    final int revision = controller.contentRevision;
    final Offset captureOrigin = surfaceRect.topLeft - captureRect.topLeft;

    final bool geometryMatch =
        _cachedBackdropImages != null &&
        _cachedCaptureRect != null &&
        (_cachedCaptureRect!.left - captureRect.left).abs() < 0.25 &&
        (_cachedCaptureRect!.top - captureRect.top).abs() < 0.25 &&
        (_cachedCaptureRect!.width - captureRect.width).abs() < 0.25 &&
        (_cachedCaptureRect!.height - captureRect.height).abs() < 0.25 &&
        (_cachedSurfaceScale.dx - surfaceScale.dx).abs() < 0.002 &&
        (_cachedSurfaceScale.dy - surfaceScale.dy).abs() < 0.002;

    final int nowUs = DateTime.now().microsecondsSinceEpoch;
    final bool needsRecapture =
        !geometryMatch || _cachedRevision != revision;

    if (needsRecapture && !_localCaptureInFlight) {
      final int elapsedUs = nowUs - _lastCaptureUs;
      if (geometryMatch && elapsedUs < _kMinRecaptureIntervalUs) {
        if (_localTrailingTimer == null) {
          final int waitUs = (_kMinRecaptureIntervalUs - elapsedUs) + 2000;
          _localTrailingTimer = Timer(Duration(microseconds: waitUs), () {
            _localTrailingTimer = null;
            if (!_disposed) _onAsyncCaptureReady?.call();
          });
        }
      } else {
        _localTrailingTimer?.cancel();
        _localTrailingTimer = null;

        final double sampleScale = _recipe.mainBlurSigma <= 1.5
            ? (_devicePixelRatio * 0.45).clamp(0.85, 1.35)
            : (_devicePixelRatio * 0.38).clamp(0.70, 1.15);
        final Future<GlasmioDualBackdropImages?>? future = controller
            .captureDualBackdropAsync(
              logicalRect: captureRect,
              sampleScale: sampleScale,
              mainBlurSigmaLogical: _recipe.mainBlurSigma,
              fillBlurSigmaLogical: _recipe.fillBlurSigma,
              surfaceColor: _surfaceColor,
            );
        if (future != null) {
          _localCaptureInFlight = true;
          _lastCaptureUs = nowUs;
          final Rect targetRect = captureRect;
          final Offset targetOrigin = captureOrigin;
          final Offset targetScale = surfaceScale;
          unawaited(
            future.then((captured) {
              _localCaptureInFlight = false;
              if (_disposed) {
                captured?.dispose();
                return;
              }
              if (captured == null) return;
              final GlasmioDualBackdropImages? old = _cachedBackdropImages;
              _cachedBackdropImages = captured;
              _cachedRevision = revision;
              _cachedCaptureRect = targetRect;
              _cachedCaptureOrigin = targetOrigin;
              _cachedSurfaceScale = targetScale;
              if (old != null) {
                SchedulerBinding.instance.addPostFrameCallback((_) {
                  old.dispose();
                });
              }
              _onAsyncCaptureReady?.call();
            }),
          );
        }
      }
    }

    if (_cachedBackdropImages != null) {
      return _BackdropCaptureResult(
        images: _cachedBackdropImages!,
        captureOrigin: _cachedCaptureOrigin,
        captureSize: _cachedBackdropImages!.capturedLogicalSize,
        surfaceScale: _cachedSurfaceScale,
      );
    }
    return null;
  }

  ui.Picture _recordGlassPicture(
    ui.FragmentProgram program,
    _BackdropCaptureResult capture,
  ) {
    final tint = _prominentTint;
    final ui.FragmentShader shader = program.fragmentShader()
      // Slot 0, 1: uSize
      ..setFloat(0, _size.width)
      ..setFloat(1, _size.height)
      // Slot 2, 3: uCaptureOrigin
      ..setFloat(2, capture.captureOrigin.dx)
      ..setFloat(3, capture.captureOrigin.dy)
      // Slot 4, 5: uCaptureSize (exact pixel-backed logical extent)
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
      // Slot 10..13: uMaterialParams (sat, blackPt, whitePt, faceFillAlpha)
      ..setFloat(10, _recipe.saturation)
      ..setFloat(11, _recipe.blackPoint)
      ..setFloat(12, _recipe.whitePoint)
      ..setFloat(13, _recipe.faceFillAlpha)
      // Slot 14..17: uOpticalParams (lumRollOff, outerOpacity, clearFraction, refractScale)
      ..setFloat(14, _recipe.luminanceRollOff)
      ..setFloat(15, _recipe.outerOpacity)
      ..setFloat(16, _recipe.clearFraction)
      ..setFloat(17, _recipe.refractionScale)
      // Slot 18..21: uFillWeights (fillDarken, fillLighten, fillNormal, reserved)
      ..setFloat(18, _recipe.fillDarken)
      ..setFloat(19, _recipe.fillLighten)
      ..setFloat(20, _recipe.fillNormal)
      ..setFloat(21, 0.0)
      // Slot 22..25: uTintColor (r, g, b, opacity)
      ..setFloat(22, tint != null ? tint.r : 0.0)
      ..setFloat(23, tint != null ? tint.g : 0.0)
      ..setFloat(24, tint != null ? tint.b : 0.0)
      ..setFloat(25, tint != null ? _prominentOpacity.clamp(0.0, 1.0) : 0.0)
      // Slot 26..29: uPrimaryCapsule (cx, cy, w, h)
      ..setFloat(26, _primaryCapsule?.center.dx ?? 0.0)
      ..setFloat(27, _primaryCapsule?.center.dy ?? 0.0)
      ..setFloat(28, _primaryCapsule?.width ?? 0.0)
      ..setFloat(29, _primaryCapsule?.height ?? 0.0)
      // Slot 30..33: uSecondaryCapsule (cx, cy, w, h)
      ..setFloat(30, _secondaryCapsule?.center.dx ?? 0.0)
      ..setFloat(31, _secondaryCapsule?.center.dy ?? 0.0)
      ..setFloat(32, _secondaryCapsule?.width ?? 0.0)
      ..setFloat(33, _secondaryCapsule?.height ?? 0.0)
      // Slot 34: uUnionSmoothness
      ..setFloat(34, _unionSmoothness.clamp(0.0, 64.0))
      // Slot 35, 36: uSurfaceScale
      ..setFloat(35, capture.surfaceScale.dx)
      ..setFloat(36, capture.surfaceScale.dy)
      // Samplers: 0 = main optical blur, 1 = wider 8pt blur-fill buffer
      ..setImageSampler(0, capture.images.mainBlur)
      ..setImageSampler(1, capture.images.fillBlur);

    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & _size,
      Paint()..shader = shader,
    );
    final ui.Picture picture = recorder.endRecording();
    shader.dispose();
    return picture;
  }

  ui.Picture _recordFallbackPicture() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final fillColor = _prominentTint != null
        ? _prominentTint!.withValues(alpha: _prominentOpacity)
        : (_dark ? const Color(0xCC242428) : const Color(0xF2FFFFFF));
    final fillPaint = Paint()..color = fillColor;
    final innerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: _dark ? 0.20 : 0.88);
    final outerEdgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = _dark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.black.withValues(alpha: 0.04);

    void drawCapsule(Rect rect) {
      final double r = _cornerRadius.clamp(
        0.0,
        (rect.width < rect.height ? rect.width : rect.height) * 0.5,
      );
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(r));
      canvas
        ..drawRRect(rrect, fillPaint)
        ..drawRRect(rrect.deflate(0.8), innerRimPaint)
        ..drawRRect(rrect.deflate(0.35), outerEdgePaint);
    }

    drawCapsule(_primaryCapsule ?? (Offset.zero & _size));
    final secondary = _secondaryCapsule;
    if (secondary != null && secondary.width > 0.5 && secondary.height > 0.5) {
      drawCapsule(secondary);
    }
    return recorder.endRecording();
  }

  _LensSnapshot? _captureContentForLens(ui.Picture? barGlassPicture) {
    const double pad = _kLensSnapshotPadding;
    final double snapW = _size.width + pad * 2.0;
    final double snapH = _size.height + pad * 2.0;
    // Crisp bounded snapshot (capped to 768px) keeps droplet magnification
    // smooth at 120/144Hz on 3x-4x DPR displays without stalling the UI thread.
    final double maxScale = (768.0 / (snapW > snapH ? snapW : snapH)).clamp(
      1.0,
      2.2,
    );
    final double scale = _devicePixelRatio.clamp(1.25, maxScale);
    final int imgW = (snapW * scale).ceil().clamp(1, 768);
    final int imgH = (snapH * scale).ceil().clamp(1, 768);
    final Size actualLogicalSize = Size(imgW / scale, imgH / scale);

    ui.Picture? backdropFillPicture;
    ui.Image? rawOverhangBg;
    final controller = _controller;
    final owner = _ownerRenderBox;
    Rect? rawCaptureRect;
    Offset rawCaptureOrigin = Offset.zero;
    double rawScale = (_devicePixelRatio * 0.55).clamp(1.15, 2.0);
    if (controller != null && owner != null && controller.isAvailable) {
      final Rect? surfaceRect = controller.rectInBackdrop(owner, _size);
      final Size hostSize = controller.backdropSize;
      if (surfaceRect != null &&
          !surfaceRect.isEmpty &&
          hostSize.width > 1.0 &&
          hostSize.height > 1.0) {
        final Rect desired = surfaceRect.inflate(pad + 6.0);
        rawCaptureRect = Rect.fromLTRB(
          desired.left.clamp(0.0, hostSize.width),
          desired.top.clamp(0.0, hostSize.height),
          desired.right.clamp(0.0, hostSize.width),
          desired.bottom.clamp(0.0, hostSize.height),
        );
        if (rawCaptureRect.width > 1.0 && rawCaptureRect.height > 1.0) {
          rawCaptureOrigin = surfaceRect.topLeft - rawCaptureRect.topLeft;
          final double maxRaw = (768.0 /
                  (rawCaptureRect.width > rawCaptureRect.height
                      ? rawCaptureRect.width
                      : rawCaptureRect.height))
              .clamp(1.0, 2.0);
          rawScale = rawScale.clamp(1.0, maxRaw);
          rawOverhangBg = controller.captureRawBackdrop(
            logicalRect: rawCaptureRect,
            sampleScale: rawScale,
            surfaceColor: _surfaceColor,
          );
        }
      }
    }

    final ui.Image? bgImage = rawOverhangBg ?? _cachedBackdropImages?.mainBlur;
    if (bgImage != null) {
      final double bgW = rawOverhangBg != null
          ? rawOverhangBg.width / rawScale
          : (_cachedBackdropImages?.capturedLogicalSize.width ??
              _cachedCaptureRect?.width ??
              snapW);
      final double bgH = rawOverhangBg != null
          ? rawOverhangBg.height / rawScale
          : (_cachedBackdropImages?.capturedLogicalSize.height ??
              _cachedCaptureRect?.height ??
              snapH);
      final Offset origin = rawOverhangBg != null
          ? rawCaptureOrigin
          : _cachedCaptureOrigin;
      final bgRecorder = ui.PictureRecorder();
      final bgCanvas = Canvas(bgRecorder);
      final bgDst = Rect.fromLTWH(
        -origin.dx,
        -origin.dy,
        bgW,
        bgH,
      );
      bgCanvas
        ..drawImageRect(
          bgImage,
          Rect.fromLTWH(
            0,
            0,
            bgImage.width.toDouble(),
            bgImage.height.toDouble(),
          ),
          bgDst,
          Paint()..filterQuality = FilterQuality.medium,
        )
        // Softly tone-map the overhang backdrop to match the bar's dark/light
        // glass surface so the droplet lip never punches a blinding bright hole
        // in Dark Mode while keeping foreground icons untouched and crisp.
        ..drawRect(
          bgDst,
          Paint()
            ..color = _dark
                ? const Color(0x7A0C0C10)
                : const Color(0x47FFFFFF),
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
    // Always composite the calibrated glass bar inside the bar bounds so the
    // lifted droplet smoothly magnifies the actual glass surface + crisp icons
    // instead of exposing raw unblurred bright thumbnails behind white icons.
    if (barGlassPicture != null) {
      snapBuilder.addPicture(Offset.zero, barGlassPicture);
    }
    addChildrenToScene(snapBuilder);
    snapBuilder.pop();

    final ui.Scene scene = snapBuilder.build();
    try {
      return _LensSnapshot(
        image: scene.toImageSync(imgW, imgH),
        logicalSize: actualLogicalSize,
      );
    } catch (_) {
      return null;
    } finally {
      scene.dispose();
      backdropFillPicture?.dispose();
      rawOverhangBg?.dispose();
    }
  }

  ui.Picture _recordLensPicture(
    ui.FragmentProgram program,
    _LensSnapshot barSnapshot,
  ) {
    const double pad = _kLensSnapshotPadding;
    final double snapW = barSnapshot.logicalSize.width;
    final double snapH = barSnapshot.logicalSize.height;

    final ui.FragmentShader shader = program.fragmentShader()
      ..setFloat(0, -pad)
      ..setFloat(1, -pad)
      ..setFloat(2, snapW)
      ..setFloat(3, snapH)
      ..setFloat(4, _lens.centerX)
      ..setFloat(5, _lens.centerY)
      ..setFloat(6, _lens.width)
      ..setFloat(7, _lens.height)
      ..setFloat(8, _lens.lift.clamp(0.0, 1.0))
      ..setFloat(9, _dark ? 1.0 : 0.0)
      ..setFloat(10, _devicePixelRatio)
      ..setFloat(11, _lens.velocity.clamp(-1.0, 1.0))
      ..setImageSampler(0, barSnapshot.image);

    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(-pad, -pad, snapW, snapH),
      Paint()..shader = shader,
    );
    final ui.Picture picture = recorder.endRecording();
    shader.dispose();
    return picture;
  }
}

class _LensSnapshot {
  const _LensSnapshot({
    required this.image,
    required this.logicalSize,
  });

  final ui.Image image;
  final Size logicalSize;
}
