import 'package:PiliPlus/common/skeleton/skeleton.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:material_ui/material_ui.dart';

class VideoCardVSkeleton extends StatelessWidget {
  const VideoCardVSkeleton({super.key, this.skeleton = true});

  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    final color = ColorScheme.of(context).onInverseSurface;
    const barRadius = BorderRadius.all(Radius.circular(4));
    final child = Column(
      crossAxisAlignment: .start,
      children: [
        AspectRatio(
          aspectRatio: Style.aspectRatio,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const .fromLTRB(2, 8, 2, 0),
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
                  widthFactor: 0.66,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: barRadius,
                    ),
                    child: const SizedBox(width: double.infinity, height: 13),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(3.5),
                        ),
                      ),
                      child: const SizedBox(width: 18, height: 11),
                    ),
                    const SizedBox(width: 6),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: barRadius,
                      ),
                      child: const SizedBox(width: 68, height: 11),
                    ),
                    const Spacer(),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: barRadius,
                      ),
                      child: const SizedBox(width: 34, height: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (skeleton) return Skeleton(child: child);
    return child;
  }
}
