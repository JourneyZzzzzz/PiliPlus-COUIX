import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/glasmio_liquid_glass.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Destination descriptor for [FloatingNavigationBar].
class FloatingNavigationDestination {
  const FloatingNavigationDestination({
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.tooltip,
    this.enabled = true,
  });

  final Widget icon;
  final Widget? selectedIcon;
  final String label;
  final String? tooltip;
  final bool enabled;
}

/// Glasmio iOS 27 Liquid Glass floating navigation bar with:
/// - Real-time backdrop sampling, dual-ray refraction, and QuartzCore AIR
///   `maxLuma` + `faceMatrix` shading via `shaders/liquid_glass_bar.frag`
/// - Spring-driven interactive dragging magnifying lens with 7-band spectral
///   chromatic aberration via `shaders/liquid_glass_lens.frag`
class FloatingNavigationBar extends StatefulWidget {
  const FloatingNavigationBar({
    super.key,
    this.animationDuration = const Duration(milliseconds: 500),
    this.selectedIndex = 0,
    required this.destinations,
    this.onDestinationSelected,
    this.backgroundColor,
    this.elevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.indicatorColor,
    this.indicatorShape,
    this.labelBehavior,
    this.overlayColor,
    this.labelTextStyle,
    this.labelPadding,
    this.bottomPadding = 8.0,
    this.onSearchTap,
  }) : assert(destinations.length >= 2),
       assert(0 <= selectedIndex && selectedIndex < destinations.length);

  final Duration animationDuration;
  final int selectedIndex;
  final List<FloatingNavigationDestination> destinations;
  final ValueChanged<int>? onDestinationSelected;
  final Color? backgroundColor;
  final double? elevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final Color? indicatorColor;
  final ShapeBorder? indicatorShape;
  final NavigationDestinationLabelBehavior? labelBehavior;
  final WidgetStateProperty<Color?>? overlayColor;
  final WidgetStateProperty<TextStyle?>? labelTextStyle;
  final EdgeInsetsGeometry? labelPadding;
  final double bottomPadding;
  final VoidCallback? onSearchTap;

  @override
  State<FloatingNavigationBar> createState() => _FloatingNavigationBarState();
}

class _FloatingNavigationBarState extends State<FloatingNavigationBar>
    with SingleTickerProviderStateMixin {
  static const double _kBarHeight = 60.0;
  static const double _kSearchGap = 12.0;
  static const double _kInnerHPad = 5.0;
  static const double _kInnerVPad = 4.0;
  static const double _kRestingLensVPad = 4.0;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  // Continuous physics springs (position, lens lift, velocity flex, bar scale).
  late _Spring1D _posSpring;
  final _Spring1D _liftSpring = _Spring1D(
    value: 0.0,
    stiffness: 560.0,
    damping: 30.0,
    tolerance: 0.001,
  );
  final _Spring1D _velSpring = _Spring1D(
    value: 0.0,
    stiffness: 260.0,
    damping: 24.0,
    tolerance: 0.002,
  );
  final _Spring1D _barScaleSpring = _Spring1D(
    value: 1.0,
    stiffness: 420.0,
    damping: 28.0,
    tolerance: 0.0005,
  );

  bool _isPointerDown = false;
  bool _isDragging = false;
  bool _searchPressed = false;
  double _tapPulseRemaining = 0.0;
  double? _dragTargetIndex;
  int? _lastHapticIndex;
  double _lastDragX = 0.0;
  double _currentCellWidth = 76.0;

  @override
  void initState() {
    super.initState();
    _posSpring = _Spring1D(
      value: widget.selectedIndex.toDouble(),
      stiffness: 380.0,
      damping: 28.0,
      tolerance: 0.0008,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant FloatingNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = (widget.destinations.length - 1).toDouble();
    if (widget.destinations.length != oldWidget.destinations.length) {
      _posSpring.snap(widget.selectedIndex.toDouble().clamp(0.0, maxIdx));
    } else if (widget.selectedIndex != oldWidget.selectedIndex &&
        !_isDragging) {
      _posSpring
        ..stiffness = 380.0
        ..damping = 28.0
        ..target = widget.selectedIndex.toDouble();
      _ensureTicking();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final double dt;
    if (_lastTick == Duration.zero) {
      dt = 1.0 / 60.0;
    } else {
      dt = ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(
        0.001,
        1.0 / 30.0,
      );
    }
    _lastTick = elapsed;

    // Hold brief liquid droplet pulse on quick tap before settling down.
    if (_tapPulseRemaining > 0.0) {
      _tapPulseRemaining = math.max(0.0, _tapPulseRemaining - dt);
      if (_tapPulseRemaining <= 0.0 && !_isPointerDown && !_isDragging) {
        _liftSpring
          ..stiffness = 320.0
          ..damping = 24.0
          ..target = 0.0;
        _barScaleSpring.target = 1.0;
      }
    }

    // Decay drag velocity target smoothly back to 0 when finger pauses.
    if (!_isDragging) {
      _velSpring.target = 0.0;
    } else {
      _velSpring.target *= math.pow(0.04, dt).toDouble();
    }

    final bool settledPos = _posSpring.step(dt);
    final bool settledLift = _liftSpring.step(dt);
    final bool settledVel = _velSpring.step(dt);
    final bool settledBar = _barScaleSpring.step(dt);

    if (mounted) {
      setState(() {});
    }

    if (settledPos &&
        settledLift &&
        settledVel &&
        settledBar &&
        _tapPulseRemaining <= 0.0 &&
        !_isPointerDown &&
        !_isDragging) {
      _ticker.stop();
    }
  }

  void _triggerSelectionHaptic() {
    if (enableFeedback) {
      HapticFeedback.selectionClick();
    }
  }

  double _localXToIndex(
    double localX,
    double contentWidth,
    int count,
    bool rtl,
  ) {
    final double innerX = (localX - _kInnerHPad).clamp(0.0, contentWidth);
    final double directed = rtl ? contentWidth - innerX : innerX;
    final double cell = contentWidth / count;
    final double raw = directed / cell - 0.5;
    // Soft rubber-band overscroll at both bar ends (Glasmio / iOS 27 feel).
    if (raw < 0.0) {
      return -_rubberBand(-raw, 0.22);
    }
    final double maxIdx = count - 1.0;
    if (raw > maxIdx) {
      return maxIdx + _rubberBand(raw - maxIdx, 0.22);
    }
    return raw;
  }

  static double _rubberBand(double distance, double limit) {
    return (distance * limit) / (distance + limit);
  }

  void _handlePointerDown(
    double localX,
    double contentWidth,
    int count,
    bool rtl,
    bool reduced,
  ) {
    final double idx = _localXToIndex(localX, contentWidth, count, rtl);
    final int snapped = idx.round().clamp(0, count - 1);
    _isPointerDown = true;
    _lastDragX = localX;
    _lastHapticIndex = snapped;

    if (reduced) {
      setState(() {});
      return;
    }

    _posSpring
      ..stiffness = 620.0
      ..damping = 42.0
      ..target = idx;
    _liftSpring
      ..stiffness = 560.0
      ..damping = 30.0
      ..target = 1.0;
    _barScaleSpring.target = 1.024;
    _ensureTicking();
  }

  void _handleDragStart(
    double localX,
    double contentWidth,
    int count,
    bool rtl,
    bool reduced,
  ) {
    final double idx = _localXToIndex(localX, contentWidth, count, rtl);
    final int rounded = idx.round().clamp(0, count - 1);
    _isDragging = true;
    _isPointerDown = true;
    _dragTargetIndex = idx;
    _lastDragX = localX;
    _lastHapticIndex = rounded;

    if (reduced) {
      _posSpring.snap(idx.clamp(0.0, count - 1.0));
      setState(() {});
      return;
    }

    _posSpring
      ..stiffness = 680.0
      ..damping = 46.0
      ..target = idx;
    _liftSpring
      ..stiffness = 560.0
      ..damping = 30.0
      ..target = 1.0;
    _barScaleSpring.target = 1.028;
    _ensureTicking();
  }

  void _handleDragUpdate(
    double localX,
    double contentWidth,
    int count,
    bool rtl,
    bool reduced,
  ) {
    final double dx = localX - _lastDragX;
    _lastDragX = localX;
    final double idx = _localXToIndex(localX, contentWidth, count, rtl);
    final int rounded = idx.round().clamp(0, count - 1);
    if (rounded != _lastHapticIndex) {
      _lastHapticIndex = rounded;
      _triggerSelectionHaptic();
    }
    _dragTargetIndex = idx;

    if (reduced) {
      _posSpring.snap(idx.clamp(0.0, count - 1.0));
      setState(() {});
      return;
    }

    final double normVel = (dx / math.max(_currentCellWidth, 24.0) * 5.2).clamp(
      -1.0,
      1.0,
    );
    _posSpring.target = idx;
    _velSpring.target = rtl ? -normVel : normVel;
    _ensureTicking();
  }

  void _handleDragEnd(int count, bool reduced) {
    final int targetIdx = (_dragTargetIndex ?? _posSpring.value)
        .round()
        .clamp(0, count - 1);
    _isDragging = false;
    _isPointerDown = false;
    _dragTargetIndex = null;
    _lastHapticIndex = null;

    if (reduced) {
      _posSpring.snap(targetIdx.toDouble());
      setState(() {});
    } else {
      _posSpring
        ..stiffness = 380.0
        ..damping = 28.0
        ..target = targetIdx.toDouble();
      _liftSpring
        ..stiffness = 340.0
        ..damping = 26.0
        ..target = 0.0;
      _velSpring.target = 0.0;
      _barScaleSpring.target = 1.0;
      _ensureTicking();
    }

    if (targetIdx != widget.selectedIndex) {
      widget.onDestinationSelected?.call(targetIdx);
    }
  }

  void _handleTapCommit(int index, bool reduced) {
    final bool switched = index != widget.selectedIndex;
    _isPointerDown = false;
    _isDragging = false;
    _dragTargetIndex = null;
    _lastHapticIndex = null;
    _triggerSelectionHaptic();

    if (reduced) {
      _posSpring.snap(index.toDouble());
      setState(() {});
    } else {
      _posSpring
        ..stiffness = 360.0
        ..damping = 26.0
        ..target = index.toDouble();
      if (switched) {
        // Brief liquid droplet lift pulse as the lens glides to the new tab.
        _tapPulseRemaining = 0.16;
        _liftSpring
          ..stiffness = 560.0
          ..damping = 28.0
          ..target = 0.92;
        _barScaleSpring.target = 1.022;
      } else {
        _tapPulseRemaining = 0.0;
        _liftSpring
          ..stiffness = 340.0
          ..damping = 26.0
          ..target = 0.0;
        _barScaleSpring.target = 1.0;
      }
      _velSpring.target = 0.0;
      _ensureTicking();
    }

    widget.onDestinationSelected?.call(index);
  }

  void _handleTouchCancel(bool reduced) {
    _isPointerDown = false;
    _isDragging = false;
    _dragTargetIndex = null;
    _lastHapticIndex = null;

    if (reduced) {
      _posSpring.snap(widget.selectedIndex.toDouble());
      setState(() {});
      return;
    }

    _posSpring
      ..stiffness = 380.0
      ..damping = 28.0
      ..target = widget.selectedIndex.toDouble();
    _liftSpring
      ..stiffness = 340.0
      ..damping = 26.0
      ..target = 0.0;
    _velSpring.target = 0.0;
    _barScaleSpring.target = 1.0;
    _ensureTicking();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.of(context);
    final dark = scheme.brightness == Brightness.dark;
    final safe = MediaQuery.viewPaddingOf(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final int count = widget.destinations.length;

    final bool showSearchOrb = widget.onSearchTap != null;
    final double orbReserve = showSearchOrb ? (_kBarHeight + _kSearchGap) : 0.0;
    final double maxWidth = math.max(
      168.0,
      screenWidth - safe.left - safe.right - 32.0 - orbReserve,
    );
    final double barWidth = math.min(82.0 * count + _kInnerHPad * 2, maxWidth);
    final double contentWidth = barWidth - _kInnerHPad * 2;
    final double cellWidth = contentWidth / count;
    _currentCellWidth = cellWidth;

    final double lift = reduced ? 0.0 : _liftSpring.value.clamp(0.0, 1.0);
    final double vel = reduced ? 0.0 : _velSpring.value.clamp(-1.0, 1.0);
    final double barScale = reduced ? 1.0 : _barScaleSpring.value;
    final double pos = reduced
        ? widget.selectedIndex.toDouble()
        : _posSpring.value;
    final int visualActive = pos.round().clamp(0, count - 1);

    // Glasmio segmentedIndicatorSize velocity-coupled deformation:
    // expands cleanly on lift, stretches along horizontal velocity, squashes vertically.
    final double restingW = cellWidth - 2.0;
    final double restingH = _kBarHeight - _kRestingLensVPad * 2;
    final double velStretchX = 1.0 + vel.abs() * 0.16;
    final double velSquashY = 1.0 - vel.abs() * 0.11;
    final double lensW =
        (restingW + 10.0 * lift) * (1.0 + 0.05 * lift) * velStretchX;
    final double lensH = (restingH + 10.0 * lift) * velSquashY;

    final double visualPos = rtl ? (count - 1.0 - pos) : pos;
    final double lensCenterX = _kInnerHPad + (visualPos + 0.5) * cellWidth;
    const double lensCenterY = _kBarHeight * 0.5;

    final lensState = GlasmioLensState(
      centerX: lensCenterX,
      centerY: lensCenterY,
      width: lensW,
      height: lensH,
      lift: lift,
      velocity: vel,
    );

    final double restingPillOpacity = (1.0 - lift * 1.6).clamp(0.0, 1.0);

    final Widget tabPill = Transform.scale(
      scale: barScale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(
            Radius.circular(_kBarHeight / 2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.30 : 0.06),
              blurRadius: 14.0 + 6.0 * lift,
              spreadRadius: -2.0,
              offset: Offset(0.0, 4.0 + 2.0 * lift),
            ),
          ],
        ),
        child: SizedBox(
          width: barWidth,
          height: _kBarHeight,
          child: GlasmioGlassBarContainer(
            cornerRadius: _kBarHeight * 0.5,
            pressProgress: lift,
            disableGlass: reduced,
            lens: lensState,
            child: Material(
              type: MaterialType.transparency,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _handlePointerDown(
                  d.localPosition.dx,
                  contentWidth,
                  count,
                  rtl,
                  reduced,
                ),
                onTapUp: (d) {
                  final idx = _localXToIndex(
                    d.localPosition.dx,
                    contentWidth,
                    count,
                    rtl,
                  ).round().clamp(0, count - 1);
                  _handleTapCommit(idx, reduced);
                },
                onTapCancel: () {
                  if (!_isDragging) {
                    _handleTouchCancel(reduced);
                  }
                },
                onHorizontalDragStart: (d) => _handleDragStart(
                  d.localPosition.dx,
                  contentWidth,
                  count,
                  rtl,
                  reduced,
                ),
                onHorizontalDragUpdate: (d) => _handleDragUpdate(
                  d.localPosition.dx,
                  contentWidth,
                  count,
                  rtl,
                  reduced,
                ),
                onHorizontalDragEnd: (_) => _handleDragEnd(count, reduced),
                onHorizontalDragCancel: () => _handleTouchCancel(reduced),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (restingPillOpacity > 0.01)
                      Positioned(
                        left: lensCenterX - restingW * 0.5,
                        top: _kRestingLensVPad,
                        width: restingW,
                        height: restingH,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: restingPillOpacity,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(restingH * 0.5),
                                ),
                                color: dark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.black.withValues(alpha: 0.055),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _kInnerHPad,
                        vertical: _kInnerVPad,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < count; i++)
                            Expanded(
                              child: _buildDestination(
                                context,
                                widget.destinations[i],
                                active: i == visualActive,
                                selected: i == widget.selectedIndex,
                                dark: dark,
                                reduced: reduced,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        safe.left + 16.0,
        0.0,
        safe.right + 16.0,
        safe.bottom + widget.bottomPadding,
      ),
      child: Align(
        heightFactor: 1.0,
        alignment: Alignment.bottomCenter,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            tabPill,
            if (showSearchOrb) ...[
              const SizedBox(width: _kSearchGap),
              _buildSearchOrb(dark: dark, reduced: reduced),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearchOrb({required bool dark, required bool reduced}) {
    final Color iconColor = dark
        ? Colors.white.withValues(alpha: 0.90)
        : Colors.black.withValues(alpha: 0.84);
    return Semantics(
      button: true,
      label: '搜索',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _searchPressed = true),
        onTapUp: (_) {
          setState(() => _searchPressed = false);
          _triggerSelectionHaptic();
          widget.onSearchTap?.call();
        },
        onTapCancel: () => setState(() => _searchPressed = false),
        child: AnimatedScale(
          duration: reduced
              ? Duration.zero
              : const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          scale: _searchPressed && !reduced ? 1.08 : 1.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.30 : 0.06),
                  blurRadius: 14.0,
                  spreadRadius: -2.0,
                  offset: const Offset(0.0, 4.0),
                ),
              ],
            ),
            child: SizedBox(
              width: _kBarHeight,
              height: _kBarHeight,
              child: GlasmioGlassBarContainer(
                cornerRadius: _kBarHeight * 0.5,
                pressProgress: _searchPressed ? 1.0 : 0.0,
                disableGlass: reduced,
                lens: GlasmioLensState.resting,
                child: Center(
                  child: Icon(
                    Icons.search_rounded,
                    size: 24.0,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDestination(
    BuildContext context,
    FloatingNavigationDestination item, {
    required bool active,
    required bool selected,
    required bool dark,
    required bool reduced,
  }) {
    final theme = Theme.of(context);
    final Color activeColor = theme.colorScheme.primary;
    final Color inactiveColor = dark
        ? Colors.white.withValues(alpha: 0.72)
        : Colors.black.withValues(alpha: 0.64);
    final Color color = active ? activeColor : inactiveColor;

    return Semantics(
      button: true,
      selected: selected,
      label: item.tooltip ?? item.label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            scale: active && !reduced ? 1.06 : 1.0,
            child: IconTheme(
              data: IconThemeData(size: 23.0, color: color),
              child: active ? (item.selectedIcon ?? item.icon) : item.icon,
            ),
          ),
          const SizedBox(height: 2.0),
          ExcludeSemantics(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  height: 1.15,
                  color: color,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lightweight sub-stepped semi-implicit Euler 1D spring for C1-continuous
/// interactive tracking and zero-allocation frame updates.
class _Spring1D {
  _Spring1D({
    required double value,
    required this.stiffness,
    required this.damping,
    required this.tolerance,
  }) : _value = value,
       target = value;

  double _value;
  double _velocity = 0.0;
  double target;
  double stiffness;
  double damping;
  final double tolerance;

  double get value => _value;

  void snap(double next) {
    _value = next;
    target = next;
    _velocity = 0.0;
  }

  /// Advances the spring by [dt] seconds and returns true when settled.
  bool step(double dt) {
    const int subSteps = 4;
    final double h = dt / subSteps;
    for (int i = 0; i < subSteps; i++) {
      final double force = (target - _value) * stiffness - _velocity * damping;
      _velocity += force * h;
      _value += _velocity * h;
    }
    if ((target - _value).abs() < tolerance &&
        _velocity.abs() < tolerance * 4.0) {
      _value = target;
      _velocity = 0.0;
      return true;
    }
    return false;
  }
}
