import 'dart:async' show Timer;

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/mine_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/mine/widgets/fav_item.dart';
import 'package:PiliPlus/pages/mine/widgets/history_item.dart';
import 'package:PiliPlus/pages/mine/widgets/item_layout.dart';
import 'package:PiliPlus/pages/mine/widgets/later_item.dart';
import 'package:PiliPlus/pages/mine/widgets/sub_item.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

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
  late ThemeData theme;
  late Color secondary;
  ColorScheme get colorScheme => theme.colorScheme;

  @override
  bool get wantKeepAlive => true;

  bool get checkPage =>
      _mainController.navigationBars[0] != NavigationBarType.mine &&
      _mainController.selectedIndex.value == 0;

  @override
  bool onNotificationType1(UserScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType2(notification);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
    secondary = colorScheme.secondary;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final glasmio = GlasmioColors.of(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;

    final Widget scrollContent = Material(
      type: .transparency,
      child: refreshIndicator(
        onRefresh: controller.onRefresh,
        child: onBuild(
          ListView(
            padding: EdgeInsets.only(top: totalHeaderHeight + 6.0),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 2.0, 16.0, 10.0),
                showDividers: false,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: _buildUserInfo(),
                  ),
                ],
              ),
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 10.0),
                showDividers: false,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: _buildActions(),
                  ),
                ],
              ),
              for (final tab in controller.mineTabs)
                switch (tab) {
                  .favorite => Obx(_buildFav),
                  .history => Obx(_buildHistory),
                  .later => Obx(_buildLater),
                  .sub => Obx(_buildSub),
                },
              const ViewSafeArea.bottom(minBottom: 100),
            ],
          ),
        ),
      ),
    );

    return GlasmioBackdropHost(
      sampledContent: GlasmioProgressiveTopBlur(
        blurHeight: totalHeaderHeight + 28.0,
        child: scrollContent,
      ),
      overlayContent: Positioned(
        top: topInset + 6.0,
        left: 0.0,
        right: 0.0,
        child: _buildHeaderActions(glasmio),
      ),
    );
  }

  Widget _buildActions() {
    return MineItemLayout(
      children: controller.list.map(_buildAction).toList(),
    );
  }

  Widget _buildAction(MineAction action) {
    return InkWell(
      onTap: action.onTap,
      borderRadius: Style.mdRadius,
      child: Column(
        spacing: 6,
        mainAxisSize: .min,
        mainAxisAlignment: .center,
        children: [
          Icon(action.icon, color: secondary),
          Text(action.title, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildHeaderActions(GlasmioColors glasmio) {
    const iconSize = 20.0;
    const padding = EdgeInsets.all(6);
    const constraints = BoxConstraints(minWidth: 36, minHeight: 36);
    const style = ButtonStyle(tapTargetSize: .shrinkWrap);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: GlasmioSpacing.headerButtonSize,
        child: Row(
          children: [
            if (widget.showBackBtn)
              GlasmioGlassButton.icon(
                size: GlasmioSpacing.headerButtonSize,
                semanticLabel: '返回',
                onTap: () => Navigator.of(context).maybePop(),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: glasmio.content,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '我的',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: glasmio.content,
                  ),
                ),
              ),
            const Spacer(),
            Row(
              spacing: 8,
              mainAxisSize: .min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(GlasmioSpacing.headerButtonSize * 0.5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: glasmio.isDark ? 0.28 : 0.06,
                        ),
                        blurRadius: 12,
                        spreadRadius: -2,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    height: GlasmioSpacing.headerButtonSize,
                    child: GlasmioSurface(
                      cornerRadius: GlasmioSpacing.headerButtonSize * 0.5,
                      material: GlasmioMaterialPreset.regularSmall,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisSize: .min,
                          children: [
                            if (!_mainController.hasHome) ...[
                              IconButton(
                                iconSize: iconSize,
                                padding: padding,
                                constraints: constraints,
                                style: style,
                                tooltip: '搜索',
                                onPressed: () => Get.toNamed('/search'),
                                icon: Icon(Icons.search, color: glasmio.content),
                              ),
                              msgBadge(_mainController),
                            ],
                            if (GStorage.reply != null)
                              IconButton(
                                iconSize: iconSize,
                                padding: padding,
                                constraints: constraints,
                                style: style,
                                tooltip: '评论记录',
                                onPressed: () => Get.toNamed('/myReply'),
                                icon: Icon(
                                  Icons.message_outlined,
                                  color: glasmio.content,
                                ),
                              ),
                            Obx(
                              () {
                                final anonymity = MineController.anonymity.value;
                                return IconButton(
                                  iconSize: iconSize,
                                  padding: padding,
                                  constraints: constraints,
                                  style: style,
                                  tooltip: "${anonymity ? '退出' : '进入'}无痕模式",
                                  onPressed: MineController.onChangeAnonymity,
                                  icon: Icon(
                                    anonymity
                                        ? MdiIcons.incognito
                                        : MdiIcons.incognitoOff,
                                    color: glasmio.content,
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              iconSize: iconSize,
                              padding: padding,
                              constraints: constraints,
                              style: style,
                              tooltip: '切换账号',
                              onPressed: () =>
                                  LoginPageController.switchAccountDialog(context),
                              icon: Icon(
                                Icons.switch_account_outlined,
                                color: glasmio.content,
                              ),
                            ),
                            Obx(
                              () => IconButton(
                                iconSize: iconSize,
                                padding: padding,
                                constraints: constraints,
                                style: style,
                                tooltip: '切换至${controller.nextThemeType.label}主题',
                                onPressed: controller.onChangeTheme,
                                icon: IconTheme(
                                  data: IconThemeData(
                                    size: iconSize,
                                    color: glasmio.content,
                                  ),
                                  child: controller.themeType.value.icon,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                GlasmioGlassButton.icon(
                  size: GlasmioSpacing.headerButtonSize,
                  semanticLabel: '设置',
                  onTap: () => Get.toNamed('/setting', preventDuplicates: false),
                  child: Icon(
                    Icons.settings_outlined,
                    size: 21,
                    color: glasmio.content,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserInfo() {
    final style = TextStyle(
      fontSize: theme.textTheme.titleMedium!.fontSize,
      fontWeight: FontWeight.bold,
    );
    final labelStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    final coinLabelStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      color: theme.colorScheme.outline,
    );
    final coinValStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      fontWeight: FontWeight.bold,
      color: secondary,
    );
    return Obx(() {
      final userInfo = controller.userInfo.value;
      final levelInfo = userInfo.levelInfo;
      final hasLevel = levelInfo != null;
      final isVip = userInfo.vipStatus != null && userInfo.vipStatus! > 0;
      final userStat = controller.userStat.value;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: .opaque,
            onTap: controller.onLogin,
            onLongPress: () {
              Feedback.forLongPress(context);
              controller.onLogin(true);
            },
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : () => controller.onLogin(true),
            child: Row(
              mainAxisSize: .min,
              children: [
                const SizedBox(width: 20),
                userInfo.face != null
                    ? Stack(
                        clipBehavior: .none,
                        children: [
                          NetworkImgLayer(
                            src: userInfo.face,
                            type: .avatar,
                            width: 55,
                            height: 55,
                          ),
                          if (isVip)
                            Positioned(
                              right: -1,
                              bottom: -2,
                              child: SvgPicture.asset(
                                Assets.vipIcon,
                                height: 19,
                                semanticsLabel: "大会员",
                              ),
                            ),
                        ],
                      )
                    : ClipOval(
                        child: Image.asset(
                          width: 55,
                          height: 55,
                          cacheHeight: 55.cacheSize(context),
                          Assets.avatarPlaceHolder,
                          semanticLabel: "默认头像",
                        ),
                      ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    mainAxisAlignment: .center,
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Flexible(
                            child: Text(
                              userInfo.uname ?? '点击登录',
                              style: theme.textTheme.titleMedium!.copyWith(
                                height: 1,
                                color: isVip && userInfo.vipType == 2
                                    ? theme.colorScheme.vipColor
                                    : null,
                              ),
                              maxLines: 1,
                              overflow: .ellipsis,
                            ),
                          ),
                          BiliUtils.levelPicture(
                            levelInfo?.currentLevel ?? 0,
                            isSeniorMember: userInfo.isSeniorMember == 1,
                            height: 10,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '硬币 ',
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: userInfo.money?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "      经验 ",
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: levelInfo?.currentExp?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "/${levelInfo?.nextExp ?? '-'}",
                              style: coinLabelStyle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 225),
                        child: LinearProgressIndicator(
                          minHeight: 2.25,
                          value: hasLevel
                              ? levelInfo.currentExp! / levelInfo.nextExp!
                              : 0,
                          backgroundColor: theme.colorScheme.outline.withValues(
                            alpha: 0.4,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(secondary),
                          stopIndicatorColor: Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              _btn(
                count: userStat.dynamicCount,
                countStyle: style,
                name: '动态',
                labelStyle: labelStyle,
                onTap: () => controller.push('memberDynamics'),
              ),
              _btn(
                count: userStat.following,
                countStyle: style,
                name: '关注',
                labelStyle: labelStyle,
                onTap: () => controller.push('follow'),
              ),
              _btn(
                count: userStat.follower,
                countStyle: style,
                name: '粉丝',
                labelStyle: labelStyle,
                onTap: () => controller.push('fan'),
              ),
            ],
          ),
        ],
      );
    });
  }

  Widget _btn({
    required int? count,
    required TextStyle countStyle,
    required String name,
    required TextStyle? labelStyle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: Style.mdRadius,
      child: Column(
        spacing: 4,
        mainAxisSize: .min,
        mainAxisAlignment: .center,
        children: [
          Text(count?.toString() ?? '-', style: countStyle),
          Text(name, style: labelStyle),
        ],
      ),
    );
  }

  void _autoRefresh(MineRefreshMixin tabCtr) => Timer(
    const Duration(milliseconds: 150),
    () => tabCtr.onRefresh(isManual: false),
  );

  Widget _buildFav() {
    return _buildTab(
      .favorite,
      controller.favCtr!,
      itemBuilder: (element) => FavFolderItem(
        item: element,
        onPop: () => _autoRefresh(controller.favCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/fav',
      )?.whenComplete(() => _autoRefresh(controller.favCtr!)),
    );
  }

  Widget _buildHistory() {
    return _buildTab(
      .history,
      controller.historyCtr!,
      itemBuilder: (element) => MineHistoryItem(
        item: element,
        onPop: () => _autoRefresh(controller.historyCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/history',
      )?.whenComplete(() => _autoRefresh(controller.historyCtr!)),
    );
  }

  Widget _buildLater() {
    return _buildTab(
      .later,
      controller.laterCtr!,
      itemBuilder: (element) => MineLaterItem(
        item: element,
        onPop: () => _autoRefresh(controller.laterCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/later',
      )?.whenComplete(() => _autoRefresh(controller.laterCtr!)),
    );
  }

  Widget _buildSub() {
    return _buildTab(
      .sub,
      controller.subCtr!,
      itemBuilder: (element) => MineSubItem(
        item: element,
        onPop: () => _autoRefresh(controller.subCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/subscription',
      )?.whenComplete(() => _autoRefresh(controller.subCtr!)),
    );
  }

  Widget _buildTab<R, T>(
    MineTabType tab,
    MineRefreshMixin<R, T> tabCtr, {
    required Widget Function(T element) itemBuilder,
    required VoidCallback onPushDetail,
  }) {
    final Widget child;
    switch (tabCtr.loadingState.value) {
      case Loading _:
        return const SizedBox.shrink();
      case Success(:final response):
        if (response == null || response.isEmpty) {
          return const SizedBox.shrink();
        }
        child = SizedBox(
          height: 180,
          child: ListView.separated(
            itemCount: response.length,
            controller: tabCtr.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const .only(left: 20, top: 10, right: 20),
            itemBuilder: (context, index) {
              if (index == response.length - 1) {
                tabCtr.onLoadMore();
              }
              return SizedBox(width: 180, child: itemBuilder(response[index]));
            },
            scrollDirection: .horizontal,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
          ),
        );
      case Error(:final errMsg):
        if (errMsg == null) return const SizedBox.shrink();
        child = SizedBox(
          height: 160,
          child: Center(child: Text(errMsg, textAlign: .center)),
        );
    }
    return GlasmioGroupedCard(
      margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 12.0),
      showDividers: false,
      children: [
        ListTile(
          dense: true,
          onTap: onPushDetail,
          title: Padding(
            padding: const .only(left: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${tab.label}  ',
                    style: const TextStyle(fontSize: 16, fontWeight: .bold),
                  ),
                  if (tabCtr.count != null)
                    TextSpan(
                      text: '${tabCtr.count}  ',
                      style: TextStyle(color: secondary),
                    ),
                  WidgetSpan(
                    child: Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          trailing: IconButton(
            tooltip: '刷新',
            onPressed: tabCtr.onRefresh,
            icon: const Icon(Icons.refresh, size: 20),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10.0),
          child: child,
        ),
      ],
    );
  }
}
