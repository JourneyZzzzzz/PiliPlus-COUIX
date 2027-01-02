import 'package:PiliPlus/glasmio/core/glasmio_motion.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 27 `_UINavigationParallaxTransition` ported from
/// Glasmio's `docs/ios-navigation-motion.md`:
/// - Foreground enters `100% -> 0%` width (reversed in RTL)
/// - Underlay shifts `0% -> -30%` width (`width - round(width * 0.7)`)
/// - Underlay dimming overlay reaches `black @ 0.10`
/// - Exposed foreground edge carries a `12pt` black shadow at `0.04` opacity
/// - Driven by critically damped spring (`dampingRatio = 1.0, response = 0.30s`)
class GlasmioParallaxPageTransitionsBuilder extends PageTransitionsBuilder {
  const GlasmioParallaxPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      return FadeTransition(opacity: animation, child: child);
    }

    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final double dir = rtl ? -1.0 : 1.0;

    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, content) {
        final bool primaryForward =
            animation.status == AnimationStatus.forward ||
            animation.status == AnimationStatus.completed;
        final bool secondaryForward =
            secondaryAnimation.status == AnimationStatus.forward ||
            secondaryAnimation.status == AnimationStatus.completed;
        final double p = (primaryForward
                ? GlasmioMotion.navigationCurve.transform(
                    animation.value.clamp(0.0, 1.0),
                  )
                : GlasmioMotion.navigationCurve.flipped.transform(
                    animation.value.clamp(0.0, 1.0),
                  ))
            .clamp(0.0, 1.0);
        final double s = (secondaryForward
                ? GlasmioMotion.navigationCurve.transform(
                    secondaryAnimation.value.clamp(0.0, 1.0),
                  )
                : GlasmioMotion.navigationCurve.flipped.transform(
                    secondaryAnimation.value.clamp(0.0, 1.0),
                  ))
            .clamp(0.0, 1.0);

        Widget page = content!;

        // Underlay dimming when another page slides over this one.
        if (s > 0.001) {
          page = Stack(
            fit: StackFit.passthrough,
            children: [
              page,
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(
                      alpha: GlasmioMotion.navDimmingAlpha * s,
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        // Foreground leading-edge rounded card + shadow while entering/exiting
        // (docs/ios-navigation-motion.md + Glasmio header-transition.gif).
        if (p > 0.001 && p < 0.999) {
          page = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(38.0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: GlasmioMotion.navEdgeShadowAlpha * p,
                  ),
                  blurRadius: GlasmioMotion.navEdgeShadowRadius,
                  offset: Offset(-3.0 * dir, 0.0),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(38.0)),
              child: page,
            ),
          );
        }

        // Combine incoming foreground slide and outgoing underlay parallax.
        final double dx = (1.0 - p) * dir - s * GlasmioMotion.navUnderlayShiftRatio * dir;
        if (dx.abs() <= 0.0001) return page;
        return FractionalTranslation(
          translation: Offset(dx, 0.0),
          transformHitTests: true,
          child: page,
        );
      },
    );
  }
}
