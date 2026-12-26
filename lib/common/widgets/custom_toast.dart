import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class CustomToast extends StatelessWidget {
  const CustomToast(this.msg, {super.key});

  final String msg;

  static double toastOpacity = Pref.defaultToastOp;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return ViewSafeArea.bottom(
      minBottom: 34,
      child: Opacity(
        opacity: toastOpacity.clamp(0.4, 1.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: glasmio.isDark ? 0.36 : 0.10,
                ),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: GlasmioSurface(
            cornerRadius: 24,
            material: GlasmioMaterialPreset.regularSmall,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Text(
                msg,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: glasmio.content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LoadingWidget extends StatelessWidget {
  const LoadingWidget(this.msg, {super.key});

  ///loading msg
  final String msg;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(
          Radius.circular(GlasmioShapes.mediumRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: glasmio.isDark ? 0.42 : 0.12,
            ),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: GlasmioSurface(
        cornerRadius: GlasmioShapes.mediumRadius,
        material: GlasmioMaterialPreset.regularMedium,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            spacing: 16,
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                strokeWidth: 2.8,
                valueColor: AlwaysStoppedAnimation(glasmio.secondaryContent),
              ),
              Text(
                msg,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: glasmio.content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NotifyWarning extends StatelessWidget {
  const NotifyWarning(this.msg, {super.key});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(
          Radius.circular(GlasmioShapes.smallRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: glasmio.isDark ? 0.38 : 0.10,
            ),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: GlasmioSurface(
        cornerRadius: GlasmioShapes.smallRadius,
        material: GlasmioMaterialPreset.regularMedium,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            spacing: 6,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 24,
                color: glasmio.destructive,
              ),
              Text(
                msg,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: glasmio.content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
