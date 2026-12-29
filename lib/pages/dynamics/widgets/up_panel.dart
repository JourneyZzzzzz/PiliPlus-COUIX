import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/live_follow/view.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class UpPanel extends StatefulWidget {
  const UpPanel({
    super.key,
    required this.upData,
    required this.dynamicsController,
  });

  final FollowUpModel upData;
  final DynamicsController dynamicsController;

  @override
  State<UpPanel> createState() => _UpPanelState();
}

class _UpPanelState extends State<UpPanel> {
  late final controller = widget.dynamicsController;
  late final isTop = controller.upPanelPosition == UpPanelPosition.top;
  ScrollController? _topScrollController;

  @override
  void initState() {
    super.initState();
    if (isTop) {
      _topScrollController = ScrollController();
    }
  }

  @override
  void dispose() {
    _topScrollController?.dispose();
    super.dispose();
  }

  void toFollowPage() => Get.to(const LiveFollowPage());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glasmio = GlasmioColors.of(context);
    final upData = widget.upData;
    final upList = upData.upList;
    final liveList = upData.liveUsers?.items;
    if (isTop) {
      return CustomScrollView(
        scrollDirection: .horizontal,
        physics: const AlwaysScrollableScrollPhysics(),
        controller: _topScrollController,
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(width: 10)),
          if (upList != null && upList.isNotEmpty)
            SliverList.builder(
              itemCount: upList.length,
              itemBuilder: (context, index) {
                return Obx(() => upItemBuild(theme, upList[index]));
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(width: 10)),
        ],
      );
    }
    return CustomScrollView(
      scrollDirection: isTop ? .horizontal : .vertical,
      physics: const AlwaysScrollableScrollPhysics(),
      controller: controller.scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: Padding(
              padding: isTop
                  ? const EdgeInsets.only(left: 10, right: 6)
                  : const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Material(
                color: glasmio.accent.withValues(
                  alpha: glasmio.isDark ? 0.22 : 0.12,
                ),
                shape: GlasmioShapes.continuous(14.0),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() {
                    controller.showLiveUp = !controller.showLiveUp;
                  }),
                  onLongPress: toFollowPage,
                  onSecondaryTap: PlatformUtils.isMobile ? null : toFollowPage,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isTop ? 10 : 6,
                      vertical: isTop ? 8 : 6,
                    ),
                    child: Text.rich(
                      textAlign: .center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: glasmio.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Live(${upData.liveUsers?.count ?? 0})',
                          ),
                          if (!isTop) ...[
                            const TextSpan(text: '\n'),
                            WidgetSpan(
                              alignment: .middle,
                              child: Icon(
                                controller.showLiveUp
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                size: 14,
                                color: glasmio.accent,
                              ),
                            ),
                          ] else
                            WidgetSpan(
                              alignment: .middle,
                              child: Icon(
                                controller.showLiveUp
                                    ? Icons.keyboard_arrow_right_rounded
                                    : Icons.keyboard_arrow_left_rounded,
                                color: glasmio.accent,
                                size: 15,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (controller.showLiveUp && liveList != null && liveList.isNotEmpty)
          SliverList.builder(
            itemCount: liveList.length,
            itemBuilder: (context, index) {
              return upItemBuild(theme, liveList[index]);
            },
          ),
        SliverToBoxAdapter(
          child: upItemBuild(theme, UpItem(face: '', uname: '全部动态', mid: -1)),
        ),
        SliverToBoxAdapter(
          child: Obx(
            () => upItemBuild(
              theme,
              UpItem(
                uname: '我',
                face: controller.accountService.face.value,
                mid: Accounts.main.mid,
              ),
            ),
          ),
        ),
        if (upList != null && upList.isNotEmpty)
          SliverList.builder(
            itemCount: upList.length,
            itemBuilder: (context, index) {
              return upItemBuild(theme, upList[index]);
            },
          ),
        if (!isTop) const SliverToBoxAdapter(child: SizedBox(height: 200)),
      ],
    );
  }

  void _onSelect(UpItem item) {
    item.hasUpdate = false;
    if (isTop && item.mid != -1 && controller.currentMid == item.mid) {
      controller.onSelectUp(-1);
    } else {
      controller.onSelectUp(item.mid);
    }
    setState(() {});
  }

  Widget upItemBuild(ThemeData theme, UpItem item) {
    final glasmio = GlasmioColors.of(context);
    final currentMid = controller.currentMidRx.value;
    final isLive = item is LiveUserItem;
    final isSelected = !isLive && currentMid == item.mid;
    final isCurrent = isLive || isSelected || currentMid == -1;

    final isAll = item.mid == -1;
    void toMemberPage() => Get.toNamed('/member?mid=${item.mid}');

    Widget avatar;
    if (isAll) {
      avatar = DecoratedBox(
        decoration: BoxDecoration(
          shape: .circle,
          color: const Color(0xFFFB7299),
          border: isSelected
              ? Border.all(color: glasmio.accent, width: 2.0)
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Image.asset(
            width: 28,
            height: 28,
            cacheWidth: 28.cacheSize(context),
            Assets.logo2,
            color: Colors.white,
          ),
        ),
      );
    } else {
      avatar = Container(
        padding: const EdgeInsets.all(2.0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isLive
                ? const Color(0xFFFF3B30)
                : (isSelected ? glasmio.accent : Colors.transparent),
            width: 1.8,
          ),
        ),
        child: NetworkImgLayer(
          width: isTop ? 48 : 36,
          height: isTop ? 48 : 36,
          src: item.face,
          type: .avatar,
        ),
      );
      if (isLive) {
        avatar = Stack(
          clipBehavior: .none,
          children: [
            avatar,
            Positioned(
              bottom: -2,
              left: 0,
              right: 0,
              child: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF3B30),
                    borderRadius: BorderRadius.all(Radius.circular(6.0)),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    child: Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      } else if (item.hasUpdate ?? false) {
        avatar = Stack(
          clipBehavior: .none,
          children: [
            avatar,
            Positioned(
              top: 1,
              right: 1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glasmio.accent,
                  border: Border.all(
                    color: glasmio.elevatedBackground,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        );
      }
    }

    return SizedBox(
      height: isTop ? 86 : 80,
      width: isTop ? 74 : null,
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(14.0)),
        onTap: () {
          feedBack();
          if (isLive) {
            PageUtils.toLiveRoom(item.roomId);
          } else {
            _onSelect(item);
          }
        },
        onLongPress: !isAll ? toMemberPage : null,
        onSecondaryTap: !isAll && !PlatformUtils.isMobile ? toMemberPage : null,
        child: Opacity(
          opacity: isCurrent ? 1 : 0.56,
          child: Column(
            spacing: 5,
            mainAxisSize: .min,
            mainAxisAlignment: .center,
            children: [
              avatar,
              Padding(
                padding: const .symmetric(horizontal: 4),
                child: Text(
                  item.uname ?? '',
                  maxLines: isTop ? 1 : 2,
                  textAlign: .center,
                  overflow: .ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? glasmio.accent
                        : glasmio.content.withValues(alpha: 0.84),
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    height: 1.15,
                    fontSize: 12.0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
