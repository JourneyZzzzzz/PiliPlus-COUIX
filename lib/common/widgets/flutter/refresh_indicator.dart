// Native iOS-style pull-to-refresh control positioned cleanly beneath any
// floating [GlasmioHeaderInset] top bar (zero Material circle/shadow,
// progressive 12-petal radial reveal during drag, haptic arming, and smooth
// hold gap while refreshing).

import 'dart:async';

import 'package:PiliPlus/common/widgets/scroll_behavior.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show BouncingScrollPhysicsExt;
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart' hide RefreshIndicator;
import 'package:piliplus_share/refresh_scroll_physics_mixin.dart';

const kIndicatorSize = 49.0;
const double _kTriggerExtent = 68.0;
const double _kHoldHeight = 44.0;

double _displacement = Pref.refreshDisplacement;
double get displacement => _displacement;
set displacement(double value) {
  if (_displacement == value) return;
  _displacement = value;
}

double get refreshDragExtent => (_displacement + kIndicatorSize) * 1.5;

enum RefreshIndicatorStatus {
  drag,
  snap,
  refresh,
  done,
  canceled,
}

class RefreshIndicator extends StatefulWidget {
  const RefreshIndicator({
    super.key,
    required this.onRefresh,
    this.color,
    this.backgroundColor,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.strokeWidth = RefreshProgressIndicator.defaultStrokeWidth,
    this.elevation = 2.0,
    this.isClampingScrollPhysics = false,
    required this.child,
  }) : assert(elevation >= 0.0);

  final Widget child;
  final RefreshCallback onRefresh;
  final Color? color;
  final Color? backgroundColor;
  final ScrollNotificationPredicate notificationPredicate;
  final double strokeWidth;
  final double elevation;
  final bool isClampingScrollPhysics;

  @override
  RefreshIndicatorState createState() => RefreshIndicatorState();
}

enum _PullPhase {
  idle,
  drag,
  armed,
  refreshing,
  done,
}

class RefreshIndicatorState extends State<RefreshIndicator>
    with SingleTickerProviderStateMixin {
  _PullPhase _phase = _PullPhase.idle;
  double _pullExtent = 0.0;
  double _clampingAccum = 0.0;
  bool _isPointerDown = false;

  late final AnimationController _holdController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  @override
  void dispose() {
    _holdController.dispose();
    super.dispose();
  }

  Future<void> show({bool atTop = true}) => _triggerRefresh();

  Future<void> _triggerRefresh() async {
    if (_phase == _PullPhase.refreshing || !mounted) return;
    setState(() {
      _phase = _PullPhase.refreshing;
      _pullExtent = _kHoldHeight;
      _clampingAccum = 0.0;
    });
    _holdController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() => _phase = _PullPhase.done);
        await _holdController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
        if (mounted) {
          setState(() {
            _phase = _PullPhase.idle;
            _pullExtent = 0.0;
            _clampingAccum = 0.0;
          });
        }
      }
    }
  }

  void _updatePull(double extent) {
    final double clamped = extent.clamp(0.0, 128.0);
    if (clamped <= 0.5) {
      if (_phase == _PullPhase.drag || _phase == _PullPhase.armed) {
        setState(() {
          _phase = _PullPhase.idle;
          _pullExtent = 0.0;
          _clampingAccum = 0.0;
        });
      }
      return;
    }

    final bool armedNow = clamped >= _kTriggerExtent;
    final _PullPhase nextPhase = armedNow ? _PullPhase.armed : _PullPhase.drag;
    if (armedNow && _phase != _PullPhase.armed && enableFeedback) {
      HapticFeedback.mediumImpact();
    }
    if (nextPhase != _phase || (clamped - _pullExtent).abs() > 0.5) {
      setState(() {
        _phase = nextPhase;
        _pullExtent = clamped;
      });
    }
  }

  void _handleRelease() {
    _isPointerDown = false;
    _clampingAccum = 0.0;
    if (_phase == _PullPhase.armed) {
      unawaited(_triggerRefresh());
    } else if (_phase == _PullPhase.drag) {
      setState(() {
        _phase = _PullPhase.idle;
        _pullExtent = 0.0;
      });
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (!widget.notificationPredicate(notification)) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    if (_phase == _PullPhase.refreshing || _phase == _PullPhase.done) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _isPointerDown = true;
        _clampingAccum = 0.0;
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final double pixels = notification.metrics.pixels;
      final double minExtent = notification.metrics.minScrollExtent;
      if (notification.dragDetails != null) {
        _isPointerDown = true;
        if (pixels < minExtent) {
          _updatePull(minExtent - pixels);
        } else if (_phase == _PullPhase.drag || _phase == _PullPhase.armed) {
          _updatePull(0.0);
        }
      } else if (_isPointerDown) {
        // Finger just lifted while overscrolled in BouncingScrollPhysics.
        _handleRelease();
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      // Fallback for any scrollable explicitly using ClampingScrollPhysics.
      if (notification.dragDetails != null &&
          notification.overscroll < 0 &&
          notification.metrics.pixels <= notification.metrics.minScrollExtent) {
        _isPointerDown = true;
        _clampingAccum += -notification.overscroll * 0.55;
        _updatePull(_clampingAccum);
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (_phase == _PullPhase.armed || _phase == _PullPhase.drag) {
        _handleRelease();
      } else {
        _isPointerDown = false;
      }
      return false;
    }

    if (notification is UserScrollNotification &&
        notification.direction == ScrollDirection.idle &&
        _isPointerDown) {
      _handleRelease();
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final double headerInset = GlasmioHeaderInset.of(context);
    final bool showIndicator = _phase != _PullPhase.idle;

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: AnimatedBuilder(
        animation: _holdController,
        builder: (context, child) {
          final double holdOffset = _holdController.value * _kHoldHeight;
          final bool visible = showIndicator || holdOffset > 0.1;

          final bool isSpinning =
              _phase == _PullPhase.refreshing || _phase == _PullPhase.done;
          final double dragProgress = (_pullExtent / _kTriggerExtent).clamp(
            0.0,
            1.0,
          );
          final double indicatorTop = isSpinning
              ? headerInset + (holdOffset - 24.0) * 0.5 + 2.0
              : headerInset + (_pullExtent * 0.45 - 12.0).clamp(4.0, 42.0);
          final double indicatorOpacity = _phase == _PullPhase.done
              ? _holdController.value
              : (isSpinning ? 1.0 : (dragProgress * 1.4).clamp(0.0, 1.0));
          final double indicatorScale = _phase == _PullPhase.done
              ? 0.72 + 0.28 * _holdController.value
              : (_phase == _PullPhase.armed
                    ? 1.06
                    : (isSpinning ? 1.0 : 0.84 + 0.16 * dragProgress));

          // Always keep Stack + Transform.translate at stable tree positions so
          // widget.child (scroll views) never unmounts or loses scroll state.
          return Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Transform.translate(
                offset: Offset(0.0, holdOffset),
                child: child,
              ),
              if (visible)
                Positioned(
                  top: indicatorTop,
                  left: 0.0,
                  right: 0.0,
                  child: IgnorePointer(
                    child: Center(
                      child: Opacity(
                        opacity: indicatorOpacity.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: indicatorScale,
                          child: GlasmioActivityIndicator(
                            radius: 12.0,
                            color: widget.color,
                            progress: isSpinning ? null : dragProgress,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

// ignore: camel_case_types
typedef refreshIndicator = RefreshIndicator;

class RefreshScrollBehavior extends CustomScrollBehavior {
  const RefreshScrollBehavior({
    required this.scrollPhysics,
  });

  final RefreshScrollPhysicsMixin scrollPhysics;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return scrollPhysics;
  }
}

class RefreshScrollPhysics extends ClampingScrollPhysics
    with RefreshScrollPhysicsMixin {
  const RefreshScrollPhysics({
    super.parent,
    required this.onDrag,
  });

  @override
  final OnDrag onDrag;

  @override
  RefreshScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return RefreshScrollPhysics(parent: buildParent(ancestor), onDrag: onDrag);
  }
}

class RefreshScrollPhysicsIOS extends BouncingScrollPhysicsExt
    with RefreshScrollPhysicsMixin {
  const RefreshScrollPhysicsIOS({super.parent, required this.onDrag});

  @override
  final OnDrag onDrag;

  @override
  RefreshScrollPhysicsIOS applyTo(ScrollPhysics? ancestor) {
    return RefreshScrollPhysicsIOS(
      parent: buildParent(ancestor),
      onDrag: onDrag,
    );
  }
}
