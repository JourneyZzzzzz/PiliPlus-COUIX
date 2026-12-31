import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/pages/dynamics_repost/view.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

class ActionPanel extends StatelessWidget {
  const ActionPanel({
    super.key,
    required this.item,
    this.isCompact = false,
  });
  final DynamicItemModel item;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool dark = glasmio.isDark;
    final primary = glasmio.accent;
    final outline = glasmio.secondaryContent;
    final moduleStat = item.modules.moduleStat!;
    final forward = moduleStat.forward!;
    final comment = moduleStat.comment!;
    final like = moduleStat.like!;

    final Color pillFill = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.56);
    final Color pillBorder = dark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);

    Widget buildGlassPill({
      required VoidCallback onTap,
      required Widget icon,
      required Widget label,
      bool active = false,
    }) {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active
                  ? primary.withValues(alpha: dark ? 0.20 : 0.11)
                  : pillFill,
              borderRadius: const BorderRadius.all(Radius.circular(18.0)),
              border: Border.all(
                color: active ? primary.withValues(alpha: 0.30) : pillBorder,
                width: 0.65,
              ),
            ),
            child: SizedBox(
              height: isCompact ? 32.0 : 36.0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: isCompact ? 4.5 : 6.0,
                children: [
                  icon,
                  DefaultTextStyle(
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: active ? primary : outline,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    child: label,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: isCompact
          ? const EdgeInsets.fromLTRB(12.0, 6.0, 12.0, 12.0)
          : const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 14.0),
      child: Row(
        spacing: isCompact ? 6.0 : 8.0,
        children: [
          Builder(
            builder: (context) => buildGlassPill(
              onTap: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => RepostPanel(
                  item: item,
                  onSuccess: () {
                    int count = forward.count ?? 0;
                    forward.count = count + 1;
                    if (context.mounted) {
                      (context as Element?)?.markNeedsBuild();
                    }
                  },
                  replyInfo: item.basic?.replyInfo,
                  mentionItem: item.modules.moduleAuthor?.mentionItem,
                ),
              ),
              icon: Icon(
                FontAwesomeIcons.shareFromSquare,
                size: 14,
                color: outline,
                semanticLabel: "转发",
              ),
              label: Text(
                forward.count != null
                    ? NumUtils.numFormat(forward.count)
                    : '转发',
              ),
            ),
          ),
          buildGlassPill(
            onTap: () => PageUtils.pushDynDetail(
              item,
              isPush: true,
              viewComment: true,
            ),
            icon: Icon(
              FontAwesomeIcons.comment,
              size: 14,
              color: outline,
              semanticLabel: "评论",
            ),
            label: Text(
              comment.count != null
                  ? NumUtils.numFormat(comment.count)
                  : '评论',
            ),
          ),
          Builder(
            builder: (context) {
              final bool isLiked = like.status ?? false;
              final Color color = isLiked ? primary : outline;
              return buildGlassPill(
                active: isLiked,
                onTap: () => RequestUtils.onLikeDynamic(
                  item,
                  isLiked,
                  () {
                    if (context.mounted) {
                      (context as Element?)?.markNeedsBuild();
                    }
                  },
                ),
                icon: Icon(
                  isLiked
                      ? FontAwesomeIcons.solidThumbsUp
                      : FontAwesomeIcons.thumbsUp,
                  size: 14,
                  color: color,
                  semanticLabel: isLiked ? '已赞' : '点赞',
                ),
                label: isCompact
                    ? Text(
                        like.count != null
                            ? NumUtils.numFormat(like.count)
                            : '点赞',
                        style: TextStyle(color: color),
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Text(
                          like.count != null
                              ? NumUtils.numFormat(like.count)
                              : '点赞',
                          key: ValueKey<int?>(like.count),
                          style: TextStyle(color: color),
                        ),
                      ),
              );
            },
          ),
        ],
      ),
    );
  }
}
