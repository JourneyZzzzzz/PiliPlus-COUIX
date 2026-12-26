import 'dart:math' as math;

import 'package:flutter/animation.dart' show Curve;

/// Recovered iOS 27 spring constants and physical formulas from Glasmio docs:
/// - docs/ios-navigation-motion.md
/// - docs/ios-header-motion.zh-CN.md
/// - docs/alert-motion.md
/// - docs/ios-sheet-motion.md
/// - docs/dropdown-motion.md
abstract final class GlasmioMotion {
  // --- Navigation parallax (docs/ios-navigation-motion.md) ---
  static const double navParallaxRatio = 0.70;
  static const double navUnderlayShiftRatio = 0.30;
  static const double navDimmingAlpha = 0.10;
  static const double navEdgeShadowAlpha = 0.04;
  static const double navEdgeShadowRadius = 12.0;
  static const Duration navTransitionDuration = Duration(milliseconds: 460);

  // --- Alert critically damped response (docs/alert-motion.md) ---
  // T = 0.404s, omega = 22.8549844663, stiffness = 522.3503, damping = 45.7100.
  static const Duration alertDuration = Duration(milliseconds: 404);
  static const double alertOmega = 22.8549844663;
  static const double alertInitialScale = 1.2;

  // --- Sheet metrics (docs/ios-sheet-motion.md) ---
  static const double sheetResponse = 0.3441442326;
  static const double sheetDampingRatio = 1.0;
  static const double sheetHighSpeedDampingRatio = 0.8;
  static const double sheetRubberBandCoeff = 0.55;

  // --- Dropdown / Menu morph (docs/dropdown-motion.md) ---
  static const double menuDampingRatio = 0.8;
  static const double menuResponse = 0.30;
  static const double menuDismissScale = 0.2;

  // --- Header scale pulse (docs/ios-header-motion.zh-CN.md) ---
  static const double headerScaleUpDuration = 0.292;
  static const double headerScaleUpBounce = 0.5;
  static const double headerMaxScale = 1.2;
  static const double headerMaxPointScale = 16.0;

  /// Converts SwiftUI Spring(duration, bounce) to unit-mass (stiffness, damping).
  /// From docs/ios-header-motion.zh-CN.md section 5:
  ///   zeta = 1 - bounce  (0 <= bounce <= 1)
  ///   omega = 2*pi / duration
  ///   stiffness = omega^2, damping = 2 * zeta * omega
  static (double stiffness, double damping) fromDurationBounce({
    required double duration,
    required double bounce,
  }) {
    final double omega = 2.0 * math.pi / math.max(duration, 0.01);
    final double zeta = bounce >= 0.0
        ? (1.0 - bounce).clamp(0.05, 2.0)
        : 1.0 / (1.0 + bounce).clamp(0.05, 1.0);
    return (omega * omega, 2.0 * zeta * omega);
  }

  /// Converts UIKit (dampingRatio, response) to unit-mass (stiffness, damping).
  static (double stiffness, double damping) fromDampingResponse({
    required double dampingRatio,
    required double response,
  }) {
    final double omega = 2.0 * math.pi / math.max(response, 0.01);
    return (omega * omega, 2.0 * dampingRatio * omega);
  }

  /// UIKit asymmetric boundary rubber-banding (docs/ios-sheet-motion.md).
  static double rubberBand(
    double excess,
    double extent, {
    double coefficient = sheetRubberBandCoeff,
  }) {
    if (extent <= 0.0 || excess == 0.0) return 0.0;
    final double absX = excess.abs();
    final double visible = extent * (1.0 - 1.0 / (absX / extent * coefficient + 1.0));
    return excess.isNegative ? -visible : visible;
  }

  /// Exact critically damped alert curve: 1 - (1 + omega*t) * exp(-omega*t).
  static const Curve alertCurve = _GlasmioCriticallyDampedCurve(
    omega: alertOmega,
    durationSec: 0.404,
  );

  /// Critically damped navigation push/pop curve (response = 0.30s, zeta = 1.0).
  static const Curve navigationCurve = _GlasmioCriticallyDampedCurve(
    omega: 2.0 * math.pi / 0.30,
    durationSec: 0.46,
  );
}

class _GlasmioCriticallyDampedCurve extends Curve {
  const _GlasmioCriticallyDampedCurve({
    required this.omega,
    required this.durationSec,
  });

  final double omega;
  final double durationSec;

  @override
  double transformInternal(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    final double elapsed = t * durationSec;
    final double endVal =
        1.0 - (1.0 + omega * durationSec) * math.exp(-omega * durationSec);
    final double raw = 1.0 - (1.0 + omega * elapsed) * math.exp(-omega * elapsed);
    return (raw / math.max(endVal, 0.001)).clamp(0.0, 1.0);
  }
}

/// Lightweight sub-stepped semi-implicit Euler 1D unit-mass spring for
/// C1-continuous retargetable interaction (preserves position & velocity).
class GlasmioSpring1D {
  GlasmioSpring1D({
    required double value,
    required this.stiffness,
    required this.damping,
    this.tolerance = 0.001,
  }) : _value = value,
       target = value;

  factory GlasmioSpring1D.fromResponse({
    required double value,
    required double dampingRatio,
    required double response,
    double tolerance = 0.001,
  }) {
    final (k, c) = GlasmioMotion.fromDampingResponse(
      dampingRatio: dampingRatio,
      response: response,
    );
    return GlasmioSpring1D(
      value: value,
      stiffness: k,
      damping: c,
      tolerance: tolerance,
    );
  }

  double _value;
  double _velocity = 0.0;
  double target;
  double stiffness;
  double damping;
  final double tolerance;

  double get value => _value;
  double get velocity => _velocity;

  void snap(double next) {
    _value = next;
    target = next;
    _velocity = 0.0;
  }

  void setDampingResponse({
    required double dampingRatio,
    required double response,
  }) {
    final (k, c) = GlasmioMotion.fromDampingResponse(
      dampingRatio: dampingRatio,
      response: response,
    );
    stiffness = k;
    damping = c;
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
