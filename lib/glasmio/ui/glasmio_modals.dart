import 'dart:ui' as ui;

import 'package:PiliPlus/glasmio/core/glasmio_motion.dart';
import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_surface.dart';
import 'package:PiliPlus/utils/feed_back.dart' show enableFeedback;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// iOS 27 `GlasmioAlertDialog` presentation helper following docs/alert-motion.md
/// & docs/design-reference.md:
/// - 300 dp panel, 34 dp continuous corners, 14 dp outer inset
/// - Critically damped 404 ms entrance (`scale: 1.2 -> 1.0`, `alpha: 0 -> 1`)
/// - Smooth fade dismissal (`alpha: 1 -> 0` at identity scale)
/// - `RegularMedium` Liquid Glass surface
Future<T?> showGlasmioDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: GlasmioMotion.alertDuration,
    pageBuilder: (dialogContext, _, _) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: 270.0,
            maxWidth: GlasmioSpacing.alertWidth,
          ),
          child: builder(dialogContext),
        ),
      ),
    ),
    transitionBuilder: (dialogContext, animation, _, child) {
      final bool reduced = MediaQuery.disableAnimationsOf(dialogContext);
      if (reduced) {
        return FadeTransition(opacity: animation, child: child);
      }
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, content) {
          final bool isForward =
              animation.status == AnimationStatus.forward ||
              animation.status == AnimationStatus.completed;
          final double t = (isForward
                  ? GlasmioMotion.alertCurve.transform(
                      animation.value.clamp(0.0, 1.0),
                    )
                  : GlasmioMotion.alertCurve.flipped.transform(
                      animation.value.clamp(0.0, 1.0),
                    ))
              .clamp(0.0, 1.0);
          // docs/alert-motion.md: presentation 1.2 -> 1.0, dismissal stays 1.0.
          final double scale = isForward
              ? GlasmioMotion.alertInitialScale +
                    (1.0 - GlasmioMotion.alertInitialScale) * t
              : 1.0;
          return Opacity(
            opacity: t,
            child: Transform.scale(scale: scale, child: content),
          );
        },
      );
    },
  );
}

/// Glasmio Alert panel container (`34 dp` continuous corners, `RegularMedium` glass).
class GlasmioAlertPanel extends StatelessWidget {
  const GlasmioAlertPanel({
    super.key,
    this.title,
    this.content,
    required this.actions,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(
          Radius.circular(GlasmioShapes.alertRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: glasmio.isDark ? 0.45 : 0.14),
            blurRadius: 32.0,
            offset: const Offset(0.0, 12.0),
          ),
        ],
      ),
      child: GlasmioSurface(
        cornerRadius: GlasmioShapes.alertRadius,
        material: GlasmioMaterialPreset.regularMedium,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 6.0),
                    child: DefaultTextStyle.merge(
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17.0,
                        fontWeight: FontWeight.w600,
                        color: glasmio.content,
                      ),
                      child: title!,
                    ),
                  ),
                if (content != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 2.0, 8.0, 14.0),
                    child: DefaultTextStyle.merge(
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.0,
                        height: 1.35,
                        color: glasmio.secondaryContent,
                      ),
                      child: content!,
                    ),
                  ),
                const SizedBox(height: 6.0),
                if (actions.length == 2)
                  Row(
                    children: [
                      Expanded(child: actions[0]),
                      const SizedBox(width: 10.0),
                      Expanded(child: actions[1]),
                    ],
                  )
                else
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8.0,
                    children: actions,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified iOS 26/27 floating crystal Liquid Glass modal bottom sheet helper.
/// Provides a translucent frosted crystal container with continuous 28dp corners,
/// crisp specular rim, optional title bar with circular close orb, and safe
/// bottom inset.
Future<T?> showGlasmioSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  bool showGrabber = true,
  bool isScrollControlled = true,
  double cornerRadius = 28.0,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.24),
    elevation: 0,
    builder: (sheetCtx) {
      final glasmio = GlasmioColors.of(sheetCtx);
      final bool dark = glasmio.isDark;
      final bool reduced = MediaQuery.disableAnimationsOf(sheetCtx);
      final shape = GlasmioShapes.continuous(cornerRadius);
      final Color fill = dark
          ? (reduced ? const Color(0xEE18181E) : const Color(0xB416161C))
          : (reduced ? const Color(0xF5F7F8FC) : const Color(0xC4FFFFFF));
      final Color rimColor = dark
          ? Colors.white.withValues(alpha: 0.20)
          : Colors.white.withValues(alpha: 0.92);
      final Color grabberColor = dark
          ? const Color(0x52FFFFFF)
          : const Color(0x34000000);
      final Color closeBg = dark
          ? const Color(0x24FFFFFF)
          : const Color(0x10000000);

      Widget body = Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showGrabber)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9.0, bottom: 4.0),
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
              ),
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18.0, 4.0, 14.0, 10.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 17.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: glasmio.content,
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(sheetCtx).maybePop(),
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
                          color: glasmio.secondaryContent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Flexible(child: builder(sheetCtx)),
          ],
        ),
      );

      Widget shell = DecoratedBox(
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
            side: BorderSide(color: rimColor, width: 0.9),
          ),
          color: fill,
        ),
        child: body,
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

      final double bottomPad = MediaQuery.viewInsetsOf(sheetCtx).bottom;
      return Padding(
        padding: EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 12.0 + bottomPad),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: shape,
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.48 : 0.14),
                blurRadius: 28.0,
                spreadRadius: -4.0,
                offset: const Offset(0.0, 10.0),
              ),
            ],
          ),
          child: shell,
        ),
      );
    },
  );
}

/// iOS 27 Glass Sheet frame (`docs/ios-sheet-motion.md`: 38dp top corners,
/// RegularLarge glass surface, centered 36x5dp grabber pill).
class GlasmioSheetFrame extends StatelessWidget {
  const GlasmioSheetFrame({
    super.key,
    required this.child,
    this.showGrabber = true,
  });

  final Widget child;
  final bool showGrabber;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return GlasmioSurface(
      cornerRadius: GlasmioShapes.largeRadius,
      material: GlasmioMaterialPreset.regularLarge,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showGrabber)
            Padding(
              padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
              child: Container(
                width: 36.0,
                height: 5.0,
                decoration: BoxDecoration(
                  color: glasmio.tertiaryContent,
                  borderRadius: const BorderRadius.all(Radius.circular(2.5)),
                ),
              ),
            ),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Item descriptor for [GlasmioPopUpMenu].
class GlasmioPopUpMenuItem {
  const GlasmioPopUpMenuItem({
    required this.label,
    required this.icon,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
}

/// Framework-level iOS 27 Liquid Glass Pop-up Menu (`docs/dropdown-motion.md`):
/// - Native `RegularMedium` glass platter with 28 dp continuous corners
/// - Recovered `0.8 / 0.30 s` spring morph (`GlasmioMotion.menuDampingRatio`)
/// - Full slide-to-select (scrubbing) inside the menu AND continuous
///   press-and-drag directly from an external trigger via
///   [GlasmioPopUpMenuState.updateExternalPointer] / [GlasmioPopUpMenuState.commitExternalPointer]
/// - Smooth sliding hover highlight capsule + haptic detent ticks
class GlasmioPopUpMenu extends StatefulWidget {
  const GlasmioPopUpMenu({
    super.key,
    required this.visible,
    required this.items,
    required this.onSelected,
    required this.onDismiss,
    this.anchorTop = 0.0,
    this.anchorLeft = 16.0,
    this.anchorRight,
    this.width = 204.0,
    this.itemHeight = 44.0,
    this.onProgressChanged,
  });

  final bool visible;
  final List<GlasmioPopUpMenuItem> items;
  final ValueChanged<int> onSelected;
  final VoidCallback onDismiss;
  final double anchorTop;
  final double anchorLeft;
  final double? anchorRight;
  final double width;
  final double itemHeight;
  final ValueChanged<double>? onProgressChanged;

  @override
  State<GlasmioPopUpMenu> createState() => GlasmioPopUpMenuState();
}

class GlasmioPopUpMenuState extends State<GlasmioPopUpMenu>
    with SingleTickerProviderStateMixin {
  static const double _kVerticalPad = 6.0;
  static const double _kHighlightHInset = 6.0;

  final GlobalKey _menuBoxKey = GlobalKey();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  late final GlasmioSpring1D _openSpring;
  late final GlasmioSpring1D _hoverYSpring;
  final GlasmioSpring1D _pressScaleSpring = GlasmioSpring1D(
    value: 1.0,
    stiffness: 420.0,
    damping: 28.0,
    tolerance: 0.0005,
  );
  final GlasmioSpring1D _hoverGlowSpring = GlasmioSpring1D(
    value: 0.0,
    stiffness: 560.0,
    damping: 30.0,
    tolerance: 0.001,
  );

  int? _activePointer;
  int? _hoveredIndex;

  @override
  void initState() {
    super.initState();
    _openSpring = GlasmioSpring1D.fromResponse(
      value: widget.visible ? 1.0 : 0.0,
      dampingRatio: GlasmioMotion.menuDampingRatio,
      response: GlasmioMotion.menuResponse,
      tolerance: 0.001,
    );
    _hoverYSpring = GlasmioSpring1D.fromResponse(
      value: 0.0,
      dampingRatio: 0.86,
      response: 0.14,
      tolerance: 0.05,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant GlasmioPopUpMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible != oldWidget.visible) {
      _openSpring.target = widget.visible ? 1.0 : 0.0;
      if (!widget.visible) {
        _activePointer = null;
        _hoveredIndex = null;
        _pressScaleSpring.target = 1.0;
        _hoverGlowSpring.target = 0.0;
      }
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

    final bool settledOpen = _openSpring.step(dt);
    final bool settledHover = _hoverYSpring.step(dt);
    final bool settledScale = _pressScaleSpring.step(dt);
    final bool settledGlow = _hoverGlowSpring.step(dt);
    widget.onProgressChanged?.call(_openSpring.value.clamp(0.0, 1.0));
    if (mounted) setState(() {});

    if (settledOpen && settledHover && settledScale && settledGlow) {
      _ticker.stop();
    }
  }

  int? _hitTestGlobal(Offset globalPosition) {
    final RenderObject? ro = _menuBoxKey.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    final Offset local = ro.globalToLocal(globalPosition);
    final Size sz = ro.size;
    // Allow generous horizontal tolerance during scrubbing so fingers stay locked.
    if (local.dx < -28.0 ||
        local.dx > sz.width + 28.0 ||
        local.dy < 0.0 ||
        local.dy > sz.height) {
      return null;
    }
    return _hitTestLocalY(local.dy);
  }

  int? _hitTestLocal(Offset localPosition) {
    final double totalH =
        widget.items.length * widget.itemHeight + _kVerticalPad * 2.0;
    if (localPosition.dx < -28.0 ||
        localPosition.dx > widget.width + 28.0 ||
        localPosition.dy < 0.0 ||
        localPosition.dy > totalH) {
      return null;
    }
    return _hitTestLocalY(localPosition.dy);
  }

  int? _hitTestLocalY(double localY) {
    if (widget.items.isEmpty) return null;
    final double y = localY - _kVerticalPad;
    if (y < -6.0 || y > widget.items.length * widget.itemHeight + 6.0) {
      return null;
    }
    return (y / widget.itemHeight)
        .floor()
        .clamp(0, widget.items.length - 1);
  }

  void _setHoveredIndex(int? next) {
    if (next == _hoveredIndex) return;
    final bool hadPrevious = _hoveredIndex != null;
    _hoveredIndex = next;
    _pressScaleSpring.target = next != null ? 1.018 : 1.0;
    _hoverGlowSpring.target = next != null ? 0.65 : 0.0;
    if (next != null) {
      if (enableFeedback) HapticFeedback.selectionClick();
      final double targetY = _kVerticalPad + next * widget.itemHeight;
      if (!hadPrevious) {
        _hoverYSpring.snap(targetY);
      } else {
        _hoverYSpring.target = targetY;
      }
    }
    _ensureTicking();
    if (mounted) setState(() {});
  }

  /// Forwards a continuous press-drag pointer position from an external trigger.
  void updateExternalPointer(Offset globalPosition) {
    if (!widget.visible) return;
    _setHoveredIndex(_hitTestGlobal(globalPosition));
  }

  /// Commits selection when an external press-drag pointer lifts.
  /// Returns true if an item was selected.
  bool commitExternalPointer(Offset globalPosition) {
    final int? hit = _hitTestGlobal(globalPosition) ?? _hoveredIndex;
    _hoveredIndex = null;
    if (mounted) setState(() {});
    if (hit != null) {
      widget.onSelected(hit);
      return true;
    }
    return false;
  }

  /// Cancels an active external press-drag scrub.
  void cancelExternalPointer() {
    _hoveredIndex = null;
    if (mounted) setState(() {});
  }

  void _clearHover() {
    if (_hoveredIndex == null) return;
    _hoveredIndex = null;
    if (mounted) setState(() {});
  }

  void _commitIndex(int? index) {
    _hoveredIndex = null;
    if (mounted) setState(() {});
    if (index != null) {
      widget.onSelected(index);
    } else {
      widget.onDismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    final double progress = reduced
        ? (widget.visible ? 1.0 : 0.0)
        : _openSpring.value;
    if (!widget.visible && progress <= 0.004) {
      return const SizedBox.shrink();
    }

    final glasmio = GlasmioColors.of(context);
    final double clamped = progress.clamp(0.0, 1.0);
    // docs/dropdown-motion.md: dismissed menu scales toward 0.2 while keeping
    // root list opacity intact; spring overshoot preserved on opening.
    final double openScale = reduced
        ? 1.0
        : (GlasmioMotion.menuDismissScale +
                  (1.0 - GlasmioMotion.menuDismissScale) * progress)
              .clamp(0.2, 1.06);
    final double scale = reduced ? 1.0 : openScale * _pressScaleSpring.value;
    final double hoverGlow = reduced
        ? (_hoveredIndex != null ? 0.5 : 0.0)
        : _hoverGlowSpring.value.clamp(0.0, 1.0);
    final double opacity = reduced
        ? (widget.visible ? 1.0 : 0.0)
        : (clamped * 2.8).clamp(0.0, 1.0);

    final double menuHeight =
        widget.items.length * widget.itemHeight + _kVerticalPad * 2.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.visible)
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => widget.onDismiss(),
              child: const SizedBox.expand(),
            ),
          ),
        Positioned(
          top: widget.anchorTop,
          left: widget.anchorRight == null ? widget.anchorLeft : null,
          right: widget.anchorRight,
          child: IgnorePointer(
            ignoring: !widget.visible,
            child: Transform.scale(
              alignment: widget.anchorRight != null
                  ? Alignment.topRight
                  : Alignment.topLeft,
              scale: scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(28.0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: (glasmio.isDark ? 0.42 : 0.10) * opacity,
                      ),
                      blurRadius: 24.0,
                      spreadRadius: -4.0,
                      offset: const Offset(0.0, 8.0),
                    ),
                  ],
                ),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    if (_activePointer != null) return;
                    _activePointer = e.pointer;
                    _setHoveredIndex(_hitTestLocal(e.localPosition));
                  },
                  onPointerMove: (e) {
                    if (e.pointer != _activePointer) return;
                    _setHoveredIndex(_hitTestLocal(e.localPosition));
                  },
                  onPointerUp: (e) {
                    if (e.pointer != _activePointer) return;
                    _activePointer = null;
                    final int? hit =
                        _hitTestLocal(e.localPosition) ?? _hoveredIndex;
                    _commitIndex(hit);
                  },
                  onPointerCancel: (e) {
                    if (e.pointer != _activePointer) return;
                    _activePointer = null;
                    _clearHover();
                  },
                  child: SizedBox(
                    key: _menuBoxKey,
                    width: widget.width,
                    height: menuHeight,
                    child: GlasmioSurface(
                      cornerRadius: 28.0,
                      material: GlasmioMaterialPreset.regularSmall,
                      pressProgress: hoverGlow,
                      transformScale: scale,
                      opacity: opacity,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Stack(
                            children: [
                              if (_hoveredIndex != null)
                                Positioned(
                                  left: _kHighlightHInset,
                                  right: _kHighlightHInset,
                                  top: _hoverYSpring.value,
                                  height: widget.itemHeight,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(18.0),
                                        ),
                                        color: glasmio.isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.14,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.068,
                                              ),
                                        border: Border.all(
                                          color: glasmio.isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.09,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: 0.48,
                                                ),
                                          width: 0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: _kVerticalPad,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (
                                      int i = 0;
                                      i < widget.items.length;
                                      i++
                                    )
                                      _buildMenuRow(
                                        item: widget.items[i],
                                        hovered: _hoveredIndex == i,
                                        glasmio: glasmio,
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
          ),
        ),
      ],
    );
  }

  Widget _buildMenuRow({
    required GlasmioPopUpMenuItem item,
    required bool hovered,
    required GlasmioColors glasmio,
  }) {
    final Color ink = glasmio.content;
    return SizedBox(
      height: widget.itemHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18.0),
        child: Row(
          children: [
            SizedBox(
              width: 24.0,
              child: item.selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 18.0,
                      color: ink,
                    )
                  : null,
            ),
            Icon(
              item.icon,
              size: 19.5,
              color: item.selected || hovered
                  ? ink
                  : ink.withValues(alpha: 0.78),
            ),
            const SizedBox(width: 12.0),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: item.selected || hovered
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
