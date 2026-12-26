import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_surface.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Zero-copy GPU-native Liquid Glass surface engineered for live 60fps video
/// overlays (AVPlayer / Glasmio dark-media `Clear` / `RegularSmall` style).
///
/// Uses real-time GPU `BackdropFilter` directly over the hardware video
/// `Texture` layer (avoiding `toImageSync` stalls during playback), paired with
/// continuous superellipse geometry and a diagonal specular rim.
class GlasmioMediaGlass extends StatelessWidget {
  const GlasmioMediaGlass({
    super.key,
    required this.child,
    this.cornerRadius = 20.0,
    this.blurSigma = 14.0,
    this.tintColor,
    this.padding,
    this.borderAlpha = 0.24,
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
    final Color fill = tintColor ?? const Color(0x66141418);

    Widget body = DecoratedBox(
      decoration: ShapeDecoration(
        color: reduced ? const Color(0xCC16161A) : fill,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
          side: BorderSide(
            color: Colors.white.withValues(alpha: borderAlpha),
            width: 0.75,
          ),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x3D000000),
            blurRadius: 16.0,
            spreadRadius: -3.0,
            offset: Offset(0.0, 5.0),
          ),
        ],
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    if (reduced || blurSigma <= 0.1) {
      return ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: body,
      );
    }

    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: blurSigma,
          sigmaY: blurSigma,
          tileMode: ui.TileMode.clamp,
        ),
        child: body,
      ),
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
          blurSigma: 14.0,
          tintColor: widget.active
              ? glasmio.accent.withValues(alpha: 0.72)
              : (_pressed
                    ? const Color(0x8026262C)
                    : const Color(0x5E141418)),
          borderAlpha: _pressed || widget.active ? 0.36 : 0.24,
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
    this.showGrabber = true,
    this.margin = const EdgeInsets.all(12.0),
    this.cornerRadius = 28.0,
  });

  final Widget child;
  final bool showGrabber;
  final EdgeInsetsGeometry margin;
  final double cornerRadius;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: glasmio.isDark ? 0.44 : 0.14),
              blurRadius: 28.0,
              spreadRadius: -4.0,
              offset: const Offset(0.0, 10.0),
            ),
          ],
        ),
        child: GlasmioSurface(
          cornerRadius: cornerRadius,
          material: GlasmioMaterialPreset.regularLarge,
          child: Material(
            type: MaterialType.transparency,
            child: showGrabber
                ? Column(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0, bottom: 2.0),
                        child: Container(
                          width: 36.0,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: glasmio.tertiaryContent,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(2.5),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: child),
                    ],
                  )
                : child,
          ),
        ),
      ),
    );
  }
}
