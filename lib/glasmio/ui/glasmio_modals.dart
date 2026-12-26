import 'package:PiliPlus/glasmio/core/glasmio_motion.dart';
import 'package:PiliPlus/glasmio/core/glasmio_tokens.dart';
import 'package:PiliPlus/glasmio/glass/glasmio_surface.dart';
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
