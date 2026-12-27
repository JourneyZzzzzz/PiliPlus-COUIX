import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/mine/widgets/download_item.dart';
import 'package:PiliPlus/pages/mine/widgets/fav_item.dart';
import 'package:PiliPlus/pages/mine/widgets/history_item.dart';
import 'package:PiliPlus/pages/mine/widgets/later_item.dart';
import 'package:PiliPlus/pages/mine/widgets/sub_item.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class MinePage extends StatefulWidget {
  const MinePage({
    super.key,
    this.showBackBtn = false,
  });

  final bool showBackBtn;

  @override
  State<MinePage> createState() => _MediaPageState();
}

class _MediaPageState extends CommonPageState<MinePage>
    with AutomaticKeepAliveClientMixin {
  final MineController controller = Get.putOrFind(MineController.new);
  late final MainController _mainController = Get.find<MainController>();
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _compactProgress.dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  bool get checkPage =>
      _mainController.navigationBars[0] != NavigationBarType.mine &&
      _mainController.selectedIndex.value == 0;

  @override
  bool onNotificationType1(UserScrollNotification notification) {
    if (checkPage) return false;
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (checkPage) return false;
    return super.onNotificationType2(notification);
  }

  void _requireLoginOrNavigate(String route) {
    if (!controller.isLogin) {
      SmartDialog.showToast('账号未登录');
      return;
    }
    Get.toNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final glasmio = GlasmioColors.of(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;
    final double availW =
        (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
    final bool useTopPadNav =
        GlasmioAdaptivePolicy.useTopCenterPadNav(screenSize);
    final double hInset = GlasmioAdaptivePolicy.readableHorizontalMargin(
      availW,
      baseInset: GlasmioAdaptivePolicy.horizontalInset(screenSize),
      maxContentWidth: GlasmioAdaptivePolicy.multiColumnFeedMaxWidth,
    );
    final double leftEdge = viewPad.left + hInset;
    final double rightEdge = viewPad.right + hInset;
    final bool isWide = availW >= 720.0;
    final double cardWidth = isWide ? 212.0 : 172.0;
    final double cardHeight = (cardWidth * 10.0 / 16.0).roundToDouble();
    final double shelfHeight = cardHeight + 54.0;

    final Widget scrollContent = Material(
      type: MaterialType.transparency,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 &&
              notification.metrics.axis == Axis.vertical) {
            final double next =
                (notification.metrics.pixels / 36.0).clamp(0.0, 1.0);
            if ((next - _compactProgress.value).abs() > 0.01) {
              _compactProgress.value = next;
            }
          }
          return false;
        },
        child: GlasmioHeaderInset(
          height: totalHeaderHeight + 8.0,
          child: refreshIndicator(
            onRefresh: controller.onRefresh,
            child: onBuild(
              ListView(
                padding: EdgeInsets.only(
                  top: totalHeaderHeight + 8.0,
                  bottom: (useTopPadNav ? 36.0 : 104.0) + viewPad.bottom,
                ),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  // 1. Account hero & compact status/controls card
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      leftEdge,
                      0.0,
                      rightEdge,
                      18.0,
                    ),
                    child: _buildAccountHeroCard(glasmio, isWide: isWide),
                  ),

                  // 2. 观看记录
                  _buildRemoteMediaShelf(
                    glasmio: glasmio,
                    title: '观看记录',
                    icon: Icons.history_rounded,
                    tint: const Color(0xFF30B0C7),
                    leftEdge: leftEdge,
                    rightEdge: rightEdge,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    shelfHeight: shelfHeight,
                    loadingState: controller.historyCtr.loadingState,
                    onViewAll: () => _requireLoginOrNavigate('/history'),
                    onRetry: controller.historyCtr.onReload,
                    emptyText: '暂无观看记录',
                    itemBuilder: (item) => MineHistoryItem(
                      item: item,
                      width: cardWidth,
                      height: cardHeight,
                      onPop: () =>
                          controller.historyCtr.onRefresh(isManual: false),
                    ),
                  ),

                  // 3. 账号收藏
                  _buildRemoteMediaShelf(
                    glasmio: glasmio,
                    title: '账号收藏',
                    icon: Icons.star_rounded,
                    tint: const Color(0xFFFF9500),
                    leftEdge: leftEdge,
                    rightEdge: rightEdge,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    shelfHeight: shelfHeight,
                    loadingState: controller.favCtr.loadingState,
                    onViewAll: () => _requireLoginOrNavigate('/fav'),
                    onRetry: controller.favCtr.onReload,
                    emptyText: '暂无收藏夹',
                    itemBuilder: (item) => FavFolderItem(
                      item: item,
                      width: cardWidth,
                      height: cardHeight,
                      onPop: () => controller.favCtr.onRefresh(isManual: false),
                    ),
                  ),

                  // 4. 稍后再看
                  _buildRemoteMediaShelf(
                    glasmio: glasmio,
                    title: '稍后再看',
                    icon: Icons.watch_later_outlined,
                    tint: const Color(0xFF5856D6),
                    leftEdge: leftEdge,
                    rightEdge: rightEdge,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    shelfHeight: shelfHeight,
                    loadingState: controller.laterCtr.loadingState,
                    onViewAll: () => _requireLoginOrNavigate('/later'),
                    onRetry: controller.laterCtr.onReload,
                    emptyText: '稍后再看列表为空',
                    itemBuilder: (item) => MineLaterItem(
                      item: item,
                      width: cardWidth,
                      height: cardHeight,
                      onPop: () =>
                          controller.laterCtr.onRefresh(isManual: false),
                    ),
                  ),

                  // 5. 我的订阅
                  _buildRemoteMediaShelf(
                    glasmio: glasmio,
                    title: '我的订阅',
                    icon: Icons.subscriptions_outlined,
                    tint: const Color(0xFF34C759),
                    leftEdge: leftEdge,
                    rightEdge: rightEdge,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    shelfHeight: shelfHeight,
                    loadingState: controller.subCtr.loadingState,
                    onViewAll: () => _requireLoginOrNavigate('/subscription'),
                    onRetry: controller.subCtr.onReload,
                    emptyText: '暂无订阅合集或收藏夹',
                    itemBuilder: (item) => MineSubItem(
                      item: item,
                      width: cardWidth,
                      height: cardHeight,
                      onPop: () => controller.subCtr.onRefresh(isManual: false),
                    ),
                  ),

                  // 6. 离线缓存
                  _buildOfflineDownloadShelf(
                    glasmio: glasmio,
                    leftEdge: leftEdge,
                    rightEdge: rightEdge,
                    cardWidth: cardWidth,
                    cardHeight: cardHeight,
                    shelfHeight: shelfHeight,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return ColoredBox(
      color: glasmio.groupedBackground,
      child: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 28.0,
          child: scrollContent,
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: leftEdge,
          right: rightEdge,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: Row(
              children: [
                if (widget.showBackBtn) ...[
                  GlasmioGlassButton.icon(
                    size: GlasmioSpacing.headerButtonSize,
                    semanticLabel: '返回',
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: glasmio.content,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '我的',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: glasmio.content,
                    ),
                  ),
                ] else
                  ValueListenableBuilder<double>(
                    valueListenable: _compactProgress,
                    builder: (context, progress, _) => GlasmioLargeTitleHeader(
                      title: '我的',
                      compactProgress: progress,
                    ),
                  ),
                const Spacer(),
                // Unread message bell orb (only when logged in)
                Obx(() {
                  if (!controller.isLogin) {
                    return const SizedBox.shrink();
                  }
                  final unread = _mainController.msgUnReadCount.value;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10.0),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        GlasmioGlassButton.icon(
                          size: GlasmioSpacing.headerButtonSize,
                          semanticLabel: '账号消息',
                          onTap: () {
                            _mainController
                              ..clearUnreadMsg()
                              ..lastCheckUnreadAt =
                                  DateTime.now().millisecondsSinceEpoch;
                            Get.toNamed('/whisper');
                          },
                          child: Icon(
                            Icons.notifications_none_rounded,
                            size: 20,
                            color: glasmio.content,
                          ),
                        ),
                        if (unread != null && unread.isNotEmpty)
                          Positioned(
                            top: 8.0,
                            right: 9.0,
                            child: Container(
                              width: 8.0,
                              height: 8.0,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF3B30),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                // Top-right Settings gear button -> full Master-Detail SettingPage
                GlasmioGlassButton.icon(
                  size: GlasmioSpacing.headerButtonSize,
                  semanticLabel: '设置',
                  onTap: () => Get.toNamed('/setting', preventDuplicates: false),
                  child: Icon(
                    Icons.settings_outlined,
                    size: 20.5,
                    color: glasmio.content,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountHeroCard(
    GlasmioColors glasmio, {
    required bool isWide,
  }) {
    return GlasmioGroupedCard(
      margin: EdgeInsets.zero,
      dividerIndent: 16.0,
      children: [
        _buildAccountProfileRow(glasmio, isWide: isWide),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
          child: Row(
            children: [
              // Incognito toggle chip
              Obx(() {
                final anonymity = MineController.anonymity.value;
                return _buildQuickActionChip(
                  glasmio: glasmio,
                  icon: anonymity ? MdiIcons.incognito : MdiIcons.incognitoOff,
                  tint: const Color(0xFF5856D6),
                  label: anonymity ? '无痕已开' : '无痕模式',
                  active: anonymity,
                  onTap: MineController.onChangeAnonymity,
                );
              }),
              const SizedBox(width: 10.0),
              // Theme mode toggle chip
              Obx(
                () => _buildQuickActionChip(
                  glasmio: glasmio,
                  icon: Icons.brightness_6_outlined,
                  tint: const Color(0xFF34C759),
                  label: controller.themeType.value.label,
                  onTap: controller.onChangeTheme,
                ),
              ),
              const Spacer(),
              // Account switcher / multi-account manager
              _buildQuickActionChip(
                glasmio: glasmio,
                icon: Icons.group_rounded,
                tint: const Color(0xFF007AFF),
                label: '账号切换',
                onTap: () => LoginPageController.switchAccountDialog(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionChip({
    required GlasmioColors glasmio,
    required IconData icon,
    required Color tint,
    required String label,
    bool active = false,
    required VoidCallback onTap,
  }) {
    final Color bg = active
        ? tint.withValues(alpha: glasmio.isDark ? 0.28 : 0.14)
        : (glasmio.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.045));
    return Material(
      color: bg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 7.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5.0,
            children: [
              Icon(icon, size: 15.5, color: active ? tint : glasmio.content),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: active ? tint : glasmio.content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountProfileRow(
    GlasmioColors glasmio, {
    required bool isWide,
  }) {
    return Obx(() {
      final userInfo = controller.userInfo.value;
      final userStat = controller.userStat.value;
      final bool isLogin = controller.isLogin;
      final int uid = Accounts.main.mid;
      final String subtitle = isLogin
          ? 'UID $uid · 个人主页'
          : '点击登录 B 站账号';

      final Widget statsRow = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildStatPill(
            glasmio,
            label: '动态',
            value: userStat.dynamicCount,
            onTap: () => controller.push('memberDynamics'),
          ),
          _buildStatPill(
            glasmio,
            label: '关注',
            value: userStat.following,
            onTap: () => controller.push('follow'),
          ),
          _buildStatPill(
            glasmio,
            label: '粉丝',
            value: userStat.follower,
            onTap: () => controller.push('fan'),
          ),
        ],
      );

      return InkWell(
        onTap: controller.onLogin,
        onLongPress: () {
          Feedback.forLongPress(context);
          controller.onLogin(true);
        },
        onSecondaryTap: PlatformUtils.isMobile
            ? null
            : () => controller.onLogin(true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  userInfo.face != null
                      ? NetworkImgLayer(
                          src: userInfo.face,
                          type: .avatar,
                          width: 54,
                          height: 54,
                        )
                      : ClipOval(
                          child: Image.asset(
                            Assets.avatarPlaceHolder,
                            width: 54,
                            height: 54,
                            cacheHeight: 54.cacheSize(context),
                          ),
                        ),
                  const SizedBox(width: 14.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                userInfo.uname ?? '点击登录',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17.0,
                                  fontWeight: FontWeight.w500,
                                  color: glasmio.content,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2.0),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18.0,
                              color: glasmio.tertiaryContent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3.0),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: glasmio.secondaryContent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isWide && isLogin) ...[
                    const SizedBox(width: 12.0),
                    statsRow,
                  ],
                ],
              ),
              if (!isWide && isLogin) ...[
                const SizedBox(height: 12.0),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatPill(
                      glasmio,
                      label: '动态',
                      value: userStat.dynamicCount,
                      onTap: () => controller.push('memberDynamics'),
                    ),
                    _buildStatPill(
                      glasmio,
                      label: '关注',
                      value: userStat.following,
                      onTap: () => controller.push('follow'),
                    ),
                    _buildStatPill(
                      glasmio,
                      label: '粉丝',
                      value: userStat.follower,
                      onTap: () => controller.push('fan'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  Widget _buildStatPill(
    GlasmioColors glasmio, {
    required String label,
    required int? value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${value ?? '-'}',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                color: glasmio.content,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.0,
                color: glasmio.secondaryContent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShelfHeader({
    required GlasmioColors glasmio,
    required String title,
    required IconData icon,
    required Color tint,
    required double leftEdge,
    required double rightEdge,
    required VoidCallback onViewAll,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(leftEdge, 4.0, rightEdge, 10.0),
      child: Row(
        children: [
          Container(
            width: 26.0,
            height: 26.0,
            decoration: ShapeDecoration(
              color: tint.withValues(alpha: glasmio.isDark ? 0.24 : 0.14),
              shape: GlasmioShapes.continuous(7.5),
            ),
            child: Icon(icon, size: 15.5, color: tint),
          ),
          const SizedBox(width: 8.0),
          Text(
            title,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w500,
              color: glasmio.content,
            ),
          ),
          const Spacer(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onViewAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '全部',
                    style: TextStyle(
                      fontSize: 13.0,
                      color: glasmio.secondaryContent,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17.0,
                    color: glasmio.tertiaryContent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoteMediaShelf<T>({
    required GlasmioColors glasmio,
    required String title,
    required IconData icon,
    required Color tint,
    required double leftEdge,
    required double rightEdge,
    required double cardWidth,
    required double cardHeight,
    required double shelfHeight,
    required Rx<LoadingState<List<T>?>> loadingState,
    required VoidCallback onViewAll,
    required VoidCallback onRetry,
    required String emptyText,
    required Widget Function(T item) itemBuilder,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildShelfHeader(
            glasmio: glasmio,
            title: title,
            icon: icon,
            tint: tint,
            leftEdge: leftEdge,
            rightEdge: rightEdge,
            onViewAll: onViewAll,
          ),
          Obx(() {
            if (!controller.isLogin) {
              return _buildShelfPlaceholder(
                glasmio: glasmio,
                leftEdge: leftEdge,
                rightEdge: rightEdge,
                text: '登录后同步$title',
                actionLabel: '去登录',
                onTap: controller.onLogin,
              );
            }
            return switch (loadingState.value) {
              Loading() => _buildShelfSkeleton(
                glasmio: glasmio,
                leftEdge: leftEdge,
                rightEdge: rightEdge,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                shelfHeight: shelfHeight,
              ),
              Success(:final response) =>
                response != null && response.isNotEmpty
                    ? SizedBox(
                        height: shelfHeight,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.only(
                            left: leftEdge,
                            right: rightEdge,
                          ),
                          itemCount: response.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 12.0),
                          itemBuilder: (_, index) =>
                              itemBuilder(response[index]),
                        ),
                      )
                    : _buildShelfPlaceholder(
                        glasmio: glasmio,
                        leftEdge: leftEdge,
                        rightEdge: rightEdge,
                        text: emptyText,
                        onTap: onViewAll,
                      ),
              Error(:final errMsg) => _buildShelfPlaceholder(
                glasmio: glasmio,
                leftEdge: leftEdge,
                rightEdge: rightEdge,
                text: errMsg ?? '加载失败',
                actionLabel: '重试',
                onTap: onRetry,
              ),
            };
          }),
        ],
      ),
    );
  }

  Widget _buildOfflineDownloadShelf({
    required GlasmioColors glasmio,
    required double leftEdge,
    required double rightEdge,
    required double cardWidth,
    required double cardHeight,
    required double shelfHeight,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildShelfHeader(
            glasmio: glasmio,
            title: '离线缓存',
            icon: Icons.download_for_offline_outlined,
            tint: const Color(0xFF007AFF),
            leftEdge: leftEdge,
            rightEdge: rightEdge,
            onViewAll: () => Get.toNamed('/download'),
          ),
          Obx(() {
            if (!controller.downloadsLoaded.value) {
              return _buildShelfSkeleton(
                glasmio: glasmio,
                leftEdge: leftEdge,
                rightEdge: rightEdge,
                cardWidth: cardWidth,
                cardHeight: cardHeight,
                shelfHeight: shelfHeight,
              );
            }
            final items = controller.downloads;
            if (items.isEmpty) {
              return _buildShelfPlaceholder(
                glasmio: glasmio,
                leftEdge: leftEdge,
                rightEdge: rightEdge,
                text: '暂无本地离线缓存视频',
                actionLabel: '管理缓存',
                onTap: () => Get.toNamed('/download'),
              );
            }
            return SizedBox(
              height: shelfHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(left: leftEdge, right: rightEdge),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12.0),
                itemBuilder: (_, index) => MineDownloadItem(
                  item: items[index],
                  width: cardWidth,
                  height: cardHeight,
                  onPop: () => controller.onRefresh(isManual: false),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildShelfSkeleton({
    required GlasmioColors glasmio,
    required double leftEdge,
    required double rightEdge,
    required double cardWidth,
    required double cardHeight,
    required double shelfHeight,
  }) {
    final Color fill = glasmio.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.045);
    return SizedBox(
      height: shelfHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.only(left: leftEdge, right: rightEdge),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(width: 12.0),
        itemBuilder: (_, _) => SizedBox(
          width: cardWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: cardWidth,
                height: cardHeight,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: cardWidth * 0.85,
                height: 12,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: const BorderRadius.all(Radius.circular(6)),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: cardWidth * 0.55,
                height: 10,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: const BorderRadius.all(Radius.circular(5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShelfPlaceholder({
    required GlasmioColors glasmio,
    required double leftEdge,
    required double rightEdge,
    required String text,
    String? actionLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.only(left: leftEdge, right: rightEdge),
      child: Material(
        color: glasmio.elevatedBackground,
        shape: GlasmioShapes.continuous(
          16.0,
          side: BorderSide(
            color: glasmio.separator.withValues(
              alpha: glasmio.isDark ? 0.25 : 0.45,
            ),
            width: 0.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 18.0,
            ),
            child: Row(
              children: [
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: glasmio.secondaryContent,
                  ),
                ),
                const Spacer(),
                if (actionLabel != null)
                  Text(
                    actionLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: glasmio.accent,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
