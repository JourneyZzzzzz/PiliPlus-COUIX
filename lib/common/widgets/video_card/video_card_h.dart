import 'package:PiliPlus/common/widgets/badge.dart';
import 'package:PiliPlus/common/widgets/image/image_save.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/progress_bar/video_progress_indicator.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/horizontal_video_model.dart';
import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:material_ui/material_ui.dart';

// 视频卡片 - 水平布局
class VideoCardH extends StatelessWidget {
  const VideoCardH({
    super.key,
    required this.videoItem,
    this.onTap,
    this.onViewLater,
    this.onRemove,
  });
  final HorizontalVideoModel videoItem;
  final VoidCallback? onTap;
  final ValueChanged<int>? onViewLater;
  final VoidCallback? onRemove;

  void onLongPress() => imageSaveDialog(
    bvid: videoItem.bvid,
    title: videoItem.title,
    cover: videoItem.cover,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glasmio = GlasmioColors.of(context);
    final progress = videoItem.progress;
    return Material(
      type: .transparency,
      child: InkWell(
        onLongPress: onLongPress,
        onSecondaryTap: PlatformUtils.isMobile ? null : onLongPress,
        onTap: onTap ?? () => pushVideoH(videoItem),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          child: Row(
            crossAxisAlignment: .start,
            children: [
              Stack(
                clipBehavior: .none,
                children: [
                  NetworkImgLayer(
                    width: 152,
                    height: 92,
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                    src: videoItem.cover,
                  ),
                  if (videoItem.badge case final badge?)
                    PBadge(
                      text: badge,
                      top: 6.0,
                      right: 6.0,
                      type: switch (badge) {
                        '充电专属' => .error,
                        _ => .primary,
                      },
                    ),
                  if (progress != null && progress != 0) ...[
                    PBadge(
                      text: progress == -1
                          ? '已看完'
                          : '${DurationUtils.formatDuration(progress)}/${DurationUtils.formatDuration(videoItem.duration)}',
                      right: 6,
                      bottom: 8,
                      type: .gray,
                    ),
                    Positioned(
                      left: 0,
                      bottom: 0,
                      right: 0,
                      child: VideoProgressIndicator(
                        color: theme.colorScheme.primary,
                        backgroundColor:
                            theme.colorScheme.secondaryContainer,
                        progress: progress == -1
                            ? 1
                            : progress / videoItem.duration,
                      ),
                    ),
                  ] else if (videoItem.duration > 0)
                    PBadge(
                      text: DurationUtils.formatDuration(
                        videoItem.duration,
                      ),
                      right: 6.0,
                      bottom: 6.0,
                      type: .gray,
                    ),
                ],
              ),
              const SizedBox(width: 12),
              content(theme, glasmio),
            ],
          ),
        ),
      ),
    );
  }

  Widget content(ThemeData theme, GlasmioColors glasmio) {
    final String pubdate = videoItem.pubdate != null
        ? DateFormatUtils.dateFormat(videoItem.pubdate!)
        : '';
    final String viewStr = '${NumUtils.numFormat(videoItem.stat.view)}播放';
    final String metaLine = pubdate.isNotEmpty ? '$viewStr · $pubdate' : viewStr;
    return Expanded(
      child: SizedBox(
        height: 92,
        child: Column(
          crossAxisAlignment: .start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (videoItem.titleList?.isNotEmpty == true)
              Text.rich(
                overflow: .ellipsis,
                maxLines: 2,
                TextSpan(
                  children: videoItem.titleList!
                      .map(
                        (e) => TextSpan(
                          text: e.text,
                          style: TextStyle(
                            fontSize: 14.0,
                            fontWeight: FontWeight.w400,
                            height: 1.38,
                            letterSpacing: 0.1,
                            color: e.isEm
                                ? glasmio.accent
                                : glasmio.content,
                          ),
                        ),
                      )
                      .toList(),
                ),
              )
            else
              Text(
                videoItem.title,
                textAlign: .start,
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w400,
                  height: 1.38,
                  letterSpacing: 0.1,
                  color: glasmio.content,
                ),
                maxLines: 2,
                overflow: .ellipsis,
              ),
            Column(
              crossAxisAlignment: .start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  videoItem.owner.name ?? '',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.25,
                    color: glasmio.secondaryContent,
                    overflow: .ellipsis,
                  ),
                ),
                if (videoItem.isLive != true) ...[
                  const SizedBox(height: 3),
                  Text(
                    metaLine,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      color: glasmio.tertiaryContent,
                      overflow: .ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> pushVideoH(HorizontalVideoModel videoItem) async {
  if (videoItem.isPugv ?? false) {
    PageUtils.viewPugv(seasonId: videoItem.seasonId);
    return;
  }

  if (videoItem.isLive ?? false) {
    if (videoItem.roomId case final roomId?) {
      PageUtils.toLiveRoom(roomId);
    }
    return;
  }

  if (videoItem.redirectUrl?.isNotEmpty == true &&
      PageUtils.viewPgcFromUri(videoItem.redirectUrl!)) {
    return;
  }

  int? cid = videoItem.cid;
  Dimension? dimension = videoItem.dimension;
  if (cid == null) {
    if (await SearchHttp.ab2cWithDimension(
          aid: videoItem.aid,
          bvid: videoItem.bvid,
        )
        case final res?) {
      cid = res.cid;
      dimension = res.dimension;
    }
  }
  if (cid != null) {
    PageUtils.toVideoPage(
      bvid: videoItem.bvid,
      cid: cid,
      cover: videoItem.cover,
      title: videoItem.title,
      dimension: dimension,
    );
  }
}
