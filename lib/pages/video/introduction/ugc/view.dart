import 'dart:async' show StreamSubscription;

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/animated_height.dart';
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/expandable.dart';
import 'package:PiliPlus/common/widgets/gesture/tap_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/pendant_avatar.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show ReloadScrollPhysics;
import 'package:PiliPlus/common/widgets/selection_text.dart';
import 'package:PiliPlus/common/widgets/stat/stat.dart';
import 'package:PiliPlus/common/widgets/translucent_column.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/models_new/video/video_ai_conclusion/model_result.dart';
import 'package:PiliPlus/models_new/video/video_detail/data.dart';
import 'package:PiliPlus/models_new/video/video_detail/desc_v2.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart';
import 'package:PiliPlus/models_new/video/video_detail/staff.dart';
import 'package:PiliPlus/models_new/video/video_detail/stat.dart';
import 'package:PiliPlus/models_new/video/video_tag/data.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/action_item.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/page.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/season.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/ugc_intro_layout.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/bili_colors.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class UgcIntroPanel extends StatefulWidget {
  const UgcIntroPanel({
    super.key,
    required this.heroTag,
    required this.isPortrait,
    required this.showAiBottomSheet,
    required this.showEpisodes,
    required this.onShowMemberPage,
  });

  final String heroTag;
  final bool isPortrait;
  final Function showAiBottomSheet;
  final ShowEpisodes showEpisodes;
  final ValueChanged<int> onShowMemberPage;

  @override
  State<UgcIntroPanel> createState() => _UgcIntroPanelState();
}

class _UgcIntroPanelState extends State<UgcIntroPanel> {
  late ColorScheme colorScheme;
  late final StreamSubscription _listener;
  late final UgcIntroController introController;
  late final videoDetailCtr = introController.videoDetailCtr;

  @override
  void initState() {
    super.initState();
    introController = Get.putOrFind(
      UgcIntroController.new,
      tag: widget.heroTag,
    );
    _listener = introController.videoDetail.listen((_) => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    colorScheme = ColorScheme.of(context);
  }

  @override
  void dispose() {
    _listener.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait = widget.isPortrait;
    final videoDetail = introController.videoDetail.value;
    final isLoading = videoDetail.bvid == null;

    final hasStaff =
        videoDetail.staff != null && videoDetail.staff!.isNotEmpty;
    final user = isPortrait && !hasStaff
        ? const SizedBox.shrink()
        : _buildOwnerInfo(isPortrait, videoDetail);

    Widget stat = _buildInfo(videoDetail, videoDetail.stat, videoDetail.pubdate);
    if (introController.enableAi) {
      stat = Stack(clipBehavior: .none, children: [stat, _aiBtn]);
    }

    final glasmio = GlasmioColors.of(context);
    final body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isLoading
          ? null
          : () => {feedBack(), introController.expand.toggle()},
      child: TranslucentColumn(
        crossAxisAlignment: .start,
        children: [
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTitle(isLoading, !isPortrait, videoDetail),
              ),
              if (!isLoading)
                Obx(
                  () => Padding(
                    padding: const EdgeInsets.only(left: 8, top: 2),
                    child: AnimatedRotation(
                      turns: introController.expand.value ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 22,
                        color: glasmio.secondaryContent,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          stat,
          if (introController.showArgueMsg)
            if (videoDetail.argueInfo?.argueMsg case final argueMsg?
                when argueMsg.isNotEmpty) ...[
              const SizedBox(height: 2),
              _buildArgueInfo(argueMsg),
            ],
          if (!isPortrait && PlatformUtils.isDesktop)
            ..._infos(videoDetail)
          else
            Obx(
              () => AnimatedHeightWidgetExt(
                expand: introController.expand.value,
                duration: const Duration(milliseconds: 300),
                child: TranslucentColumn(
                  mainAxisSize: .min,
                  crossAxisAlignment: .start,
                  children: _infos(videoDetail),
                ),
              ),
            ),
          Obx(
            () => introController.status.value
                ? const SizedBox.shrink()
                : Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.refresh),
                      onPressed: () {
                        introController
                          ..status.value = true
                          ..queryVideoIntro();
                        if (videoDetailCtr.videoUrl.isNullOrEmpty &&
                            !videoDetailCtr.isQuerying) {
                          videoDetailCtr.queryVideoUrl();
                        }
                      },
                      label: const Text("点此重新加载"),
                    ),
                  ),
          ),
        ],
      ),
    );

    final actions = isPortrait
        ? _buildIosActionRow(isLoading, videoDetail)
        : actionGrid(isLoading, videoDetail.stat);

    Widget? season, part;
    if (!isLoading &&
        (isPortrait ||
            !videoDetailCtr.plPlayerController.horizontalSeasonPanel)) {
      if (videoDetail.hasSeason) {
        season = SeasonPanel(
          showEpisodes: widget.showEpisodes,
          ugcIntroController: introController,
        );
      }
      if (videoDetail.hasParts) {
        part = PagePanel(
          ugcIntroController: introController,
          bvid: introController.bvid,
          showEpisodes: widget.showEpisodes,
        );
      }
    }

    return SliverPadding(
      padding: const .fromLTRB(Style.safeSpace, 10, Style.safeSpace, 0),
      sliver: SliverUgcIntro(
        child: UgcIntroLayout(
          isPortrait: isPortrait,
          user: user,
          body: body,
          actions: actions,
          season: season,
          part: part,
        ),
      ),
    );
  }

  Widget _buildArgueInfo(String argueMsg) {
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: .middle,
            child: Padding(
              padding: const .only(right: 2),
              child: Icon(
                size: 13,
                Icons.error_outline,
                color: colorScheme.outline,
              ),
            ),
          ),
          TextSpan(text: argueMsg),
        ],
      ),
      style: TextStyle(fontSize: 12, color: colorScheme.outline),
    );
  }

  Widget _buildTitle(
    bool isLoading,
    bool isHorizontal,
    VideoDetailData videoDetail,
  ) {
    if (isLoading) {
      return _buildVideoTitle(videoDetail);
    } else if (isHorizontal && PlatformUtils.isDesktop) {
      return _buildVideoTitle(videoDetail, isSelectable: true);
    }
    return Obx(
      () => ExpandablePanel(
        collapsed: _gestureVideoTitle(videoDetail),
        expanded: _gestureVideoTitle(videoDetail, isExpand: true),
        expand: introController.expand.value,
      ),
    );
  }

  Widget _gestureVideoTitle(
    VideoDetailData videoDetail, {
    bool isExpand = false,
  }) {
    return GestureDetector(
      onLongPress: () {
        Feedback.forLongPress(context);
        Utils.copyText(videoDetail.title ?? '');
      },
      child: _buildVideoTitle(videoDetail, isExpand: isExpand),
    );
  }

  List<Widget> _infos(VideoDetailData videoDetail) => [
    const SizedBox(height: 8, width: .infinity),
    Row(
      spacing: 12,
      mainAxisSize: .min,
      children: [
        GestureDetector(
          onTap: () => Utils.copyText(introController.bvid),
          child: Text(
            introController.bvid,
            style: TextStyle(fontSize: 14, color: colorScheme.secondary),
          ),
        ),
        GestureDetector(
          onTap: () => Utils.copyText('av${introController.aid}'),
          child: Text(
            'av${introController.aid}',
            style: TextStyle(fontSize: 14, color: colorScheme.secondary),
          ),
        ),
      ],
    ),
    if (videoDetail.descV2 case final descV2? when descV2.isNotEmpty) ...[
      const SizedBox(height: 8),
      SelectionText.rich(
        buildDesc(descV2),
        style: const TextStyle(height: 1.4),
      ),
    ],
    NoTranslucentArea(
      child: Obx(() {
        final videoTags = introController.videoTags.value;
        if (videoTags == null || videoTags.isEmpty) {
          return const SizedBox.shrink();
        }
        return _buildTags(videoTags);
      }),
    ),
  ];

  WidgetSpan _labelWidget(String text, Color bgColor, Color textColor) {
    return WidgetSpan(
      alignment: .middle,
      child: Container(
        padding: const .symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.all(Radius.circular(4)),
        ),
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          strutStyle: const StrutStyle(
            leading: 0,
            height: 1,
            fontSize: 12,
          ),
          style: TextStyle(
            height: 1,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildVideoTitle(
    VideoDetailData videoDetail, {
    bool isExpand = false,
    bool isSelectable = false,
  }) {
    Widget child() {
      final videoLabel = videoDetailCtr.videoLabel.value;
      final textSpan = TextSpan(
        children: [
          if (videoLabel.isNotEmpty) ...[
            WidgetSpan(
              alignment: .middle,
              child: Container(
                padding: const .symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                ),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    Stack(
                      clipBehavior: .none,
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 12,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                    Text(
                      videoLabel,
                      textScaler: TextScaler.noScaling,
                      strutStyle: const StrutStyle(
                        leading: 0,
                        height: 1,
                        fontSize: 13,
                      ),
                      style: TextStyle(
                        height: 1,
                        fontSize: 13,
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const TextSpan(text: ' '),
          ],
          if (videoDetail.isUpowerExclusive == true) ...[
            _labelWidget(
              '充电专属',
              colorScheme.isDark
                  ? colorScheme.error
                  : colorScheme.errorContainer,
              colorScheme.isDark
                  ? colorScheme.onError
                  : colorScheme.onErrorContainer,
            ),
            const TextSpan(text: ' '),
          ] else if (videoDetail.rights?.isSteinGate == 1) ...[
            _labelWidget(
              '互动视频',
              colorScheme.secondaryContainer,
              colorScheme.onSecondaryContainer,
            ),
            const TextSpan(text: ' '),
          ],
          TextSpan(text: videoDetail.title),
        ],
      );
      if (isSelectable) {
        return SelectionText.rich(
          textSpan,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            height: 1.32,
          ),
        );
      }
      return Text.rich(
        textSpan,
        maxLines: isExpand ? null : 2,
        overflow: isExpand ? null : .ellipsis,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          height: 1.32,
        ),
      );
    }

    if (videoDetailCtr.plPlayerController.enableSponsorBlock) {
      return Obx(child);
    }
    return child();
  }

  Widget followButton(BuildContext context) {
    return Obx(
      () {
        int attr = introController.followStatus.value.attribute ?? 0;
        return TextButton(
          onPressed: () => introController.actionRelationMod(context),
          style: TextButton.styleFrom(
            tapTargetSize: .shrinkWrap,
            visualDensity: const VisualDensity(vertical: -2.8),
            foregroundColor: attr != 0
                ? colorScheme.outline
                : colorScheme.onSecondaryContainer,
            backgroundColor: attr != 0
                ? colorScheme.onInverseSurface
                : colorScheme.secondaryContainer,
          ),
          child: Text(
            switch (attr) {
              1 => '悄悄关注',
              2 => '已关注',
              4 || 6 => '已互关',
              128 => '已拉黑',
              -10 => '特别关注',
              _ => ' 关注 ',
            },
            style: const TextStyle(fontSize: 13),
          ),
        );
      },
    );
  }

  Widget _buildIosCircleAction({
    required GlasmioColors glasmio,
    required Widget icon,
    String? badge,
    bool active = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    GestureTapDownCallback? onTapDown,
    GestureTapUpCallback? onTapUp,
    VoidCallback? onTapCancel,
    String? semanticsLabel,
  }) {
    final Color circleBg = active
        ? glasmio.accent.withValues(alpha: glasmio.isDark ? 0.24 : 0.12)
        : glasmio.segmentedBackground;
    final Widget circle = Semantics(
      button: true,
      label: semanticsLabel,
      child: Material(
        color: circleBg,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          onLongPress: onLongPress,
          onTapDown: onTapDown,
          onTapUp: onTapUp,
          onTapCancel: onTapCancel,
          child: SizedBox.square(
            dimension: 48.0,
            child: Center(child: icon),
          ),
        ),
      ),
    );

    if (badge == null || badge.isEmpty) {
      return circle;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        circle,
        Positioned(
          top: -5,
          right: -10,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: glasmio.isDark
                    ? const Color(0xFF2C2C2E)
                    : Colors.white,
                borderRadius: const BorderRadius.all(Radius.circular(10.0)),
                border: Border.all(
                  color: glasmio.separator.withValues(alpha: 0.35),
                  width: 0.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: glasmio.isDark ? 0.32 : 0.08,
                    ),
                    blurRadius: 6.0,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.5,
                  vertical: 1.5,
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: active ? glasmio.accent : glasmio.content,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showMoreActionsSheet(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: GlasmioSheetFrame(
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Obx(() {
                      final disliked = introController.hasDislike.value;
                      return ListTile(
                        leading: Icon(
                          disliked
                              ? FontAwesomeIcons.solidThumbsDown
                              : FontAwesomeIcons.thumbsDown,
                          size: 18,
                          color: disliked ? glasmio.accent : glasmio.content,
                        ),
                        title: Text(
                          disliked ? '已点踩' : '点踩',
                          style: TextStyle(color: glasmio.content),
                        ),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          introController.handleAction(
                            introController.actionDislikeVideo,
                          );
                        },
                      );
                    }),
                    ListTile(
                      leading: Icon(
                        CustomIcons.download,
                        size: 20,
                        color: glasmio.content,
                      ),
                      title: Text(
                        '离线缓存',
                        style: TextStyle(color: glasmio.content),
                      ),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        videoDetailCtr.onDownload(context);
                      },
                    ),
                    Obx(() {
                      final later = introController.hasLater.value;
                      return ListTile(
                        leading: Icon(
                          later
                              ? FontAwesomeIcons.solidClock
                              : FontAwesomeIcons.clock,
                          size: 18,
                          color: later ? glasmio.accent : glasmio.content,
                        ),
                        title: Text(
                          later ? '已加入稍后再看' : '稍后再看',
                          style: TextStyle(color: glasmio.content),
                        ),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          introController.handleAction(
                            introController.viewLater,
                          );
                        },
                      );
                    }),
                    ListTile(
                      leading: Icon(
                        FontAwesomeIcons.shareFromSquare,
                        size: 18,
                        color: glasmio.content,
                      ),
                      title: Text(
                        '分享视频',
                        style: TextStyle(color: glasmio.content),
                      ),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        introController.actionShareVideo(context);
                      },
                    ),
                    if (!videoDetailCtr.isFileSource && videoDetailCtr.isUgc)
                      ListTile(
                        leading: Icon(
                          Icons.headphones_rounded,
                          size: 20,
                          color: glasmio.content,
                        ),
                        title: Text(
                          '听音频',
                          style: TextStyle(color: glasmio.content),
                        ),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          videoDetailCtr.toAudioPage();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIosActionRow(bool isLoading, VideoDetailData videoDetail) {
    final glasmio = GlasmioColors.of(context);
    final stat = videoDetail.stat;
    final mid = videoDetail.owner?.mid;
    final hasStaff =
        videoDetail.staff != null && videoDetail.staff!.isNotEmpty;

    final Widget upAvatarOrb = Obx(() {
      final userStat = introController.userStat.value;
      final face = userStat.card?.face ?? videoDetail.owner?.face;
      final attr = introController.followStatus.value.attribute ?? 0;
      final bool followed = attr != 0;
      return SizedBox.square(
        dimension: 48.0,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: () {
                if (mid != null) {
                  feedBack();
                  Get.toNamed(
                    '/member?mid=$mid&from_view_aid=${videoDetailCtr.aid}',
                  );
                }
              },
              child: NetworkImgLayer(
                src: face,
                type: .avatar,
                width: 46,
                height: 46,
              ),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: GestureDetector(
                onTap: () => introController.actionRelationMod(context),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: followed
                        ? glasmio.systemGray4
                        : const Color(0xFFFF2D55),
                    border: Border.all(
                      color: glasmio.isDark
                          ? glasmio.groupedBackground
                          : Colors.white,
                      width: 1.8,
                    ),
                  ),
                  child: Icon(
                    followed ? Icons.check_rounded : Icons.add_rounded,
                    size: 12.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!hasStaff) upAvatarOrb,
              Obx(() {
                final liked = introController.hasLike.value;
                return _buildIosCircleAction(
                  glasmio: glasmio,
                  active: liked,
                  semanticsLabel: '点赞',
                  badge: !isLoading ? NumUtils.numFormat(stat?.like) : null,
                  onTapDown: (_) => introController.onStartTriple(),
                  onTapUp: (_) => introController.onCancelTriple(true),
                  onTapCancel: () => introController.onCancelTriple(),
                  icon: Icon(
                    liked
                        ? FontAwesomeIcons.solidThumbsUp
                        : FontAwesomeIcons.thumbsUp,
                    size: 19,
                    color: liked ? glasmio.accent : glasmio.secondaryContent,
                  ),
                );
              }),
              Obx(() {
                final coined = introController.hasCoin;
                return _buildIosCircleAction(
                  glasmio: glasmio,
                  active: coined,
                  semanticsLabel: '投币',
                  badge: !isLoading ? NumUtils.numFormat(stat?.coin) : null,
                  onTap: introController.actionCoinVideo,
                  icon: Icon(
                    FontAwesomeIcons.b,
                    size: 18,
                    color: coined ? glasmio.accent : glasmio.secondaryContent,
                  ),
                );
              }),
              Obx(() {
                final faved = introController.hasFav.value;
                return _buildIosCircleAction(
                  glasmio: glasmio,
                  active: faved,
                  semanticsLabel: '收藏',
                  badge: !isLoading
                      ? NumUtils.numFormat(stat?.favorite)
                      : null,
                  onTap: () => introController.showFavBottomSheet(context),
                  onLongPress: () => introController.showFavBottomSheet(
                    context,
                    isLongPress: true,
                  ),
                  icon: Icon(
                    faved ? FontAwesomeIcons.solidStar : FontAwesomeIcons.star,
                    size: 19,
                    color: faved ? glasmio.accent : glasmio.secondaryContent,
                  ),
                );
              }),
              _buildIosCircleAction(
                glasmio: glasmio,
                semanticsLabel: '更多操作',
                onTap: () => _showMoreActionsSheet(context),
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 22,
                  color: glasmio.secondaryContent,
                ),
              ),
            ],
          ),
        ),
        if (videoDetailCtr.showRelatedVideo) ...[
          Divider(
            height: 0.5,
            thickness: 0.5,
            color: glasmio.separator.withValues(alpha: 0.45),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Text(
              '相关推荐',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: glasmio.content,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget actionGrid(bool isLoading, VideoStat? stat) {
    final glasmio = GlasmioColors.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: glasmio.elevatedBackground,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20.0)),
          side: BorderSide(
            color: glasmio.separator.withValues(alpha: 0.5),
            width: 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 6.0),
        child: SizedBox(
          height: 50,
          child: Row(
            crossAxisAlignment: .center,
            children: [
          Obx(
            () => ActionItem(
              animation: introController.tripleAnimation,
              icon: const Icon(FontAwesomeIcons.thumbsUp),
              selectIcon: const Icon(FontAwesomeIcons.solidThumbsUp),
              selectStatus: introController.hasLike.value,
              semanticsLabel: '点赞',
              text: !isLoading ? NumUtils.numFormat(stat!.like) : null,
              onStartTriple: introController.onStartTriple,
              onCancelTriple: introController.onCancelTriple,
            ),
          ),
          Obx(
            () => ActionItem(
              icon: const Icon(FontAwesomeIcons.thumbsDown),
              selectIcon: const Icon(FontAwesomeIcons.solidThumbsDown),
              onTap: () => introController.handleAction(
                introController.actionDislikeVideo,
              ),
              selectStatus: introController.hasDislike.value,
              semanticsLabel: '点踩',
              text: "点踩",
            ),
          ),
          Obx(
            () => ActionItem(
              animation: introController.tripleAnimation,
              icon: const Icon(FontAwesomeIcons.b),
              selectIcon: const Icon(FontAwesomeIcons.b),
              onTap: introController.actionCoinVideo,
              selectStatus: introController.hasCoin,
              semanticsLabel: '投币',
              text: !isLoading ? NumUtils.numFormat(stat!.coin) : null,
            ),
          ),
          Obx(
            () => ActionItem(
              animation: introController.tripleAnimation,
              icon: const Icon(FontAwesomeIcons.star),
              selectIcon: const Icon(FontAwesomeIcons.solidStar),
              onTap: () => introController.showFavBottomSheet(context),
              onLongPress: () => introController.showFavBottomSheet(
                context,
                isLongPress: true,
              ),
              selectStatus: introController.hasFav.value,
              semanticsLabel: '收藏',
              text: !isLoading ? NumUtils.numFormat(stat!.favorite) : null,
            ),
          ),
          ActionItem(
            icon: const Icon(CustomIcons.download),
            onTap: () => videoDetailCtr.onDownload(context),
            text: '缓存',
            semanticsLabel: '缓存',
          ),
          Obx(
            () => ActionItem(
              icon: const Icon(FontAwesomeIcons.clock),
              selectIcon: const Icon(FontAwesomeIcons.solidClock),
              onTap: () =>
                  introController.handleAction(introController.viewLater),
              selectStatus: introController.hasLater.value,
              semanticsLabel: '再看',
              text: '再看',
            ),
          ),
          ActionItem(
            icon: const Icon(FontAwesomeIcons.shareFromSquare),
            onTap: () => introController.actionShareVideo(context),
            selectStatus: false,
            semanticsLabel: '分享',
            text: !isLoading ? NumUtils.numFormat(stat!.share!) : null,
          ),
            ],
          ),
        ),
      ),
    );
  }

  static final RegExp urlRegExp = RegExp(
    Constants.urlRegex.pattern + r'|av\d+|bv[a-z\d]{10}|(?:\d+[:：])?\d+[:：]\d+',
    caseSensitive: false,
  );

  static final youtubeRegExp = RegExp(
    r'(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/)([a-z0-9_\-]{11})',
    caseSensitive: false,
  );

  TextSpan buildDesc(List<DescV2> descV2) {
    // type
    // 1 普通文本
    // 2 @用户
    final List<TextSpan> spanChildren = descV2.map((currentDesc) {
      switch (currentDesc.type) {
        case 1:
          final List<InlineSpan> spanChildren = <InlineSpan>[];
          currentDesc.rawText?.splitMapJoin(
            urlRegExp,
            onMatch: (Match match) {
              final matchStr = match[0]!;
              final matchStrLowerCase = matchStr.toLowerCase();
              if (matchStrLowerCase.startsWith('http')) {
                spanChildren.add(
                  TextSpan(
                    text: matchStr,
                    style: TextStyle(color: colorScheme.primary),
                    recognizer: NoDeadlineTapGestureRecognizer()
                      ..onTap = () async {
                        if (videoDetailCtr
                            .plPlayerController
                            .enableSponsorBlock) {
                          final duration =
                              videoDetailCtr.data.timeLength ??
                              videoDetailCtr
                                  .plPlayerController
                                  .durationInMilliseconds;
                          if (duration > 0) {
                            final ytbId = youtubeRegExp
                                .firstMatch(matchStr)
                                ?.group(1);
                            if (ytbId != null) {
                              final bvid = videoDetailCtr.bvid;
                              final cid = videoDetailCtr.cid.value;

                              SmartDialog.showLoading();
                              final hasPortVideo =
                                  (await SponsorBlock.getPortVideo(
                                    bvid: bvid,
                                    cid: cid,
                                  )).dataOrNull ==
                                  ytbId;
                              SmartDialog.dismiss();

                              if (!mounted) return;
                              final confirmed = await showConfirmDialog(
                                context: context,
                                title: const Text('空降助手：搬运视频同步'),
                                content: Text(
                                  '${hasPortVideo ? "" : "是否将"}该视频${hasPortVideo ? "已" : ""}绑定到此YouTube视频($ytbId)',
                                ),
                              );
                              if (!hasPortVideo && confirmed) {
                                final res = await SponsorBlock.postPortVideo(
                                  bvid: bvid,
                                  cid: cid,
                                  ytbId: ytbId,
                                  videoDuration: (duration / 1000).round(),
                                );
                                SmartDialog.showToast(
                                  '提交搬运视频${res.isSuccess ? "成功" : "失败: $res"}',
                                );
                                return;
                              }
                            }
                          }
                        }
                        PageUtils.handleWebview(matchStr);
                      },
                  ),
                );
              } else if (matchStrLowerCase.startsWith('av')) {
                try {
                  int aid = int.parse(matchStr.substring(2));
                  IdUtils.av2bv(aid);
                  spanChildren.add(
                    TextSpan(
                      text: matchStr,
                      style: TextStyle(color: colorScheme.primary),
                      recognizer: NoDeadlineTapGestureRecognizer()
                        ..onTap = () => PiliScheme.videoPush(aid, null),
                    ),
                  );
                } catch (e) {
                  spanChildren.add(TextSpan(text: matchStr));
                }
              } else if (matchStrLowerCase.startsWith('bv')) {
                try {
                  IdUtils.bv2av(matchStr);
                  spanChildren.add(
                    TextSpan(
                      text: matchStr,
                      style: TextStyle(color: colorScheme.primary),
                      recognizer: NoDeadlineTapGestureRecognizer()
                        ..onTap = () => PiliScheme.videoPush(null, matchStr),
                    ),
                  );
                } catch (e) {
                  spanChildren.add(TextSpan(text: matchStr));
                }
              } else {
                spanChildren.add(
                  TextSpan(
                    text: matchStr,
                    style: TextStyle(color: colorScheme.primary),
                    recognizer: NoDeadlineTapGestureRecognizer()
                      ..onTap = () {
                        try {
                          Get.find<VideoDetailController>(
                            tag: widget.heroTag,
                          ).plPlayerController.seekTo(
                            Duration(
                              seconds: DurationUtils.parseDuration(matchStr),
                            ),
                          );
                        } catch (_) {}
                      },
                  ),
                );
              }
              return '';
            },
            onNonMatch: (String nonMatchStr) {
              spanChildren.add(TextSpan(text: nonMatchStr));
              return '';
            },
          );
          return TextSpan(children: spanChildren);
        case 2:
          final Color colorSchemePrimary = colorScheme.primary;
          return TextSpan(
            text: '@${currentDesc.rawText}',
            style: TextStyle(color: colorSchemePrimary),
            recognizer: NoDeadlineTapGestureRecognizer()
              ..onTap = () => Get.toNamed('/member?mid=${currentDesc.bizId}'),
          );
        default:
          return const TextSpan();
      }
    }).toList();
    return TextSpan(children: spanChildren);
  }

  Widget _buildOwnerInfo(
    bool isPortrait,
    VideoDetailData videoDetail,
  ) {
    final mid = videoDetail.owner?.mid;
    if (videoDetail.staff case final staff? when staff.isNotEmpty) {
      return SingleChildScrollView(
        scrollDirection: .horizontal,
        hitTestBehavior: .translucent,
        physics: ReloadScrollPhysics(controller: introController),
        child: Row(
          spacing: 25,
          children: staff.map((e) => _buildStaff(isPortrait, mid, e)).toList(),
        ),
      );
    }
    final glasmio = GlasmioColors.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: glasmio.elevatedBackground,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20.0)),
          side: BorderSide(
            color: glasmio.separator.withValues(alpha: 0.5),
            width: 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: .centerLeft,
                child: _buildAvatar(
                  () {
                    if (mid != null) {
                      feedBack();
                      if (!isPortrait && introController.horizontalMemberPage) {
                        widget.onShowMemberPage(mid);
                      } else {
                        Get.toNamed(
                          '/member?mid=$mid&from_view_aid=${videoDetailCtr.aid}',
                        );
                      }
                    }
                  },
                ),
              ),
            ),
            followButton(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStaff(
    bool isPortrait,
    int? ownerMid,
    Staff item,
  ) {
    void onTap() => Get.toNamed(
      '/member?mid=${item.mid}&from_view_aid=${videoDetailCtr.aid}',
    );
    return GestureDetector(
      behavior: .opaque,
      onTap: () {
        if (item.mid == ownerMid &&
            !isPortrait &&
            introController.horizontalMemberPage) {
          widget.onShowMemberPage(ownerMid!);
        } else {
          onTap();
        }
      },
      onSecondaryTap:
          PlatformUtils.isDesktop && introController.horizontalMemberPage
          ? onTap
          : null,
      child: Row(
        children: [
          Stack(
            clipBehavior: .none,
            children: [
              NetworkImgLayer(
                type: .avatar,
                src: item.face,
                width: 35,
                height: 35,
                fadeInDuration: .zero,
              ),
              if (item.official?.type case final type? when type != -1)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: .circle,
                      color: colorScheme.surface,
                    ),
                    child: item.official?.type == 0
                        ? const Icon(
                            Icons.offline_bolt,
                            color: BiliColors.yellow,
                            size: 14,
                          )
                        : const Icon(
                            Icons.offline_bolt,
                            color: Colors.lightBlueAccent,
                            size: 14,
                          ),
                  ),
                ),
              Positioned(
                top: 0,
                right: -6,
                child: Obx(
                  () {
                    if (introController.staffRelations['status'] == true &&
                        introController.staffRelations['${item.mid}'] == null) {
                      return Material(
                        type: .circle,
                        color: colorScheme.secondaryContainer,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => RequestUtils.actionRelationMod(
                            context: context,
                            mid: item.mid,
                            isFollow: false,
                            afterMod: (val) =>
                                introController.staffRelations['${item.mid}'] =
                                    true,
                          ),
                          child: Padding(
                            padding: const .all(2),
                            child: Icon(
                              MdiIcons.plus,
                              size: 16,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              Text(
                item.name!,
                maxLines: 1,
                overflow: .ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: (item.vip?.status ?? 0) > 0 && item.vip?.type == 2
                      ? colorScheme.vipColor
                      : null,
                ),
              ),
              Text(
                item.title!,
                style: TextStyle(fontSize: 12, color: colorScheme.outline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(
    VoidCallback onPushMember,
  ) => GestureDetector(
    onTap: onPushMember,
    behavior: .opaque,
    onSecondaryTap:
        PlatformUtils.isDesktop && introController.horizontalMemberPage
        ? () => Get.toNamed(
            '/member?mid=${introController.userStat.value.card?.mid}&from_view_aid=${videoDetailCtr.aid}',
          )
        : null,
    child: Obx(
      () {
        final userStat = introController.userStat.value;
        final isVip = (userStat.card?.vip?.status ?? 0) > 0;
        return Row(
          spacing: 10,
          mainAxisSize: .min,
          children: [
            PendantAvatar(
              userStat.card?.face,
              size: 35,
              badgeSize: 14,
              vipStatus: userStat.card?.vip?.status,
              officialType: userStat.card?.official?.type,
            ),
            Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  userStat.card?.name ?? "",
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: isVip && userStat.card?.vip?.type == 2
                        ? colorScheme.vipColor
                        : null,
                  ),
                ),
                Text(
                  '${NumUtils.numFormat(userStat.follower)}粉丝    ${'${NumUtils.numFormat(userStat.archiveCount)}视频'}',
                  style: TextStyle(fontSize: 12, color: colorScheme.outline),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _buildInfo(VideoDetailData videoDetail, VideoStat? stat, int? pubdate) {
    final glasmio = GlasmioColors.of(context);
    final upName =
        introController.userStat.value.card?.name ?? videoDetail.owner?.name;
    final parts = <String>[
      if (upName != null && upName.isNotEmpty) upName,
      if (stat?.view != null) '${NumUtils.numFormat(stat!.view)}观看',
      if (stat?.danmaku != null) '${NumUtils.numFormat(stat!.danmaku)}弹幕',
      if (pubdate != null) DateFormatUtils.format(pubdate),
    ];
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            parts.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.0,
              color: glasmio.secondaryContent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (MineController.anonymity.value)
          Icon(
            MdiIcons.incognito,
            size: 15,
            color: glasmio.secondaryContent,
            semanticLabel: '无痕',
          ),
        if (introController.isShowOnlineTotal)
          Obx(
            () => Text(
              '${introController.total.value}人在看',
              style: TextStyle(
                fontSize: 12.5,
                color: glasmio.secondaryContent,
              ),
            ),
          ),
      ],
    );
  }

  Widget get _aiBtn => Positioned(
    right: 8,
    child: Center(
      child: GestureDetector(
        behavior: .opaque,
        onTap: () async {
          if (introController.aiConclusionResult == null) {
            await introController.aiConclusion();
          }
          if (introController.aiConclusionResult case AiConclusionResult(
            :final summary,
            :final outline,
          )) {
            if (summary?.isNotEmpty == true || outline?.isNotEmpty == true) {
              widget.showAiBottomSheet();
            } else {
              SmartDialog.showToast("当前视频不支持AI视频总结");
            }
          }
        },
        child: Image.asset(
          semanticLabel: 'AI总结',
          Assets.ai,
          height: 18,
          width: 18,
          cacheHeight: 18.cacheSize(context),
        ),
      ),
    ),
  );

  Widget _buildTags(List<VideoTagItem> tags) {
    return Padding(
      padding: const .only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: tags
            .map(
              (item) => SearchText(
                fontSize: 13,
                text: switch (item.tagType) {
                  'bgm' => item.tagName!.replaceFirst('发现', '♫ BGM：'),
                  'topic' => '#${item.tagName}',
                  _ => item.tagName!,
                },
                onTap: switch (item.tagType) {
                  'bgm' => (_) => Get.toNamed(
                    '/musicDetail',
                    parameters: {'musicId': item.musicId!},
                  ),
                  'topic' => (_) => Get.toNamed(
                    '/dynTopic',
                    parameters: {'id': item.tagId!.toString()},
                  ),
                  _ => (tagName) => Get.toNamed(
                    '/searchResult',
                    parameters: {'keyword': tagName},
                  ),
                },
                onLongPress: Utils.copyText,
              ),
            )
            .toList(),
      ),
    );
  }
}
