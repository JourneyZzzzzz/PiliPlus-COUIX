import 'dart:math' as math;

import 'package:PiliPlus/glasmio/core/glasmio_motion.dart';
import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_surface.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// iOS 27 `GlasmioSwitch` following docs/design-reference.md:
/// - Track: 63 x 28 dp (measured UIKit runtime geometry)
/// - Resting knob: 37 x 24 dp capsule; stretches horizontally on press/drag
/// - On tint: iOS system green (#34C759 light / #30D158 dark) by default
/// - Disabled opacity: 0.5 applied to the whole control
class GlasmioSwitch extends StatefulWidget {
  const GlasmioSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.onTintColor,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? onTintColor;

  @override
  State<GlasmioSwitch> createState() => _GlasmioSwitchState();
}

class _GlasmioSwitchState extends State<GlasmioSwitch>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  late final GlasmioSpring1D _thumbSpring;
  final GlasmioSpring1D _pressSpring = GlasmioSpring1D.fromResponse(
    value: 0.0,
    dampingRatio: 0.78,
    response: 0.24,
    tolerance: 0.002,
  );

  bool _dragging = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _thumbSpring = GlasmioSpring1D.fromResponse(
      value: widget.value ? 1.0 : 0.0,
      dampingRatio: 0.80,
      response: 0.28,
      tolerance: 0.001,
    );
  }

  @override
  void didUpdateWidget(covariant GlasmioSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_dragging) {
      _thumbSpring.target = widget.value ? 1.0 : 0.0;
      _ensureTicking();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    final ticker = _ticker ??= createTicker(_onTick);
    if (!ticker.isActive) {
      _lastTick = Duration.zero;
      ticker.start();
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

    final bool settledThumb = _thumbSpring.step(dt);
    final bool settledPress = _pressSpring.step(dt);
    if (mounted) setState(() {});
    if (settledThumb && settledPress && !_pressed && !_dragging) {
      _ticker?.stop();
    }
  }

  void _toggle() {
    final cb = widget.onChanged;
    if (cb == null) return;
    if (enableFeedback) HapticFeedback.lightImpact();
    cb(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool enabled = widget.onChanged != null;
    final bool dark = glasmio.isDark;
    final bool reduced = MediaQuery.disableAnimationsOf(context);

    final double progress = reduced
        ? (widget.value ? 1.0 : 0.0)
        : _thumbSpring.value.clamp(0.0, 1.0);
    final double press = reduced ? 0.0 : _pressSpring.value.clamp(0.0, 1.0);

    const double trackW = GlasmioSpacing.switchTrackWidth;
    const double trackH = GlasmioSpacing.switchTrackHeight;
    const double baseKnobW = GlasmioSpacing.switchKnobWidth;
    const double baseKnobH = GlasmioSpacing.switchKnobHeight;
    const double inset = (trackH - baseKnobH) * 0.5;

    final double knobW = baseKnobW + 6.0 * press;
    final double knobH = baseKnobH + 3.0 * press;
    final double travel = trackW - inset * 2.0 - knobW;
    final double knobLeft = inset + travel * progress;
    final double knobTop = (trackH - knobH) * 0.5;

    final Color offTrack = dark
        ? const Color(0x52787880)
        : const Color(0x29787880);
    final Color onTrack = widget.onTintColor ?? glasmio.systemGreen;
    final Color trackColor = Color.lerp(offTrack, onTrack, progress)!;

    // Pressed knob turns into crystal-clear liquid glass lens droplet.
    final Color knobFill = Color.lerp(
      Colors.white,
      Colors.white.withValues(alpha: dark ? 0.42 : 0.58),
      press,
    )!;

    Widget control = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled
          ? (_) {
              _pressed = true;
              _pressSpring.target = 1.0;
              _ensureTicking();
            }
          : null,
      onTapUp: enabled
          ? (_) {
              _pressed = false;
              _pressSpring.target = 0.0;
              _ensureTicking();
              _toggle();
            }
          : null,
      onTapCancel: enabled
          ? () {
              _pressed = false;
              _pressSpring.target = 0.0;
              _ensureTicking();
            }
          : null,
      onHorizontalDragStart: enabled
          ? (_) {
              _dragging = true;
              _pressed = true;
              _pressSpring.target = 1.0;
              _ensureTicking();
            }
          : null,
      onHorizontalDragUpdate: enabled
          ? (details) {
              final double next =
                  (_thumbSpring.target + details.delta.dx / (trackW - baseKnobW))
                      .clamp(0.0, 1.0);
              _thumbSpring.target = next;
              _ensureTicking();
            }
          : null,
      onHorizontalDragEnd: enabled
          ? (_) {
              final bool targetBool = _thumbSpring.target >= 0.5;
              _dragging = false;
              _pressed = false;
              _pressSpring.target = 0.0;
              _thumbSpring.target = targetBool ? 1.0 : 0.0;
              _ensureTicking();
              if (targetBool != widget.value) {
                if (enableFeedback) HapticFeedback.lightImpact();
                widget.onChanged?.call(targetBool);
              }
            }
          : null,
      child: SizedBox(
        width: trackW,
        height: trackH,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: trackColor,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(trackH * 0.5),
                  ),
                ),
              ),
            ),
            Positioned(
              left: knobLeft,
              top: knobTop,
              width: knobW,
              height: knobH,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: knobFill,
                  borderRadius: BorderRadius.all(
                    Radius.circular(knobH * 0.5),
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.72 + 0.25 * press),
                    width: 0.7 + 0.4 * press,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.34 : 0.16,
                      ),
                      blurRadius: 6.0 + 4.0 * press,
                      offset: Offset(0.0, 2.0 + 1.0 * press),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!enabled) {
      control = Opacity(opacity: 0.5, child: control);
    }

    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      child: control,
    );
  }
}

/// Floating Liquid Glass icon orb (`44x44` per docs/ios-header-motion.zh-CN.md)
/// or pill button with press scale pulse.
class GlasmioGlassButton extends StatefulWidget {
  const GlasmioGlassButton({
    super.key,
    required this.onTap,
    this.onLongPress,
    required this.child,
    this.width,
    this.height = GlasmioSpacing.headerButtonSize,
    this.cornerRadius,
    this.padding = const EdgeInsets.symmetric(horizontal: 14.0),
    this.material = GlasmioMaterialPreset.regularSmall,
    this.prominent = false,
    this.prominentTint,
    this.semanticLabel,
  });

  const GlasmioGlassButton.icon({
    super.key,
    required this.onTap,
    this.onLongPress,
    required this.child,
    double size = GlasmioSpacing.headerButtonSize,
    this.material = GlasmioMaterialPreset.regularSmall,
    this.prominent = false,
    this.prominentTint,
    this.semanticLabel,
  }) : width = size,
       height = size,
       cornerRadius = size * 0.5,
       padding = EdgeInsets.zero;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final double? width;
  final double height;
  final double? cornerRadius;
  final EdgeInsetsGeometry padding;
  final GlasmioMaterialPreset material;
  final bool prominent;
  final Color? prominentTint;
  final String? semanticLabel;

  @override
  State<GlasmioGlassButton> createState() => _GlasmioGlassButtonState();
}

class _GlasmioGlassButtonState extends State<GlasmioGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final double radius = widget.cornerRadius ?? widget.height * 0.5;
    final Color? tint = widget.prominent
        ? (widget.prominentTint ?? glasmio.accent)
        : widget.prominentTint;

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(radius)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: glasmio.isDark ? 0.28 : 0.05),
            blurRadius: 14.0,
            spreadRadius: -2.0,
            offset: const Offset(0.0, 3.0),
          ),
        ],
      ),
      child: GlasmioSurface(
        cornerRadius: radius,
        material: widget.material,
        pressProgress: _pressed ? 1.0 : 0.0,
        prominentTint: tint,
        child: Padding(
          padding: widget.padding,
          child: Center(child: widget.child),
        ),
      ),
    );

    if (widget.width != null) {
      content = SizedBox(
        width: widget.width,
        height: widget.height,
        child: content,
      );
    } else {
      content = SizedBox(height: widget.height, child: content);
    }

    content = AnimatedScale(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      scale: _pressed && !reduced ? 1.07 : 1.0,
      child: content,
    );

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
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
        child: content,
      ),
    );
  }
}

/// iOS 27 grouped preference / list container (`GlasmioCard` / `GlasmioGroupedList`):
/// 26dp continuous corners, elevated background on grouped canvas, 16dp inset separators.
class GlasmioGroupedCard extends StatelessWidget {
  const GlasmioGroupedCard({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
    this.dividerIndent = 16.0,
    this.showDividers = true,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final double dividerIndent;
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    if (children.isEmpty) return const SizedBox.shrink();

    final list = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      list.add(children[i]);
      if (showDividers && i < children.length - 1) {
        list.add(
          Divider(
            height: 0.5,
            thickness: 0.5,
            indent: dividerIndent,
            endIndent: 0.0,
            color: glasmio.separator,
          ),
        );
      }
    }

    return Padding(
      padding: margin,
      child: Material(
        color: glasmio.elevatedBackground,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(GlasmioShapes.mediumRadius),
          ),
          side: BorderSide(
            color: glasmio.separator.withValues(
              alpha: glasmio.isDark ? 0.50 : 0.30,
            ),
            width: 0.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: list,
        ),
      ),
    );
  }
}

/// iOS 27 Settings-style continuous squircle icon badge (`30x30`, radius 8dp).
class GlasmioIconBadge extends StatelessWidget {
  const GlasmioIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 30.0,
    this.iconSize = 18.0,
    this.iconColor = Colors.white,
    this.cornerRadius = 8.0,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final Color iconColor;
  final double cornerRadius;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: color,
          shape: GlasmioShapes.continuous(cornerRadius),
        ),
        child: Center(
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
  }
}

/// Glasmio circular glass navigation orb icon (`38x38` inside 48x48 AppBar
/// touch target) installed globally via `ThemeData.actionIconTheme` so every
/// secondary AppBar gets the signature iOS 27 `<` / `×` circular Liquid Glass
/// button backed by [GlasmioSurface].
class GlasmioNavOrbIcon extends StatelessWidget {
  const GlasmioNavOrbIcon({super.key, required this.icon, this.size = 18.0});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return SizedBox(
      width: 38.0,
      height: 38.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: glasmio.isDark ? 0.30 : 0.05,
              ),
              blurRadius: 12.0,
              spreadRadius: -1.5,
              offset: const Offset(0.0, 2.0),
            ),
          ],
        ),
        child: GlasmioSurface(
          cornerRadius: 19.0,
          material: GlasmioMaterialPreset.regularSmall,
          child: Center(
            child: Icon(icon, size: size, color: glasmio.content),
          ),
        ),
      ),
    );
  }
}

/// iOS 27 morphing Large Title header:
/// - When [alwaysGlass] is true (e.g. interactive top-left tab pill on Home),
///   renders as a live Liquid Glass capsule at every scroll position using the
///   exact same `regularSmall` material and `GlasmioSpring1D` tactile swell as
///   [FloatingNavigationBar].
/// - Otherwise cross-fades cleanly from a 27sp Large Title into a floating
///   Liquid Glass capsule as the feed scrolls beneath it.
class GlasmioLargeTitleHeader extends StatefulWidget {
  const GlasmioLargeTitleHeader({
    super.key,
    required this.title,
    required this.compactProgress,
    this.onTitleTap,
    this.onTitlePanStart,
    this.onTitlePanUpdate,
    this.onTitlePanEnd,
    this.onTitlePanCancel,
    this.expandedTitleTrailing,
    this.compactTitleTrailing,
    this.pressHighlight = false,
    this.alwaysGlass = false,
    this.trailing,
    this.hideTrailingWhenCompact = true,
  });

  final String title;
  final double compactProgress;
  final VoidCallback? onTitleTap;
  final GestureDragStartCallback? onTitlePanStart;
  final GestureDragUpdateCallback? onTitlePanUpdate;
  final GestureDragEndCallback? onTitlePanEnd;
  final VoidCallback? onTitlePanCancel;
  final Widget? expandedTitleTrailing;
  final Widget? compactTitleTrailing;
  final bool pressHighlight;
  final bool alwaysGlass;
  final Widget? trailing;
  final bool hideTrailingWhenCompact;

  @override
  State<GlasmioLargeTitleHeader> createState() =>
      _GlasmioLargeTitleHeaderState();
}

class _GlasmioLargeTitleHeaderState extends State<GlasmioLargeTitleHeader>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  // Match FloatingNavigationBar's exact spring feel (barScale: 420/28, lift: 560/30).
  final GlasmioSpring1D _scaleSpring = GlasmioSpring1D(
    value: 1.0,
    stiffness: 420.0,
    damping: 28.0,
    tolerance: 0.0005,
  );
  final GlasmioSpring1D _pressSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 560.0,
    damping: 30.0,
    tolerance: 0.001,
  );
  bool _pointerDown = false;

  bool get _isInteractive =>
      widget.onTitleTap != null || widget.onTitlePanStart != null;

  @override
  void initState() {
    super.initState();
    if (widget.pressHighlight) {
      _pressSpring.snap(0.55);
    }
  }

  @override
  void didUpdateWidget(covariant GlasmioLargeTitleHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pressHighlight != oldWidget.pressHighlight) {
      _pressSpring.target = _pointerDown
          ? 1.0
          : (widget.pressHighlight ? 0.55 : 0.0);
      if (!_pointerDown) {
        _scaleSpring.target = widget.pressHighlight ? 1.024 : 1.0;
      }
      _ensureTicking();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _lastTick = Duration.zero;
      _ticker!.start();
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
    final bool settledScale = _scaleSpring.step(dt);
    final bool settledPress = _pressSpring.step(dt);
    if (mounted) setState(() {});
    if (settledScale && settledPress && !_pointerDown) {
      _ticker?.stop();
    }
  }

  void _onPointerDown() {
    if (!_isInteractive) return;
    _pointerDown = true;
    if (enableFeedback) HapticFeedback.selectionClick();
    _scaleSpring.target = 1.058;
    _pressSpring.target = 1.0;
    _ensureTicking();
  }

  void _onPointerRelease() {
    if (!_pointerDown) return;
    _pointerDown = false;
    _scaleSpring.target = widget.pressHighlight ? 1.024 : 1.0;
    _pressSpring.target = widget.pressHighlight ? 0.55 : 0.0;
    _ensureTicking();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final double t = widget.compactProgress.clamp(0.0, 1.0);
    final double expandedOpacity = widget.alwaysGlass
        ? 0.0
        : (1.0 - t * 1.9).clamp(0.0, 1.0);
    final double compactOpacity = widget.alwaysGlass
        ? 1.0
        : ((t - 0.20) * 1.65).clamp(0.0, 1.0);
    final double pillScale = reduced ? 1.0 : _scaleSpring.value;
    final double pressGlow = reduced
        ? (widget.pressHighlight ? 0.55 : 0.0)
        : _pressSpring.value.clamp(0.0, 1.0);

    final Widget largeTitle = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTitleTap,
      onPanStart: widget.onTitlePanStart,
      onPanUpdate: widget.onTitlePanUpdate,
      onPanEnd: widget.onTitlePanEnd,
      onPanCancel: widget.onTitlePanCancel,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 27.0,
                height: 1.08,
                letterSpacing: -0.3,
                fontWeight: FontWeight.w600,
                color: glasmio.content,
              ),
            ),
            if (widget.expandedTitleTrailing != null) ...[
              const SizedBox(width: 4.0),
              widget.expandedTitleTrailing!,
            ],
          ],
        ),
      ),
    );

    final Widget? pillTrailing =
        widget.compactTitleTrailing ?? widget.expandedTitleTrailing;
    const double pillHeight = GlasmioSpacing.headerButtonSize;
    const double pillRadius = pillHeight * 0.5;
    final Widget compactGlassPill = Transform.scale(
      scale: pillScale,
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(pillRadius)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: (glasmio.isDark ? 0.28 : 0.055) * compactOpacity,
              ),
              blurRadius: 12.0 + 4.0 * pressGlow,
              spreadRadius: -2.0,
              offset: Offset(0.0, 6.0 + 2.0 * pressGlow),
            ),
          ],
        ),
        child: SizedBox(
          height: pillHeight,
          child: GlasmioSurface(
            cornerRadius: pillRadius,
            material: GlasmioMaterialPreset.regularSmall,
            pressProgress: pressGlow,
            transformScale: pillScale,
            opacity: compactOpacity,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _onPointerDown(),
              onPointerUp: (_) => _onPointerRelease(),
              onPointerCancel: (_) => _onPointerRelease(),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTitleTap,
                onPanStart: widget.onTitlePanStart,
                onPanUpdate: widget.onTitlePanUpdate,
                onPanEnd: widget.onTitlePanEnd,
                onPanCancel: widget.onTitlePanCancel,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.alwaysGlass ? 16.0 : 14.0,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: widget.alwaysGlass ? 16.0 : 15.0,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: glasmio.content,
                        ),
                      ),
                      if (pillTrailing != null) ...[
                        const SizedBox(width: 4.0),
                        pillTrailing,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (expandedOpacity > 0.01)
              IgnorePointer(
                ignoring: expandedOpacity < 0.35,
                child: Opacity(
                  opacity: expandedOpacity,
                  child: largeTitle,
                ),
              ),
            if (compactOpacity > 0.01)
              IgnorePointer(
                ignoring: compactOpacity < 0.35,
                child: compactGlassPill,
              ),
          ],
        ),
        const Spacer(),
        if (widget.trailing != null)
          if (widget.hideTrailingWhenCompact)
            if (expandedOpacity > 0.01)
              IgnorePointer(
                ignoring: expandedOpacity < 0.4,
                child: Opacity(
                  opacity: expandedOpacity,
                  child: Transform.scale(
                    scale: 0.88 + 0.12 * expandedOpacity,
                    child: widget.trailing,
                  ),
                ),
              )
            else
              const SizedBox.shrink()
          else
            widget.trailing!,
      ],
    );
  }
}

/// Inset continuous capsule indicator for global [TabBarThemeData.indicator]
/// across all secondary and tertiary pages.
class GlasmioTabPillIndicator extends Decoration {
  const GlasmioTabPillIndicator({
    required this.color,
    this.insets = const EdgeInsets.symmetric(horizontal: 3.0, vertical: 6.0),
    this.radius = 18.0,
  });

  final Color color;
  final EdgeInsets insets;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _GlasmioTabPillPainter(this);
}

class _GlasmioTabPillPainter extends BoxPainter {
  _GlasmioTabPillPainter(this.decoration);

  final GlasmioTabPillIndicator decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final Size size = configuration.size ?? Size.zero;
    if (size.isEmpty) return;
    final Rect rect = decoration.insets.deflateRect(offset & size);
    if (rect.width <= 0 || rect.height <= 0) return;
    final RRect rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(decoration.radius),
    );
    canvas.drawRRect(rrect, Paint()..color = decoration.color);
  }
}

/// iOS 27 section title (`docs/design-reference.md`: 39dp minHeight, 16dp inset, 9dp bottom).
class GlasmioSectionTitle extends StatelessWidget {
  const GlasmioSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: GlasmioSpacing.sectionTitleMinHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32.0, 12.0, 16.0, 9.0),
        child: Align(
          alignment: AlignmentDirectional.bottomStart,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.0,
              fontWeight: FontWeight.w400,
              color: glasmio.secondaryContent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Framework-level iOS 26/27 3-piece floating Liquid Glass bottom dock:
/// `[ optional left orb ]  [ floating segmented glass pill ]  [ optional right orb ]`
///
/// Designed for detail pages (e.g. Video Detail `<` + `[ 简介 | 评论 ]` + `弹+`)
/// hosted inside [GlasmioBackdropHost] so scrolling content flows underneath
/// the translucent Liquid Glass pills.
class GlasmioFloatingSegmentedDock extends StatelessWidget {
  const GlasmioFloatingSegmentedDock({
    super.key,
    required this.tabs,
    required this.controller,
    this.onActiveTabTap,
    this.leftOrb,
    this.rightOrb,
    this.height = 50.0,
  });

  final List<String> tabs;
  final TabController controller;
  final VoidCallback? onActiveTabTap;
  final Widget? leftOrb;
  final Widget? rightOrb;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool dark = glasmio.isDark;
    final double pillRadius = height * 0.5;

    final Widget? centerPill = tabs.isEmpty
        ? null
        : LayoutBuilder(
            builder: (context, constraints) {
              final int count = tabs.length;
              final double minW = math.min(140.0, constraints.maxWidth);
              final double targetW = (count * 94.0).clamp(
                minW,
                constraints.maxWidth,
              );
              const double hPad = 4.0;
              const double vPad = 4.0;
              final double innerW = targetW - hPad * 2.0;
              final double segW = innerW / count;
              final double indicatorH = height - vPad * 2.0;

              return Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(pillRadius)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: dark ? 0.34 : 0.075,
                        ),
                        blurRadius: 18.0,
                        spreadRadius: -3.0,
                        offset: const Offset(0.0, 6.0),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    width: targetW,
                    height: height,
                    child: GlasmioSurface(
                      cornerRadius: pillRadius,
                      material: GlasmioMaterialPreset.regularSmall,
                      child: Material(
                        type: MaterialType.transparency,
                        child: AnimatedBuilder(
                          animation: controller.animation ?? controller,
                          builder: (context, _) {
                            final double animVal =
                                (controller.animation?.value ??
                                        controller.index.toDouble())
                                    .clamp(0.0, (count - 1).toDouble());
                            final int visualIdx = animVal.round().clamp(
                              0,
                              count - 1,
                            );
                            return Stack(
                              children: [
                                if (count > 1)
                                  Positioned(
                                    left: hPad + animVal * segW,
                                    top: vPad,
                                    width: segW,
                                    height: indicatorH,
                                    child: IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.all(
                                            Radius.circular(indicatorH * 0.5),
                                          ),
                                          color: dark
                                              ? Colors.white.withValues(
                                                  alpha: 0.14,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.068,
                                                ),
                                          border: Border.all(
                                            color: dark
                                                ? Colors.white.withValues(
                                                    alpha: 0.08,
                                                  )
                                                : Colors.white.withValues(
                                                    alpha: 0.45,
                                                  ),
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: hPad,
                                  ),
                                  child: Row(
                                    children: [
                                      for (int i = 0; i < count; i++)
                                        Expanded(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              if (enableFeedback) {
                                                HapticFeedback.selectionClick();
                                              }
                                              if (controller.index == i) {
                                                onActiveTabTap?.call();
                                              } else {
                                                controller.animateTo(i);
                                              }
                                            },
                                            child: Center(
                                              child: Text(
                                                tabs[i],
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: i == visualIdx
                                                      ? FontWeight.w500
                                                      : FontWeight.w400,
                                                  color: i == visualIdx
                                                      ? glasmio.content
                                                      : glasmio.content
                                                            .withValues(
                                                              alpha: dark
                                                                  ? 0.68
                                                                  : 0.72,
                                                            ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ?leftOrb,
          if (leftOrb != null) const SizedBox(width: 12.0),
          Expanded(child: centerPill ?? const SizedBox.shrink()),
          if (rightOrb != null) const SizedBox(width: 12.0),
          ?rightOrb,
        ],
      ),
    );
  }
}

/// Resolution-independent native iOS 12-petal activity indicator replacing
/// Material 3 Expressive morphing blobs and `CircularProgressIndicator`.
///
/// When [progress] is `null`, spins continuously clockwise.
/// When [progress] is in `0.0..1.0`, pauses animation and reveals petals
/// progressively clockwise (matching iOS `CupertinoActivityIndicator.partiallyRevealed`).
class GlasmioActivityIndicator extends StatefulWidget {
  const GlasmioActivityIndicator({
    super.key,
    this.radius = 12.0,
    this.color,
    this.progress,
  });

  final double radius;
  final Color? color;
  final double? progress;

  @override
  State<GlasmioActivityIndicator> createState() =>
      _GlasmioActivityIndicatorState();
}

class _GlasmioActivityIndicatorState extends State<GlasmioActivityIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: const Duration(milliseconds: 900),
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    if (widget.progress == null) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(GlasmioActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress == null && !_controller.isAnimating) {
      _controller.repeat();
    } else if (widget.progress != null && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color tickColor =
        widget.color ?? GlasmioColors.of(context).secondaryContent;
    final double size = widget.radius * 2.0;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlasmioActivityPainter(
          position: _controller,
          color: tickColor,
          radius: widget.radius,
          progress: widget.progress,
        ),
      ),
    );
  }
}

class _GlasmioActivityPainter extends CustomPainter {
  _GlasmioActivityPainter({
    required this.position,
    required this.color,
    required this.radius,
    required this.progress,
  }) : super(repaint: progress == null ? position : null);

  static const int _tickCount = 12;
  static const List<int> _alphaValues = <int>[
    47,
    47,
    47,
    47,
    72,
    97,
    122,
    147,
    172,
    197,
    222,
    247,
  ];

  final Animation<double> position;
  final Color color;
  final double radius;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..style = PaintingStyle.fill;
    final double tickWidth = radius * 0.19;
    final double tickLength = radius * 0.52;
    final double innerRadius = radius - tickLength;
    final RRect tickRRect = RRect.fromLTRBXY(
      -tickWidth * 0.5,
      -radius,
      tickWidth * 0.5,
      -innerRadius,
      tickWidth * 0.5,
      tickWidth * 0.5,
    );

    canvas
      ..save()
      ..translate(size.width * 0.5, size.height * 0.5);

    final double? p = progress;
    if (p != null) {
      final double clamped = p.clamp(0.0, 1.0);
      final double visibleTicks = clamped * _tickCount;
      final int fullTicks = visibleTicks.floor();
      final double partialAlpha = visibleTicks - fullTicks;
      for (int i = 0; i < _tickCount; i++) {
        double alphaFactor = 0.0;
        if (i < fullTicks) {
          alphaFactor = 1.0;
        } else if (i == fullTicks && partialAlpha > 0.01) {
          alphaFactor = partialAlpha;
        }
        if (alphaFactor > 0.01) {
          paint.color = color.withAlpha((195 * alphaFactor).round());
          canvas.drawRRect(tickRRect, paint);
        }
        canvas.rotate(2.0 * math.pi / _tickCount);
      }
    } else {
      final int activeTick = (position.value * _tickCount).floor();
      for (int i = 0; i < _tickCount; i++) {
        final int t = (i - activeTick) % _tickCount;
        paint.color = color.withAlpha(_alphaValues[t]);
        canvas.drawRRect(tickRRect, paint);
        canvas.rotate(2.0 * math.pi / _tickCount);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlasmioActivityPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.progress != progress;
}
