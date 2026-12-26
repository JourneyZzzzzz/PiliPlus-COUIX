import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Paints iOS 26/27 AVPlayer directional dual-lobe Fresnel specular rim
/// (bright upper-left key highlight + subtle lower-right counter-caustic,
/// fading smoothly along the side grazing zones) over a continuous capsule.
class _GlasmioMediaRimPainter extends CustomPainter {
  const _GlasmioMediaRimPainter({
    required this.cornerRadius,
    required this.highlightAlpha,
    required this.strokeWidth,
  });

  final double cornerRadius;
  final double highlightAlpha;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double r = math.min(
      cornerRadius,
      math.min(size.width, size.height) * 0.5,
    );
    final RRect outer = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth * 0.5),
      Radius.circular(math.max(0.0, r - strokeWidth * 0.5)),
    );

    final double keyA = (highlightAlpha * 1.0).clamp(0.0, 0.92);
    final double fillA = (highlightAlpha * 0.62).clamp(0.0, 0.72);
    final double sideA = (highlightAlpha * 0.16).clamp(0.0, 0.28);

    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: 0.0,
        endAngle: math.pi * 2.0,
        colors: [
          Colors.white.withValues(alpha: sideA), // 0 deg (right)
          Colors.white.withValues(alpha: fillA), // 45 deg (bottom-right)
          Colors.white.withValues(alpha: sideA), // 135 deg (bottom-left)
          Colors.white.withValues(alpha: keyA), // 225 deg (top-left key)
          Colors.white.withValues(alpha: keyA * 0.72), // 285 deg (top)
          Colors.white.withValues(alpha: sideA), // 360 deg (right)
        ],
        stops: const [0.0, 0.14, 0.38, 0.63, 0.79, 1.0],
      ).createShader(rect);

    canvas.drawRRect(outer, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _GlasmioMediaRimPainter oldDelegate) =>
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.highlightAlpha != highlightAlpha ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Zero-copy GPU-native Liquid Glass surface engineered for live 60fps video
/// overlays (AVPlayer / Glasmio dark-media `Clear` / `RegularSmall` style).
///
/// Uses high-sigma GPU `BackdropFilter` directly over the hardware video
/// `Texture` layer (avoiding `toImageSync` stalls during playback), paired with
/// an internal vertical optical sheen gradient and a dual-lobe directional
/// Fresnel specular rim so video highlights glow genuinely through the glass.
class GlasmioMediaGlass extends StatelessWidget {
  const GlasmioMediaGlass({
    super.key,
    required this.child,
    this.cornerRadius = 20.0,
    this.blurSigma = 10.0,
    this.tintColor,
    this.padding,
    this.borderAlpha = 0.76,
  });

  final Widget child;
  final double cornerRadius;
  final double blurSigma;
  final Color? tintColor;
  final EdgeInsetsGeometry? padding;
  final double borderAlpha;

  @override
  Widget build(BuildContext context) {
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final shape = GlasmioShapes.continuous(cornerRadius);
    final Color fill = tintColor ?? const Color(0x360C0C10);

    Widget inner = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        gradient: reduced
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x28FFFFFF),
                  Color(0x05FFFFFF),
                  Color(0x16FFFFFF),
                ],
                stops: [0.0, 0.48, 1.0],
              ),
        color: reduced ? const Color(0xCC16161A) : null,
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          color: reduced ? Colors.transparent : fill,
        ),
        child: CustomPaint(
          foregroundPainter: _GlasmioMediaRimPainter(
            cornerRadius: cornerRadius,
            highlightAlpha: reduced ? 0.28 : borderAlpha,
            strokeWidth: 1.15,
          ),
          child: padding != null ? Padding(padding: padding!, child: child) : child,
        ),
      ),
    );

    final Widget clipped = (reduced || blurSigma <= 0.1)
        ? ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: inner,
          )
        : ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
                tileMode: ui.TileMode.clamp,
              ),
              child: inner,
            ),
          );

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: const [
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 18.0,
            spreadRadius: -3.0,
            offset: Offset(0.0, 6.0),
          ),
        ],
      ),
      child: clipped,
    );
  }
}

/// Circular iOS 27 Liquid Glass media orb button (lock, screenshot, etc.)
/// with responsive `1.07x` press scale pulse.
class GlasmioMediaOrb extends StatefulWidget {
  const GlasmioMediaOrb({
    super.key,
    required this.icon,
    required this.onTap,
    this.onLongPress,
    this.tooltip,
    this.size = 40.0,
    this.active = false,
  });

  final Widget icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final double size;
  final bool active;

  @override
  State<GlasmioMediaOrb> createState() => _GlasmioMediaOrbState();
}

class _GlasmioMediaOrbState extends State<GlasmioMediaOrb> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final glasmio = GlasmioColors.of(context);

    Widget orb = AnimatedScale(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      scale: _pressed && !reduced ? 1.08 : 1.0,
      child: SizedBox.square(
        dimension: widget.size,
        child: GlasmioMediaGlass(
          cornerRadius: widget.size * 0.5,
          blurSigma: 10.0,
          tintColor: widget.active
              ? glasmio.accent.withValues(alpha: 0.72)
              : (_pressed
                    ? const Color(0x5C26262E)
                    : const Color(0x360C0C10)),
          borderAlpha: _pressed || widget.active ? 0.88 : 0.76,
          child: Center(child: widget.icon),
        ),
      ),
    );

    orb = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null
          ? (_) => setState(() => _pressed = true)
          : null,
      onTapUp: widget.onTap != null
          ? (_) {
              setState(() => _pressed = false);
              if (enableFeedback) HapticFeedback.selectionClick();
              widget.onTap?.call();
            }
          : null,
      onTapCancel: () {
        if (_pressed) setState(() => _pressed = false);
      },
      onLongPress: widget.onLongPress,
      child: orb,
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip, child: orb);
    }
    return orb;
  }
}

/// Merged multi-action dark-media Liquid Glass capsule pill for AVPlayer /
/// Glasmio media toolbars (`[ 1080P+ | 弹幕 ]`, `[ 发弹幕 | ⚙ ]`).
///
/// Automatically inserts `0.75dp` translucent vertical hairlines between
/// adjacent segments and shares one continuous GPU-blurred capsule shell.
class GlasmioMediaPillGroup extends StatelessWidget {
  const GlasmioMediaPillGroup({
    super.key,
    required this.segments,
    this.height = 40.0,
    this.blurSigma = 10.0,
    this.tintColor = const Color(0x360C0C10),
    this.borderAlpha = 0.76,
  });

  final List<Widget> segments;
  final double height;
  final double blurSigma;
  final Color tintColor;
  final double borderAlpha;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    final children = <Widget>[];
    for (int i = 0; i < segments.length; i++) {
      children.add(segments[i]);
      if (i < segments.length - 1) {
        children.add(
          Container(
            width: 0.75,
            height: height * 0.46,
            color: const Color(0x45FFFFFF),
          ),
        );
      }
    }
    return SizedBox(
      height: height,
      child: GlasmioMediaGlass(
        cornerRadius: height * 0.5,
        blurSigma: blurSigma,
        tintColor: tintColor,
        borderAlpha: borderAlpha,
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
      ),
    );
  }
}

/// Individual touch segment inside [GlasmioMediaPillGroup] with clean hit
/// area, subtle press feedback, and optional tooltip.
class GlasmioMediaSegmentButton extends StatefulWidget {
  const GlasmioMediaSegmentButton({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.tooltip,
    this.horizontalPadding = 11.0,
    this.minWidth = 38.0,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final double horizontalPadding;
  final double minWidth;

  @override
  State<GlasmioMediaSegmentButton> createState() =>
      _GlasmioMediaSegmentButtonState();
}

class _GlasmioMediaSegmentButtonState extends State<GlasmioMediaSegmentButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    Widget body = ConstrainedBox(
      constraints: BoxConstraints(minWidth: widget.minWidth),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 90),
            opacity: _pressed ? 0.55 : 1.0,
            child: widget.child,
          ),
        ),
      ),
    );

    if (widget.onTap != null || widget.onLongPress != null) {
      body = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          if (enableFeedback) HapticFeedback.selectionClick();
          widget.onTap?.call();
        },
        onTapCancel: () {
          if (_pressed) setState(() => _pressed = false);
        },
        onLongPress: widget.onLongPress,
        child: body,
      );
    }

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip, child: body);
    }
    return body;
  }
}

/// Fullscreen floating dark-media Liquid Glass title capsule (`40dp` height).
class GlasmioMediaTitlePill extends StatelessWidget {
  const GlasmioMediaTitlePill({
    super.key,
    required this.child,
    this.leading,
    this.onTap,
    this.height = 40.0,
    this.maxWidth = 360.0,
  });

  final Widget child;
  final Widget? leading;
  final VoidCallback? onTap;
  final double height;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    Widget pill = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, minHeight: height),
      child: SizedBox(
        height: height,
        child: GlasmioMediaGlass(
          cornerRadius: height * 0.5,
          blurSigma: 10.0,
          tintColor: const Color(0x360C0C10),
          borderAlpha: 0.72,
          padding: EdgeInsets.only(
            left: leading != null ? 10.0 : 16.0,
            right: 16.0,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 6.0),
              ],
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: pill,
      );
    }
    return pill;
  }
}

/// Floating frosted Liquid Glass capsule pill for player HUDs (speed badge,
/// seek timestamp, buffering status, double-tap seek, restore-scale pill).
class GlasmioMediaHudPill extends StatelessWidget {
  const GlasmioMediaHudPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
    this.cornerRadius = 22.0,
    this.tintColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double cornerRadius;
  final Color? tintColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget glass = GlasmioMediaGlass(
      cornerRadius: cornerRadius,
      blurSigma: 15.0,
      tintColor: tintColor ?? const Color(0x6B141418),
      borderAlpha: 0.26,
      padding: padding,
      child: child,
    );
    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: glass,
      );
    }
    return glass;
  }
}

/// Glasmio `GlasmioVolumeSlider`-inspired capsule HUD meter for player
/// volume & brightness swipe gestures (icon + filled glass bar + tabular %).
class GlasmioMediaMeterHud extends StatelessWidget {
  const GlasmioMediaMeterHud({
    super.key,
    required this.icon,
    required this.value,
    this.accentColor,
  });

  final IconData icon;
  final double value;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final double clamped = value.clamp(0.0, 1.0);
    final Color fill = accentColor ?? Colors.white;

    return GlasmioMediaGlass(
      cornerRadius: 24.0,
      blurSigma: 16.0,
      tintColor: const Color(0x70141418),
      borderAlpha: 0.28,
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 19.0),
          const SizedBox(width: 10.0),
          SizedBox(
            width: 96.0,
            height: 6.0,
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(3.0)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Color(0x38FFFFFF)),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: clamped,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(3.0),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10.0),
          SizedBox(
            width: 36.0,
            child: Text(
              '${(clamped * 100.0).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Unified iOS 27 Liquid Glass container for player bottom/side sheets
/// (settings, playback speed, video/audio quality, decoder, danmaku options).
class GlasmioPlayerSheetContainer extends StatelessWidget {
  const GlasmioPlayerSheetContainer({
    super.key,
    required this.child,
    this.title,
    this.onClose,
    this.showGrabber = true,
    this.margin = const EdgeInsets.all(12.0),
    this.cornerRadius = 28.0,
  });

  final Widget child;
  final String? title;
  final VoidCallback? onClose;
  final bool showGrabber;
  final EdgeInsetsGeometry margin;
  final double cornerRadius;

  @override
  Widget build(BuildContext context) {
    final bool isLandscape = !MediaQuery.isPortraitOf(context);
    final bool useDarkGlass = isLandscape || GlasmioColors.of(context).isDark;
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final shape = GlasmioShapes.continuous(cornerRadius);
    final Color surfaceFill = useDarkGlass
        ? (reduced ? const Color(0xEC16161C) : const Color(0xA614141A))
        : (reduced ? const Color(0xF2F6F7FB) : const Color(0xAAFFFFFF));
    final Color grabberColor = useDarkGlass
        ? const Color(0x52FFFFFF)
        : const Color(0x34000000);
    final Color titleColor = useDarkGlass
        ? const Color(0xF5FFFFFF)
        : const Color(0xF014151A);
    final Color closeBg = useDarkGlass
        ? const Color(0x24FFFFFF)
        : const Color(0x12000000);

    Widget? header;
    if (title != null) {
      header = Padding(
        padding: const EdgeInsets.fromLTRB(18.0, 6.0, 14.0, 10.0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title!,
                style: TextStyle(
                  fontSize: 17.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: titleColor,
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose ?? () => Navigator.of(context).maybePop(),
              child: Container(
                width: 30.0,
                height: 30.0,
                decoration: BoxDecoration(
                  color: closeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 17.0,
                  color: titleColor.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget sheetContent = Material(
      type: MaterialType.transparency,
      child: (showGrabber || header != null)
          ? Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                if (showGrabber)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0, bottom: 2.0),
                    child: Container(
                      width: 36.0,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: grabberColor,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(2.5),
                        ),
                      ),
                    ),
                  ),
                if (header != null) header,
                Expanded(child: child),
              ],
            )
          : child,
    );

    if (isLandscape) {
      sheetContent = Theme(data: ThemeUtils.darkTheme, child: sheetContent);
    }

    Widget shell = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        color: surfaceFill,
      ),
      child: CustomPaint(
        foregroundPainter: _GlasmioMediaRimPainter(
          cornerRadius: cornerRadius,
          highlightAlpha: useDarkGlass ? 0.56 : 0.92,
          strokeWidth: 0.95,
        ),
        child: sheetContent,
      ),
    );

    shell = ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: reduced
          ? shell
          : BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: 11.0,
                sigmaY: 11.0,
                tileMode: ui.TileMode.clamp,
              ),
              child: shell,
            ),
    );

    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: useDarkGlass ? 0.48 : 0.14),
              blurRadius: 28.0,
              spreadRadius: -4.0,
              offset: const Offset(0.0, 10.0),
            ),
          ],
        ),
        child: shell,
      ),
    );
  }
}
