import 'package:PiliPlus/common/skeleton/skeleton.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:material_ui/material_ui.dart';

class VideoCardHSkeleton extends StatelessWidget {
  const VideoCardHSkeleton({super.key, this.skeleton = true});

  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    final color = ColorScheme.of(context).onInverseSurface;
    const barRadius = BorderRadius.all(Radius.circular(4));
    final child = Padding(
      padding: const .symmetric(horizontal: Style.safeSpace, vertical: 6),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(9)),
            ),
            child: const SizedBox(width: 148, height: 92),
          ),
          Expanded(
            child: SizedBox(
              height: 92,
              child: Padding(
                padding: const .fromLTRB(12, 2, 4, 2),
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: barRadius,
                      ),
                      child: const SizedBox(width: double.infinity, height: 13),
                    ),
                    const SizedBox(height: 6),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: barRadius,
                        ),
                        child: const SizedBox(
                          width: double.infinity,
                          height: 13,
                        ),
                      ),
                    ),
                    const Spacer(),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: barRadius,
                      ),
                      child: const SizedBox(width: 92, height: 11),
                    ),
                    const SizedBox(height: 6),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: barRadius,
                      ),
                      child: const SizedBox(width: 118, height: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (skeleton) return Skeleton(child: child);
    return child;
  }
}
