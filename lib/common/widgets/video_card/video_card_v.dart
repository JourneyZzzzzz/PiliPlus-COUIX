import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/badge.dart';
import 'package:PiliPlus/common/widgets/image/image_save.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_h.dart'
    show pushVideoH;
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/horizontal_video_model.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/extension/dimension_ext.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// 视频卡片 - 垂直布局
class VideoCardV extends StatelessWidget {
  final BaseRcmdVideoItemModel videoItem;
  final VoidCallback? onRemove;

  const VideoCardV({
    super.key,
    required this.videoItem,
    this.onRemove,
  });

  Future<void> onPushDetail() async {
    switch (videoItem.goto) {
      case 'bangumi':
        PageUtils.viewPgc(epId: videoItem.param!);
        break;
      case 'av':
        var bvid = videoItem.bvid ?? IdUtils.av2bv(videoItem.aid!);
        var cid = videoItem.cid;
        Dimension? dimension;
        if (videoItem is RcmdVideoItemAppModel) {
          dimension = videoItem.uri?.dimension;
        }
        if (cid == null) {
          if (await SearchHttp.ab2cWithDimension(aid: videoItem.aid, bvid: bvid)
              case final res?) {
            cid = res.cid;
            dimension ??= res.dimension;
          }
        }
        if (cid != null) {
          PageUtils.toVideoPage(
            aid: videoItem.aid,
            bvid: bvid,
            cid: cid,
            cover: videoItem.cover,
            title: videoItem.title,
            dimension: dimension,
          );
        }
        break;
      // 动态
      case 'picture':
        try {
          PiliScheme.routePushFromUrl(videoItem.uri!);
        } catch (err) {
          SmartDialog.showToast(err.toString());
        }
        break;
      default:
        if (videoItem.uri?.isNotEmpty == true) {
          PiliScheme.routePushFromUrl(videoItem.uri!);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    void onLongPress() => imageSaveDialog(
      title: videoItem.title,
      cover: videoItem.cover,
      bvid: videoItem.bvid,
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPushDetail,
        onLongPress: onLongPress,
        onSecondaryTap: PlatformUtils.isMobile ? null : onLongPress,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AspectRatio(
                  aspectRatio: Style.aspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double w = constraints.maxWidth;
                      final double h = constraints.maxHeight;
                      if (constraints.hasBoundedWidth &&
                          w.isFinite &&
                          w > 0) {
                        final double resolvedH =
                            constraints.hasBoundedHeight && h.isFinite && h > 0
                            ? h
                            : w / Style.aspectRatio;
                        return NetworkImgLayer(
                          src: videoItem.cover,
                          width: w,
                          height: resolvedH,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(12),
                          ),
                        );
                      }
                      return NetworkImgLayer.adaptive(
                        src: videoItem.cover,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
                      );
                    },
                  ),
                ),
                if (videoItem.duration > 0)
                  PBadge(
                    bottom: 6,
                    right: 7,
                    size: .small,
                    type: .gray,
                    text: DurationUtils.formatDuration(
                      videoItem.duration,
                    ),
                  ),
              ],
            ),
            content(context),
          ],
        ),
      ),
    );
  }

  static final shortFormat = DateFormat('M月d日');
  static final longFormat = DateFormat('yy-M-d');

  Widget content(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final String dateText = videoItem is RcmdVideoItemModel
        ? DateFormatUtils.dateFormat(
            videoItem.pubdate,
            short: shortFormat,
            long: longFormat,
          )
        : '';
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 7, 2, 0),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Expanded(
              child: Text(
                videoItem.title,
                maxLines: 2,
                overflow: .ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  height: 1.38,
                  letterSpacing: 0.1,
                  color: glasmio.content,
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 0.5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(3.5)),
                    border: Border.all(
                      color: glasmio.tertiaryContent.withValues(alpha: 0.55),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    'UP',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      height: 1.05,
                      color: glasmio.tertiaryContent,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    videoItem.owner.name.toString(),
                    maxLines: 1,
                    overflow: .ellipsis,
                    semanticsLabel: 'UP：${videoItem.owner.name}',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.25,
                      color: glasmio.secondaryContent,
                    ),
                  ),
                ),
                if (dateText.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    dateText,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.25,
                      color: glasmio.tertiaryContent,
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

/// Vertical video card for [HorizontalVideoModel] items (热门/排行榜/每周必看/入站必刷)
/// visually unified with [VideoCardV] so all Home tabs & Hot sub-pages share
/// the exact same column count and card rhythm across Phone/Fold/Pad.
class VideoCardVHorizontal extends StatelessWidget {
  const VideoCardVHorizontal({
    super.key,
    required this.videoItem,
    this.onTap,
    this.onRemove,
  });

  final HorizontalVideoModel videoItem;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  void _onLongPress() => imageSaveDialog(
    bvid: videoItem.bvid,
    title: videoItem.title,
    cover: videoItem.cover,
  );

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final String viewStr = videoItem.isLive == true
        ? ''
        : '${NumUtils.numFormat(videoItem.stat.view)}播放';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap ?? () => pushVideoH(videoItem),
        onLongPress: _onLongPress,
        onSecondaryTap: PlatformUtils.isMobile ? null : _onLongPress,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AspectRatio(
                  aspectRatio: Style.aspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double w = constraints.maxWidth;
                      final double h = constraints.maxHeight;
                      if (constraints.hasBoundedWidth &&
                          w.isFinite &&
                          w > 0) {
                        final double resolvedH =
                            constraints.hasBoundedHeight && h.isFinite && h > 0
                            ? h
                            : w / Style.aspectRatio;
                        return NetworkImgLayer(
                          src: videoItem.cover,
                          width: w,
                          height: resolvedH,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(12),
                          ),
                        );
                      }
                      return NetworkImgLayer.adaptive(
                        src: videoItem.cover,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
                      );
                    },
                  ),
                ),
                if (videoItem.badge case final badge?)
                  PBadge(
                    text: badge,
                    top: 6,
                    right: 7,
                    size: .small,
                    type: switch (badge) {
                      '充电专属' => .error,
                      _ => .primary,
                    },
                  ),
                if (videoItem.duration > 0)
                  PBadge(
                    bottom: 6,
                    right: 7,
                    size: .small,
                    type: .gray,
                    text: DurationUtils.formatDuration(videoItem.duration),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 7, 2, 0),
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Expanded(
                      child: Text(
                        videoItem.title,
                        maxLines: 2,
                        overflow: .ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          height: 1.38,
                          letterSpacing: 0.1,
                          color: glasmio.content,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 0.5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(3.5),
                            ),
                            border: Border.all(
                              color: glasmio.tertiaryContent.withValues(
                                alpha: 0.55,
                              ),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            'UP',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w500,
                              height: 1.05,
                              color: glasmio.tertiaryContent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            videoItem.owner.name ?? '',
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.25,
                              color: glasmio.secondaryContent,
                            ),
                          ),
                        ),
                        if (viewStr.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            viewStr,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.25,
                              color: glasmio.tertiaryContent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
