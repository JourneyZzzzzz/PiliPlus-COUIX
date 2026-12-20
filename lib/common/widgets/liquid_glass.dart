import 'dart:ui' show ImageFilter, TileMode;

import 'package:material_ui/material_ui.dart';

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
    final headerTint = dark ? const Color(0xff0C0C0E) : const Color(0xffF6F7F9);
    final capsuleTint = dark ? const Color(0xff1A1A20) : Colors.white;
    if (!capsule) {
      return Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -_HeaderFrost.bleed,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: _HeaderFrost(
                  tint: headerTint,
                  dark: dark,
                  disableBlur: reduced,
                  isTablet: isTablet,
                ),
              ),
            ),
          ),
          child,
        ],
      );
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

  static final _capsuleBlur = ImageFilter.blur(
    sigmaX: 10,
    sigmaY: 10,
    tileMode: TileMode.clamp,
  );
}

/// Progressive defocus (variable-sigma) backdrop blur for the floating header.
///
/// Uses disjoint, pixel-snapped horizontal bands with [TileMode.clamp] so total
/// blurred pixel area stays 1x (no chained/stacked blur passes) while smoothly
/// tapering blur radius from full defocus behind the status/tab bar down to
/// crisp feed content across the [bleed] feather zone.
class _HeaderFrost extends StatelessWidget {
  const _HeaderFrost({
    required this.tint,
    required this.dark,
    required this.disableBlur,
    required this.isTablet,
  });

  final Color tint;
  final bool dark;
  final bool disableBlur;
  final bool isTablet;

  static const bleed = 26.0;

  // Phone: 5 progressive defocus bands (total 1x area, zero stacked passes).
  static final _phoneFilters = <ImageFilter>[
    ImageFilter.blur(sigmaX: 14.0, sigmaY: 14.0, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 9.5, sigmaY: 9.5, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 1.0, sigmaY: 1.0, tileMode: TileMode.clamp),
  ];

  // Tablet: 3 lightweight bands to keep high-res framebuffers smooth at 120Hz.
  static final _tabletFilters = <ImageFilter>[
    ImageFilter.blur(sigmaX: 9.0, sigmaY: 9.0, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5, tileMode: TileMode.clamp),
    ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5, tileMode: TileMode.clamp),
  ];

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, bounds) {
      final height = bounds.maxHeight;
      if (height <= bleed) return const SizedBox.shrink();
      final body = height - bleed;
      final edge = body / height;

      final filters = isTablet ? _tabletFilters : _phoneFilters;
      final List<double> rawStops = isTablet
          ? <double>[0.0, body * 0.72, body + bleed * 0.45, height]
          : <double>[
              0.0,
              body * 0.62,
              body,
              body + bleed * 0.34,
              body + bleed * 0.68,
              height,
            ];

      double snap(double y) => (y * dpr).roundToDouble() / dpr;

      return Stack(
        fit: StackFit.expand,
        children: [
          if (!disableBlur)
            for (var i = 0; i < filters.length; i++)
              if (snap(rawStops[i + 1]) - snap(rawStops[i]) > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  top: snap(rawStops[i]),
                  height: snap(rawStops[i + 1]) - snap(rawStops[i]),
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: filters[i],
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [
                    0.0,
                    edge * 0.55,
                    edge,
                    edge + (1.0 - edge) * 0.5,
                    1.0,
                  ],
                  colors: [
                    tint.withValues(
                      alpha: disableBlur ? .98 : (dark ? .86 : .84),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .93 : (dark ? .72 : .68),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .68 : (dark ? .46 : .42),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .28 : (dark ? .18 : .16),
                    ),
                    tint.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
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
