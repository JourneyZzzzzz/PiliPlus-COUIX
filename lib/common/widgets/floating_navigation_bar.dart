import 'dart:math' as math;

import 'package:PiliPlus/glasmio/glasmio.dart';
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

/// Glasmio iOS 27 Liquid Glass floating navigation bar built directly on
/// [GlasmioSurface], [GlasmioGlassButton], and [GlasmioSpring1D].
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
    this.topMode = false,
    this.onSearchTap,
    this.collapsed = false,
    this.onExpandTap,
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
  final bool topMode;
  final VoidCallback? onSearchTap;
  final bool collapsed;
  final VoidCallback? onExpandTap;

  @override
  State<FloatingNavigationBar> createState() => _FloatingNavigationBarState();
}

class _FloatingNavigationBarState extends State<FloatingNavigationBar>
    with SingleTickerProviderStateMixin {
  static const double _kBarHeight = 54.0;
  static const double _kSearchGap = 12.0;
  static const double _kInnerHPad = 5.0;
  static const double _kInnerVPad = 4.0;
  static const double _kRestingLensVPad = 4.0;
  static const double _kSurfaceHPad = 3.0;
  static const double _kSurfaceVPad = 2.0;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  late final GlasmioSpring1D _posSpring;
  final GlasmioSpring1D _liftSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 560.0,
    damping: 30.0,
    tolerance: 0.001,
  );
  final GlasmioSpring1D _velSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 260.0,
    damping: 24.0,
    tolerance: 0.002,
  );
  final GlasmioSpring1D _barScaleSpring = GlasmioSpring1D(
    value: 1.0,
    stiffness: 420.0,
    damping: 28.0,
    tolerance: 0.0005,
  );
  final GlasmioSpring1D _contactSpring = GlasmioSpring1D.fromResponse(
    value: 0.0,
    dampingRatio: 0.96,
    response: 0.18,
    tolerance: 0.001,
  );
  final GlasmioSpring1D _searchPressSpring = GlasmioSpring1D.fromResponse(
    value: 0.0,
    dampingRatio: 0.80,
    response: 0.18,
    tolerance: 0.001,
  );
  late final GlasmioSpring1D _collapseSpring;

  int? _activePointer;
  Offset? _pointerDownPos;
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
    _posSpring = GlasmioSpring1D(
      value: widget.selectedIndex.toDouble(),
      stiffness: 380.0,
      damping: 28.0,
      tolerance: 0.0008,
    );
    _collapseSpring = GlasmioSpring1D.fromResponse(
      value: widget.collapsed ? 1.0 : 0.0,
      dampingRatio: 0.86,
      response: 0.34,
      tolerance: 0.001,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant FloatingNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = (widget.destinations.length - 1).toDouble();
    if (widget.collapsed != oldWidget.collapsed) {
      if (widget.collapsed) {
        _activePointer = null;
        _pointerDownPos = null;
        _isPointerDown = false;
        _isDragging = false;
        _dragTargetIndex = null;
        _liftSpring.target = 0.0;
        _barScaleSpring.target = 1.0;
      }
      _collapseSpring.target = widget.collapsed ? 1.0 : 0.0;
      _ensureTicking();
    }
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
    final double dt = _lastTick == Duration.zero
        ? 1.0 / 60.0
        : ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(
            0.001,
            1.0 / 30.0,
          );
    _lastTick = elapsed;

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

    if (!_isDragging) {
      _velSpring.target = 0.0;
    } else {
      _velSpring.target *= math.pow(0.04, dt).toDouble();
    }

    // Glasmio BottomNavigationContact liquid neck fusion target:
    // rises smoothly as the lifted droplet approaches or pulls against the
    // edge adjacent to the Search orb, cleanly separating when idle/collapsed.
    if (widget.onSearchTap != null &&
        !widget.collapsed &&
        _collapseSpring.value < 0.25 &&
        (_isDragging || _isPointerDown)) {
      final double edgeIdx = widget.destinations.length - 1.0;
      final double proximity = ((_posSpring.value - (edgeIdx - 0.65)) / 0.55)
          .clamp(0.0, 1.0);
      _contactSpring.target =
          proximity * (_isDragging ? 1.0 : 0.75) * _liftSpring.value.clamp(0.0, 1.0);
    } else {
      _contactSpring.target = 0.0;
    }

    final bool settledPos = _posSpring.step(dt);
    final bool settledLift = _liftSpring.step(dt);
    final bool settledVel = _velSpring.step(dt);
    final bool settledBar = _barScaleSpring.step(dt);
    final bool settledCollapse = _collapseSpring.step(dt);
    final bool settledContact = _contactSpring.step(dt);
    final bool settledSearch = _searchPressSpring.step(dt);

    if (mounted) setState(() {});

    if (settledPos &&
        settledLift &&
        settledVel &&
        settledBar &&
        settledCollapse &&
        settledContact &&
        settledSearch &&
        _tapPulseRemaining <= 0.0 &&
        !_isPointerDown &&
        !_isDragging &&
        !_searchPressed) {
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
    if (raw < 0.0) {
      return GlasmioMotion.rubberBand(raw, 0.22);
    }
    final double maxIdx = count - 1.0;
    if (raw > maxIdx) {
      return maxIdx + GlasmioMotion.rubberBand(raw - maxIdx, 0.22);
    }
    return raw;
  }

  void _handlePointerDown(
    double localX,
    double contentWidth,
    int count,
    bool rtl,
    bool reduced,
  ) {
    final double idx = _localXToIndex(localX, contentWidth, count, rtl);
    _isPointerDown = true;
    _lastDragX = localX;
    _lastHapticIndex = idx.round().clamp(0, count - 1);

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
    _isDragging = true;
    _isPointerDown = true;
    _dragTargetIndex = idx;
    _lastDragX = localX;
    _lastHapticIndex = idx.round().clamp(0, count - 1);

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
        _tapPulseRemaining = 0.10;
        _liftSpring
          ..stiffness = 560.0
          ..damping = 28.0
          ..target = 0.88;
        _barScaleSpring.target = 1.018;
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
    final glasmio = GlasmioColors.of(context);
    final dark = glasmio.isDark;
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
    final double contact = reduced ? 0.0 : _contactSpring.value.clamp(0.0, 1.0);
    final double searchPress = reduced
        ? 0.0
        : _searchPressSpring.value.clamp(0.0, 1.0);
    final double pos = reduced
        ? widget.selectedIndex.toDouble()
        : _posSpring.value;
    final int visualActive = pos.round().clamp(0, count - 1);

    final double restingW = cellWidth - 2.0;
    final double restingH = _kBarHeight - _kRestingLensVPad * 2;
    final double velStretchX = 1.0 + vel.abs() * 0.16;
    final double velSquashY = 1.0 - vel.abs() * 0.10;
    // iOS 26/27 water droplet lifts smoothly slightly beyond the 54dp bar
    // without swallowing adjacent feed cards.
    final double lensW = (restingW + 14.0 * lift) * velStretchX;
    final double lensH = (restingH + 14.0 * lift) * velSquashY;

    final double collapseT = reduced
        ? (widget.collapsed ? 1.0 : 0.0)
        : _collapseSpring.value.clamp(0.0, 1.0);
    final bool isCompact = collapseT > 0.55;
    final double currentBarW =
        barWidth + (_kBarHeight - barWidth) * collapseT;
    final double expandedOpacity = (1.0 - collapseT * 2.2).clamp(0.0, 1.0);
    final double compactOpacity = ((collapseT - 0.35) * 1.8).clamp(0.0, 1.0);

    final double expandedRowW = showSearchOrb
        ? (barWidth + _kSearchGap + _kBarHeight)
        : barWidth;
    final double availableRowW = math.max(
      expandedRowW,
      screenWidth - safe.left - safe.right - 32.0,
    );
    const double expandedGap = _kSearchGap;
    final double compactGap = math.max(
      _kSearchGap,
      availableRowW - _kBarHeight * 2.0,
    );
    final double baseGap =
        expandedGap + (compactGap - expandedGap) * collapseT;
    final double contactScale = contact * (1.0 - collapseT);
    final double currentGap = showSearchOrb
        ? math.max(2.5, baseGap - 9.5 * contactScale)
        : 0.0;
    final double unionSmoothness = (showSearchOrb && !reduced)
        ? 36.0 * contactScale
        : 0.0;

    final double rowWidth = showSearchOrb
        ? (currentBarW + currentGap + _kBarHeight)
        : currentBarW;
    // Keep GlasmioSurface's layout box strictly invariant across contact &
    // collapse springs so animated pills never force MainLayout relayouts or
    // surface size invalidations.
    final double fixedRowW = (widget.topMode || !showSearchOrb)
        ? expandedRowW
        : availableRowW;
    final double rowOffsetX = math.max(0.0, (fixedRowW - rowWidth) * 0.5);
    final double surfaceW = fixedRowW + _kSurfaceHPad * 2.0;
    const double surfaceH = _kBarHeight + _kSurfaceVPad * 2.0;
    const double centerY = surfaceH * 0.5;

    final double primaryLeft = rtl
        ? (surfaceW - _kSurfaceHPad - rowOffsetX - currentBarW)
        : (_kSurfaceHPad + rowOffsetX);
    final Rect primaryHitRect = Rect.fromLTWH(
      primaryLeft,
      _kSurfaceVPad,
      currentBarW,
      _kBarHeight,
    );
    final double swellDelta = (barScale - 1.0).clamp(0.0, 0.05);
    final Rect primaryCapsule = Rect.fromCenter(
      center: primaryHitRect.center,
      width: currentBarW + swellDelta * 120.0,
      height: _kBarHeight + swellDelta * 64.0,
    );

    Rect? secondaryHitRect;
    Rect? secondaryCapsule;
    if (showSearchOrb) {
      final double orbLeft = rtl
          ? (_kSurfaceHPad + rowOffsetX)
          : (surfaceW - _kSurfaceHPad - rowOffsetX - _kBarHeight);
      secondaryHitRect = Rect.fromLTWH(
        orbLeft,
        _kSurfaceVPad,
        _kBarHeight,
        _kBarHeight,
      );
      final double orbSize = _kBarHeight + 3.5 * searchPress;
      secondaryCapsule = Rect.fromCenter(
        center: secondaryHitRect.center,
        width: orbSize,
        height: orbSize,
      );
    }

    final double visualPos = rtl ? (count - 1.0 - pos) : pos;
    final double localLensCenterX = _kInnerHPad + (visualPos + 0.5) * cellWidth;
    final double lensCenterX = primaryHitRect.left + localLensCenterX;

    final lensState = GlasmioLensState(
      centerX: lensCenterX,
      centerY: centerY,
      width: lensW,
      height: lensH,
      lift: isCompact ? 0.0 : lift,
      velocity: vel,
    );

    final double restingPillOpacity =
        ((1.0 - lift * 1.6) * expandedOpacity).clamp(0.0, 1.0);
    final FloatingNavigationDestination currentDest =
        widget.destinations[widget.selectedIndex];

    final List<BoxShadow> primaryShadow = [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.28 : 0.055),
        blurRadius: 12.0 + 4.0 * lift,
        spreadRadius: -2.0,
        offset: Offset(0.0, 6.0 + 2.0 * lift),
      ),
    ];

    final Widget primaryInteractive = isCompact
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _triggerSelectionHaptic();
              widget.onExpandTap?.call();
            },
            child: Center(
              child: Opacity(
                opacity: compactOpacity,
                child: IconTheme(
                  data: IconThemeData(
                    size: 24.0,
                    color: glasmio.content,
                  ),
                  child: currentDest.selectedIcon ?? currentDest.icon,
                ),
              ),
            ),
          )
        : Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (_activePointer != null) return;
              _activePointer = e.pointer;
              _pointerDownPos = e.localPosition;
              _handlePointerDown(
                e.localPosition.dx,
                contentWidth,
                count,
                rtl,
                reduced,
              );
            },
            onPointerMove: (e) {
              if (e.pointer != _activePointer) return;
              if (!_isDragging) {
                final Offset? start = _pointerDownPos;
                if (start != null && (e.localPosition - start).distance > 8.0) {
                  _handleDragStart(
                    e.localPosition.dx,
                    contentWidth,
                    count,
                    rtl,
                    reduced,
                  );
                }
              } else {
                _handleDragUpdate(
                  e.localPosition.dx,
                  contentWidth,
                  count,
                  rtl,
                  reduced,
                );
              }
            },
            onPointerUp: (e) {
              if (e.pointer != _activePointer) return;
              _activePointer = null;
              _pointerDownPos = null;
              if (_isDragging) {
                _handleDragEnd(count, reduced);
              } else {
                final idx = _localXToIndex(
                  e.localPosition.dx,
                  contentWidth,
                  count,
                  rtl,
                ).round().clamp(0, count - 1);
                _handleTapCommit(idx, reduced);
              }
            },
            onPointerCancel: (e) {
              if (e.pointer != _activePointer) return;
              _activePointer = null;
              _pointerDownPos = null;
              _handleTouchCancel(reduced);
            },
            child: ClipRect(
              child: Opacity(
                opacity: expandedOpacity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (restingPillOpacity > 0.01)
                      Positioned(
                        left: localLensCenterX - restingW * 0.5,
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
                                    ? Colors.white.withValues(alpha: 0.13)
                                    : Colors.black.withValues(alpha: 0.055),
                                border: Border.all(
                                  color: dark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.white.withValues(alpha: 0.35),
                                  width: 0.5,
                                ),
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
                                glasmio: glasmio,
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
          );

    return Padding(
      padding: widget.topMode
          ? EdgeInsets.fromLTRB(
              math.max(0.0, safe.left + 16.0 - _kSurfaceHPad),
              math.max(0.0, safe.top + 4.0 - _kSurfaceVPad),
              math.max(0.0, safe.right + 16.0 - _kSurfaceHPad),
              0.0,
            )
          : EdgeInsets.fromLTRB(
              math.max(0.0, safe.left + 16.0 - _kSurfaceHPad),
              0.0,
              math.max(0.0, safe.right + 16.0 - _kSurfaceHPad),
              math.max(0.0, safe.bottom + widget.bottomPadding - _kSurfaceVPad),
            ),
      child: Align(
        heightFactor: 1.0,
        alignment: widget.topMode
            ? Alignment.topCenter
            : Alignment.bottomCenter,
        child: SizedBox(
          width: surfaceW,
          height: surfaceH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Per-capsule soft drop shadows so the open gap stays shadow-free.
              Positioned.fromRect(
                rect: primaryCapsule,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(_kBarHeight / 2),
                      ),
                      boxShadow: primaryShadow,
                    ),
                  ),
                ),
              ),
              if (secondaryCapsule != null)
                Positioned.fromRect(
                  rect: secondaryCapsule,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: dark ? 0.26 : 0.055,
                            ),
                            blurRadius: 12.0 + 4.0 * searchPress,
                            spreadRadius: -2.0,
                            offset: const Offset(0.0, 6.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Single unified GlasmioSurface rendering both tab bar pill and
              // Search orb inside one SDF field with smooth-union liquid neck.
              Positioned.fill(
                child: GlasmioSurface(
                  cornerRadius: _kBarHeight * 0.5,
                  material: GlasmioMaterialPreset.regularSmall,
                  pressProgress: math.max(lift, searchPress),
                  disableGlass: reduced,
                  lens: lensState,
                  primaryCapsule: primaryCapsule,
                  secondaryCapsule: secondaryCapsule,
                  unionSmoothness: unionSmoothness,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fromRect(
                          rect: primaryHitRect,
                          child: primaryInteractive,
                        ),
                        if (secondaryHitRect != null)
                          Positioned.fromRect(
                            rect: secondaryHitRect,
                            child: Semantics(
                              button: true,
                              label: '搜索',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (_) {
                                  _searchPressed = true;
                                  _searchPressSpring.target = 1.0;
                                  _ensureTicking();
                                },
                                onTapUp: (_) {
                                  _searchPressed = false;
                                  _searchPressSpring.target = 0.0;
                                  _ensureTicking();
                                  _triggerSelectionHaptic();
                                  widget.onSearchTap?.call();
                                },
                                onTapCancel: () {
                                  _searchPressed = false;
                                  _searchPressSpring.target = 0.0;
                                  _ensureTicking();
                                },
                                child: Center(
                                  child: Transform.scale(
                                    scale: 1.0 + 0.08 * searchPress,
                                    child: Icon(
                                      Icons.search_rounded,
                                      size: 24.0,
                                      color: glasmio.content.withValues(
                                        alpha: 0.88,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
    required GlasmioColors glasmio,
    required bool reduced,
  }) {
    final Color color = active
        ? glasmio.content
        : glasmio.content.withValues(alpha: glasmio.isDark ? 0.68 : 0.78);

    return Semantics(
      button: true,
      selected: selected,
      label: item.tooltip ?? item.label,
      child: Center(
        child: AnimatedScale(
          duration: reduced
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          scale: active && !reduced ? 1.07 : 1.0,
          child: IconTheme(
            data: IconThemeData(size: 25.0, color: color),
            child: active ? (item.selectedIcon ?? item.icon) : item.icon,
          ),
        ),
      ),
    );
  }
}

/// Floating right-edge vertical Liquid Glass navigation rail for landscape and
/// unfolded foldable displays (modeled on cilicili's trailing glass rail).
///
/// Supports full vertical finger drag-scrubbing across tabs with the live
/// magnifying water-droplet lens ([GlasmioLensState]) and spring tap bounce
/// on both tab slots and the independent Search orb.
class FloatingSideRail extends StatefulWidget {
  const FloatingSideRail({
    super.key,
    required this.selectedIndex,
    required this.destinations,
    this.onDestinationSelected,
    this.onSearchTap,
  }) : assert(destinations.length >= 2),
       assert(0 <= selectedIndex && selectedIndex < destinations.length);

  final int selectedIndex;
  final List<FloatingNavigationDestination> destinations;
  final ValueChanged<int>? onDestinationSelected;
  final VoidCallback? onSearchTap;

  @override
  State<FloatingSideRail> createState() => _FloatingSideRailState();
}

class _FloatingSideRailState extends State<FloatingSideRail>
    with SingleTickerProviderStateMixin {
  static const double _kRailWidth = 54.0;
  static const double _kItemHeight = 48.0;
  static const double _kInnerVPad = 5.0;
  static const double _kInnerHPad = 4.0;
  static const double _kOrbGap = 12.0;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  late final GlasmioSpring1D _posSpring;
  final GlasmioSpring1D _liftSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 560.0,
    damping: 30.0,
    tolerance: 0.001,
  );
  final GlasmioSpring1D _velSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 260.0,
    damping: 24.0,
    tolerance: 0.002,
  );
  final GlasmioSpring1D _railScaleSpring = GlasmioSpring1D(
    value: 1.0,
    stiffness: 420.0,
    damping: 26.0,
    tolerance: 0.0005,
  );
  final GlasmioSpring1D _searchPressSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 520.0,
    damping: 26.0,
    tolerance: 0.001,
  );

  int? _activePointer;
  Offset? _pointerDownPos;
  bool _isDragging = false;
  bool _isPointerDown = false;
  bool _searchPressed = false;
  double _tapPulseRemaining = 0.0;
  double _searchPulseRemaining = 0.0;
  int _lastHapticIdx = -1;

  @override
  void initState() {
    super.initState();
    _posSpring = GlasmioSpring1D(
      value: widget.selectedIndex.toDouble(),
      stiffness: 420.0,
      damping: 26.0,
      tolerance: 0.001,
    );
    _lastHapticIdx = widget.selectedIndex;
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(FloatingSideRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex && !_isDragging) {
      _posSpring.target = widget.selectedIndex.toDouble();
      _ensureTicking();
    }
  }

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final double dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(
            1.0 / 240.0,
            1.0 / 24.0,
          );
    _lastTick = elapsed;

    if (_tapPulseRemaining > 0.0) {
      _tapPulseRemaining = math.max(0.0, _tapPulseRemaining - dt);
      if (_tapPulseRemaining <= 0.0 && !_isPointerDown && !_isDragging) {
        _liftSpring.target = 0.0;
        _railScaleSpring.target = 1.0;
      }
    }
    if (_searchPulseRemaining > 0.0) {
      _searchPulseRemaining = math.max(0.0, _searchPulseRemaining - dt);
      if (_searchPulseRemaining <= 0.0 && !_searchPressed) {
        _searchPressSpring.target = 0.0;
      }
    }
    if (!_isDragging) {
      _velSpring.target = 0.0;
    } else {
      _velSpring.target *= math.pow(0.04, dt).toDouble();
    }

    final bool sPos = _posSpring.step(dt);
    final bool sLift = _liftSpring.step(dt);
    final bool sVel = _velSpring.step(dt);
    final bool sRail = _railScaleSpring.step(dt);
    final bool sSearch = _searchPressSpring.step(dt);

    if (mounted) setState(() {});
    if (sPos &&
        sLift &&
        sVel &&
        sRail &&
        sSearch &&
        _tapPulseRemaining <= 0.0 &&
        _searchPulseRemaining <= 0.0 &&
        !_isPointerDown &&
        !_isDragging &&
        !_searchPressed &&
        _ticker.isActive) {
      _ticker.stop();
      _lastTick = Duration.zero;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double _posForLocalY(double localY) {
    final int count = widget.destinations.length;
    final double raw = (localY - _kInnerVPad) / _kItemHeight - 0.5;
    if (raw < 0.0) {
      return raw * 0.25;
    }
    final double maxIdx = (count - 1).toDouble();
    if (raw > maxIdx) {
      return maxIdx + (raw - maxIdx) * 0.25;
    }
    return raw;
  }

  void _onRailDown(double localY) {
    _isPointerDown = true;
    _tapPulseRemaining = 0.14;
    final double targetPos = _posForLocalY(localY).clamp(
      0.0,
      (widget.destinations.length - 1).toDouble(),
    );
    _posSpring
      ..stiffness = 460.0
      ..damping = 26.0
      ..target = targetPos;
    _liftSpring.target = 1.0;
    _railScaleSpring.target = 1.035;
    _ensureTicking();
  }

  void _onRailDragMove(double localY, double dy) {
    _isDragging = true;
    final double nextPos = _posForLocalY(localY);
    _posSpring
      ..stiffness = 780.0
      ..damping = 34.0
      ..target = nextPos;
    _velSpring.target = (dy / 14.0).clamp(-1.0, 1.0);
    _liftSpring.target = 1.0;
    _railScaleSpring.target = 1.045;
    final int snapped = nextPos.round().clamp(0, widget.destinations.length - 1);
    if (snapped != _lastHapticIdx) {
      _lastHapticIdx = snapped;
      if (enableFeedback) {
        HapticFeedback.selectionClick();
      }
    }
    _ensureTicking();
  }

  void _commitRailSelection(double? localY) {
    final double pos = localY != null
        ? _posForLocalY(localY)
        : _posSpring.target;
    final int index = pos.round().clamp(0, widget.destinations.length - 1);
    _isDragging = false;
    _isPointerDown = false;
    _posSpring
      ..stiffness = 400.0
      ..damping = 25.0
      ..target = index.toDouble();
    if (_tapPulseRemaining <= 0.0) {
      _liftSpring.target = 0.0;
      _railScaleSpring.target = 1.0;
    }
    if (enableFeedback) {
      HapticFeedback.selectionClick();
    }
    _lastHapticIdx = index;
    _ensureTicking();
    widget.onDestinationSelected?.call(index);
  }

  void _cancelRailInteraction() {
    _isDragging = false;
    _isPointerDown = false;
    _posSpring
      ..stiffness = 400.0
      ..damping = 26.0
      ..target = widget.selectedIndex.toDouble();
    _liftSpring.target = 0.0;
    _railScaleSpring.target = 1.0;
    _ensureTicking();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool dark = glasmio.isDark;
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final int count = widget.destinations.length;
    final double capsuleH = count * _kItemHeight + _kInnerVPad * 2.0;
    final double clampedPos = (reduced
            ? widget.selectedIndex.toDouble()
            : _posSpring.value)
        .clamp(-0.22, (count - 1) + 0.22);
    final int activeVisual = clampedPos.round().clamp(0, count - 1);
    final double lift = reduced ? 0.0 : _liftSpring.value.clamp(0.0, 1.0);
    final double railScale = reduced ? 1.0 : _railScaleSpring.value;
    final double searchPress = reduced
        ? (_searchPressed ? 1.0 : 0.0)
        : _searchPressSpring.value.clamp(0.0, 1.0);
    final double searchScale = 1.0 + 0.09 * searchPress;

    final double lensCenterY =
        _kInnerVPad + (clampedPos + 0.5) * _kItemHeight;
    final GlasmioLensState lensState = lift > 0.01
        ? GlasmioLensState(
            centerX: _kRailWidth * 0.5,
            centerY: lensCenterY,
            width: _kRailWidth - _kInnerHPad * 2.0 + 10.0 * lift,
            height: _kItemHeight + 12.0 * lift,
            lift: lift,
            velocity: _velSpring.value,
          )
        : GlasmioLensState.resting;

    final List<BoxShadow> glassShadow = [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.34 : 0.085),
        blurRadius: 18.0,
        spreadRadius: -3.0,
        offset: const Offset(0.0, 6.0),
      ),
    ];

    return Padding(
      padding: EdgeInsets.only(
        right: viewPad.right + 12.0,
        bottom: viewPad.bottom + 14.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.scale(
            scale: railScale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(
                  Radius.circular(_kRailWidth * 0.5),
                ),
                boxShadow: glassShadow,
              ),
              child: SizedBox(
                width: _kRailWidth,
                height: capsuleH,
                child: GlasmioSurface(
                  cornerRadius: _kRailWidth * 0.5,
                  material: GlasmioMaterialPreset.regularSmall,
                  pressProgress: lift,
                  lens: lensState,
                  disableGlass: reduced,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (_activePointer != null) return;
                      _activePointer = e.pointer;
                      _pointerDownPos = e.localPosition;
                      _onRailDown(e.localPosition.dy);
                    },
                    onPointerMove: (e) {
                      if (e.pointer != _activePointer) return;
                      if (!_isDragging) {
                        final Offset? start = _pointerDownPos;
                        if (start != null &&
                            (e.localPosition - start).distance > 8.0) {
                          _onRailDragMove(e.localPosition.dy, e.delta.dy);
                        }
                      } else {
                        _onRailDragMove(e.localPosition.dy, e.delta.dy);
                      }
                    },
                    onPointerUp: (e) {
                      if (e.pointer != _activePointer) return;
                      _activePointer = null;
                      _pointerDownPos = null;
                      _commitRailSelection(
                        _isDragging ? null : e.localPosition.dy,
                      );
                    },
                    onPointerCancel: (e) {
                      if (e.pointer != _activePointer) return;
                      _activePointer = null;
                      _pointerDownPos = null;
                      _cancelRailInteraction();
                    },
                    child: Material(
                      type: MaterialType.transparency,
                      child: Stack(
                        children: [
                          if (lift < 0.85)
                            Positioned(
                              left: _kInnerHPad,
                              right: _kInnerHPad,
                              top:
                                  _kInnerVPad +
                                  clampedPos.clamp(
                                        0.0,
                                        (count - 1).toDouble(),
                                      ) *
                                      _kItemHeight,
                              height: _kItemHeight,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: (1.0 - lift * 1.15).clamp(0.0, 1.0),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.all(
                                        Radius.circular(23.0),
                                      ),
                                      color: dark
                                          ? Colors.white.withValues(alpha: 0.14)
                                          : Colors.black.withValues(
                                              alpha: 0.075,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: _kInnerVPad,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < count; i++)
                                  SizedBox(
                                    width: _kRailWidth,
                                    height: _kItemHeight,
                                    child: Semantics(
                                      button: true,
                                      selected: i == widget.selectedIndex,
                                      label:
                                          widget.destinations[i].tooltip ??
                                          widget.destinations[i].label,
                                      child: Center(
                                        child: AnimatedScale(
                                          duration: reduced
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 160,
                                                ),
                                          curve: Curves.easeOutCubic,
                                          scale: i == activeVisual && !reduced
                                              ? 1.08
                                              : 1.0,
                                          child: IconTheme(
                                            data: IconThemeData(
                                              size: 24.0,
                                              color: i == activeVisual
                                                  ? glasmio.content
                                                  : glasmio.content.withValues(
                                                      alpha: dark ? 0.68 : 0.78,
                                                    ),
                                            ),
                                            child: i == activeVisual
                                                ? (widget
                                                          .destinations[i]
                                                          .selectedIcon ??
                                                      widget
                                                          .destinations[i]
                                                          .icon)
                                                : widget.destinations[i].icon,
                                          ),
                                        ),
                                      ),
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
          ),
          if (widget.onSearchTap != null) ...[
            const SizedBox(height: _kOrbGap),
            Transform.scale(
              scale: searchScale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: glassShadow,
                ),
                child: SizedBox.square(
                  dimension: _kRailWidth,
                  child: GlasmioSurface(
                    cornerRadius: _kRailWidth * 0.5,
                    material: GlasmioMaterialPreset.regularSmall,
                    pressProgress: searchPress,
                    disableGlass: reduced,
                    transformScale: searchScale,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) {
                        _searchPressed = true;
                        _searchPulseRemaining = 0.14;
                        _searchPressSpring.target = 1.0;
                        _ensureTicking();
                      },
                      onTapCancel: () {
                        _searchPressed = false;
                        _searchPressSpring.target = 0.0;
                        _ensureTicking();
                      },
                      onTapUp: (_) {
                        _searchPressed = false;
                        if (_searchPulseRemaining <= 0.0) {
                          _searchPressSpring.target = 0.0;
                        }
                        _ensureTicking();
                        if (enableFeedback) {
                          HapticFeedback.selectionClick();
                        }
                        widget.onSearchTap?.call();
                      },
                      child: Semantics(
                        button: true,
                        label: '搜索',
                        child: Center(
                          child: Icon(
                            Icons.search_rounded,
                            size: 23.0,
                            color: glasmio.content.withValues(alpha: 0.88),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
