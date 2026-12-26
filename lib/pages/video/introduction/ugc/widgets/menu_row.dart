import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:material_ui/material_ui.dart';

class ActionRowLineItem extends StatelessWidget {
  const ActionRowLineItem({
    super.key,
    required this.selectStatus,
    this.onTap,
    this.text,
    this.iconData,
    this.icon,
  });
  final bool selectStatus;
  final VoidCallback? onTap;
  final String? text;
  final IconData? iconData;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final Color bg = selectStatus
        ? glasmio.accent.withValues(alpha: glasmio.isDark ? 0.28 : 0.14)
        : glasmio.segmentedBackground;
    final Color fg = selectStatus ? glasmio.accent : glasmio.secondaryContent;

    return Material(
      color: bg,
      shape: GlasmioShapes.continuous(18.0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          feedBack();
          onTap?.call();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: const BorderRadius.all(Radius.circular(18.0)),
              side: BorderSide(
                color: selectStatus
                    ? glasmio.accent.withValues(alpha: 0.45)
                    : glasmio.separator.withValues(alpha: 0.45),
                width: 0.6,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (iconData != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(iconData, size: 13, color: fg),
                )
              else
                ?icon,
              Text(
                text!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selectStatus ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActionIconItem extends StatelessWidget {
  const ActionIconItem({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.iconData,
  });

  final String tooltip;
  final VoidCallback onTap;
  final IconData iconData;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: glasmio.segmentedBackground,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            feedBack();
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: glasmio.separator.withValues(alpha: 0.5),
                width: 0.6,
              ),
            ),
            child: Icon(
              iconData,
              size: 19,
              color: glasmio.content,
            ),
          ),
        ),
      ),
    );
  }
}
