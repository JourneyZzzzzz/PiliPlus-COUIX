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
      final CurvedAnimation curved = CurvedAnimation(
        parent: animation,
        curve: GlasmioMotion.alertCurve,
        reverseCurve: GlasmioMotion.alertCurve.flipped,
      );
      return AnimatedBuilder(
        animation: curved,
        child: child,
        builder: (context, content) {
          final double t = curved.value;
          final bool isForward =
              animation.status == AnimationStatus.forward ||
              animation.status == AnimationStatus.completed;
          // docs/alert-motion.md: presentation 1.2 -> 1.0, dismissal stays 1.0.
          final double scale = isForward
              ? GlasmioMotion.alertInitialScale +
                    (1.0 - GlasmioMotion.alertInitialScale) * t
              : 1.0;
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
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

  int? _hoveredIndex;
  bool _inPan = false;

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
        _hoveredIndex = null;
        _inPan = false;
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
    widget.onProgressChanged?.call(_openSpring.value.clamp(0.0, 1.0));
    if (mounted) setState(() {});

    if (settledOpen && settledHover) {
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
    if (next != null) {
      if (enableFeedback) HapticFeedback.selectionClick();
      final double targetY = _kVerticalPad + next * widget.itemHeight;
      if (!hadPrevious) {
        _hoverYSpring.snap(targetY);
      } else {
        _hoverYSpring.target = targetY;
        _ensureTicking();
      }
    }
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
    _inPan = false;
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
    _inPan = false;
    _hoveredIndex = null;
    if (mounted) setState(() {});
  }

  void _clearHover() {
    if (_hoveredIndex == null) return;
    _hoveredIndex = null;
    if (mounted) setState(() {});
  }

  void _commitIndex(int? index) {
    _inPan = false;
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
    final double scale = reduced
        ? 1.0
        : (GlasmioMotion.menuDismissScale +
                  (1.0 - GlasmioMotion.menuDismissScale) * progress)
              .clamp(0.2, 1.06);
    final double opacity = reduced
        ? (widget.visible ? 1.0 : 0.0)
        : (clamped * 1.45).clamp(0.0, 1.0);

    final double menuHeight =
        widget.items.length * widget.itemHeight + _kVerticalPad * 2.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.visible)
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onDismiss,
            child: const SizedBox.expand(),
          ),
        Positioned(
          top: widget.anchorTop,
          left: widget.anchorLeft,
          child: IgnorePointer(
            ignoring: !widget.visible,
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(
                alignment: Alignment.topLeft,
                scale: scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(28.0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: glasmio.isDark ? 0.42 : 0.10,
                        ),
                        blurRadius: 24.0,
                        spreadRadius: -4.0,
                        offset: const Offset(0.0, 8.0),
                      ),
                    ],
                  ),
                  child: Listener(
                    onPointerCancel: (_) {
                      _inPan = false;
                      _clearHover();
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) =>
                          _setHoveredIndex(_hitTestLocal(d.localPosition)),
                      onTapUp: (d) {
                        final int? hit =
                            _hitTestLocal(d.localPosition) ?? _hoveredIndex;
                        _commitIndex(hit);
                      },
                      onPanStart: (d) {
                        _inPan = true;
                        _setHoveredIndex(_hitTestLocal(d.localPosition));
                      },
                      onPanUpdate: (d) {
                        _setHoveredIndex(_hitTestLocal(d.localPosition));
                      },
                      onPanEnd: (_) {
                        _inPan = false;
                        _commitIndex(_hoveredIndex);
                      },
                      onPanCancel: () {
                        if (_inPan) {
                          _inPan = false;
                          _clearHover();
                        }
                      },
                      child: SizedBox(
                      key: _menuBoxKey,
                      width: widget.width,
                      height: menuHeight,
                      child: GlasmioSurface(
                        cornerRadius: 28.0,
                        material: GlasmioMaterialPreset.regularMedium,
                        pressProgress: _hoveredIndex != null ? 0.35 : 0.0,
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
                                                alpha: 0.075,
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
                                        showDivider:
                                            i < widget.items.length - 1 &&
                                            _hoveredIndex != i &&
                                            _hoveredIndex != i + 1,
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
          ),
        ),
      ],
    );
  }

  Widget _buildMenuRow({
    required GlasmioPopUpMenuItem item,
    required bool hovered,
    required bool showDivider,
    required GlasmioColors glasmio,
  }) {
    return SizedBox(
      height: widget.itemHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                SizedBox(
                  width: 22.0,
                  child: item.selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 18.0,
                          color: glasmio.accent,
                        )
                      : null,
                ),
                Icon(
                  item.icon,
                  size: 19.0,
                  color: item.selected || hovered
                      ? glasmio.accent
                      : glasmio.secondaryContent,
                ),
                const SizedBox(width: 10.0),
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
                      color: glasmio.content,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showDivider)
            Positioned(
              left: 44.0,
              right: 16.0,
              bottom: 0.0,
              child: Container(
                height: 0.5,
                color: glasmio.separator.withValues(alpha: 0.45),
              ),
            ),
        ],
      ),
    );
  }
}
