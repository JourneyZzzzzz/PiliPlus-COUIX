import 'dart:ui' show FragmentProgram, FragmentShader, ImageFilter, TileMode;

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
        children: [
          Positioned.fill(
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

/// Single-pass continuous per-pixel optical defocus blur for the floating
/// header, strictly confined to the header bounds so un-scrolled first-row
/// cards are never obscured.
///
/// Uses an Impeller GLSL [FragmentShader] (`shaders/defocus_blur.frag`) via
/// [ImageFilter.shader] for zero-banding progressive bokeh defocus; falls back
/// to a single [ImageFilter.blur] on non-Impeller backends.
class _HeaderFrost extends StatefulWidget {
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

  @override
  State<_HeaderFrost> createState() => _HeaderFrostState();
}

class _HeaderFrostState extends State<_HeaderFrost> {
  static Future<FragmentProgram?>? _programFuture;
  static FragmentProgram? _cachedProgram;

  static final _fallbackBlur = ImageFilter.blur(
    sigmaX: 12,
    sigmaY: 12,
    tileMode: TileMode.clamp,
  );

  FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _initShader();
  }

  void _initShader() {
    if (!ImageFilter.isShaderFilterSupported) return;
    final cached = _cachedProgram;
    if (cached != null) {
      _shader = cached.fragmentShader();
      return;
    }
    _programFuture ??= FragmentProgram.fromAsset('shaders/defocus_blur.frag')
        .then<FragmentProgram?>((program) {
          _cachedProgram = program;
          return program;
        })
        .catchError((Object _) => null);
    _programFuture!.then((program) {
      if (!mounted || program == null || _shader != null) return;
      setState(() {
        _shader = program.fragmentShader();
      });
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final disableBlur = widget.disableBlur;
    final dark = widget.dark;
    final tint = widget.tint;
    final maxRadiusDp = widget.isTablet ? 8.5 : 11.0;

    return LayoutBuilder(
      builder: (context, bounds) {
        final height = bounds.maxHeight;
        if (height <= 0) return const SizedBox.shrink();

        final ImageFilter? filter;
        if (disableBlur) {
          filter = null;
        } else if (_shader case final shader?) {
          shader
            ..setFloat(2, maxRadiusDp * dpr)
            ..setFloat(3, height * dpr);
          filter = ImageFilter.shader(shader);
        } else {
          filter = _fallbackBlur;
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            if (filter != null)
              ClipRect(
                child: BackdropFilter(
                  filter: filter,
                  child: const SizedBox.expand(),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.38, 0.68, 0.88, 1.0],
                  colors: [
                    tint.withValues(
                      alpha: disableBlur ? .98 : (dark ? .82 : .80),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .90 : (dark ? .62 : .58),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .56 : (dark ? .30 : .26),
                    ),
                    tint.withValues(
                      alpha: disableBlur ? .18 : (dark ? .08 : .07),
                    ),
                    tint.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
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
