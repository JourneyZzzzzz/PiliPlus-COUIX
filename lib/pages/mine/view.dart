import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/about/view.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/webdav/view.dart';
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
    // Center grouped Mine cards at 680dp max width on landscape / tablet.
    final double extraMargin =
        (GlasmioAdaptivePolicy.readableHorizontalMargin(
                  availW,
                  baseInset: 16.0,
                ) -
                16.0)
            .clamp(0.0, 600.0);
    final double listLeftPad = viewPad.left + extraMargin;
    final double listRightPad = viewPad.right + extraMargin;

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
        child: onBuild(
          ListView(
            padding: EdgeInsets.only(
              top: totalHeaderHeight + 2.0,
              left: listLeftPad,
              right: listRightPad,
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // Top stadium search pill (matches iOS 26/27 Mine/Settings layout)
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 2.0, 16.0, 16.0),
                child: Material(
                  color: glasmio.isDark
                      ? Colors.white.withValues(alpha: 0.09)
                      : Colors.black.withValues(alpha: 0.06),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Get.toNamed('/settingsSearch'),
                    child: SizedBox(
                      height: 40.0,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14.0),
                        child: Row(
                          spacing: 8.0,
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 19.0,
                              color: glasmio.secondaryContent,
                            ),
                            Text(
                              '搜索我的页功能',
                              style: TextStyle(
                                fontSize: 15.0,
                                color: glasmio.secondaryContent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Card 1: Account Profile + UID Switcher + Multi-Account Management
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 10.0),
                dividerIndent: 16.0,
                children: [
                  _buildAccountProfileRow(glasmio),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.group_rounded,
                    tint: const Color(0xFF007AFF),
                    title: '账号管理与分流',
                    subtitle: '添加账号或分配播放与互动身份',
                    onTap: () =>
                        LoginPageController.switchAccountDialog(context),
                  ),
                ],
              ),

              // Section: 账号内容
              const GlasmioSectionTitle('账号内容'),
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 10.0),
                dividerIndent: 62.0,
                children: [
                  Obx(() {
                    final count = _mainController.msgUnReadCount.value;
                    return _buildGroupedRow(
                      glasmio: glasmio,
                      icon: Icons.notifications_none_rounded,
                      tint: const Color(0xFFFF3B30),
                      title: '账号消息',
                      trailingText: count,
                      onTap: () {
                        if (!controller.isLogin) {
                          SmartDialog.showToast('账号未登录');
                          return;
                        }
                        _mainController
                          ..clearUnreadMsg()
                          ..lastCheckUnreadAt =
                              DateTime.now().millisecondsSinceEpoch;
                        Get.toNamed('/whisper');
                      },
                    );
                  }),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.history_rounded,
                    tint: const Color(0xFF30B0C7),
                    title: '观看记录',
                    onTap: () => _requireLoginOrNavigate('/history'),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.star_rounded,
                    tint: const Color(0xFFFF9500),
                    title: '账号收藏',
                    onTap: () => _requireLoginOrNavigate('/fav'),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.watch_later_outlined,
                    tint: const Color(0xFF5856D6),
                    title: '稍后再看',
                    onTap: () => _requireLoginOrNavigate('/later'),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.download_for_offline_outlined,
                    tint: const Color(0xFF007AFF),
                    title: '离线缓存',
                    onTap: () => Get.toNamed('/download'),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.subscriptions_outlined,
                    tint: const Color(0xFF34C759),
                    title: '我的订阅',
                    onTap: () => _requireLoginOrNavigate('/subscription'),
                  ),
                ],
              ),

              // Section: 体验与浏览 (integrated iOS Settings architecture)
              const GlasmioSectionTitle('体验与浏览'),
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 10.0),
                dividerIndent: 62.0,
                children: [
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.palette_outlined,
                    tint: const Color(0xFF32ADE6),
                    title: '外观与显示',
                    subtitle: '跟随系统、深浅模式、字号与帧率',
                    onTap: () => Get.to(
                      () => const CommonSetting(
                        settingType: SettingType.styleSetting,
                      ),
                    ),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.explore_outlined,
                    tint: const Color(0xFFFF2D55),
                    title: '首页、动态与搜索',
                    subtitle: '推荐来源、过滤规则与动态设置',
                    onTap: () => Get.to(
                      () => const CommonSetting(
                        settingType: SettingType.recommendSetting,
                      ),
                    ),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.video_settings_rounded,
                    tint: const Color(0xFFFF9500),
                    title: '视频与画质',
                    subtitle: '默认画质、音质、解码与缓冲策略',
                    onTap: () => Get.to(
                      () => const CommonSetting(
                        settingType: SettingType.videoSetting,
                      ),
                    ),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.touch_app_rounded,
                    tint: const Color(0xFF5856D6),
                    title: '播放与交互',
                    subtitle: '双击长按、全屏、后台播放与字幕',
                    onTap: () => Get.to(
                      () => const CommonSetting(
                        settingType: SettingType.playSetting,
                      ),
                    ),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.subtitles_outlined,
                    tint: const Color(0xFFAF52DE),
                    title: '弹幕与评论',
                    subtitle: '弹幕样式、屏蔽词与评论偏好',
                    onTap: () => Get.to(
                      () => const CommonSetting(
                        settingType: SettingType.dmSetting,
                      ),
                    ),
                  ),
                ],
              ),

              // Section: 快捷与更多
              const GlasmioSectionTitle('更多与工具'),
              GlasmioGroupedCard(
                margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 10.0),
                dividerIndent: 62.0,
                children: [
                  Obx(() {
                    final anonymity = MineController.anonymity.value;
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14.0,
                        vertical: 10.0,
                      ),
                      child: Row(
                        children: [
                          _buildTintedBadge(
                            glasmio,
                            icon: anonymity
                                ? MdiIcons.incognito
                                : MdiIcons.incognitoOff,
                            tint: const Color(0xFF5856D6),
                          ),
                          const SizedBox(width: 12.0),
                          Expanded(
                            child: Text(
                              '无痕模式',
                              style: TextStyle(
                                fontSize: 15.0,
                                fontWeight: FontWeight.w400,
                                color: glasmio.content,
                              ),
                            ),
                          ),
                          GlasmioSwitch(
                            value: anonymity,
                            onChanged: (_) =>
                                MineController.onChangeAnonymity(),
                          ),
                        ],
                      ),
                    );
                  }),
                  Obx(
                    () => _buildGroupedRow(
                      glasmio: glasmio,
                      icon: Icons.brightness_6_outlined,
                      tint: const Color(0xFF34C759),
                      title: '切换主题模式',
                      trailingText: controller.themeType.value.label,
                      onTap: controller.onChangeTheme,
                    ),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.settings_outlined,
                    tint: const Color(0xFF8E8E93),
                    title: '全部设置',
                    subtitle: '隐私、扩展、代理与备份',
                    onTap: () =>
                        Get.toNamed('/setting', preventDuplicates: false),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: MdiIcons.databaseCogOutline,
                    tint: const Color(0xFF5AC8FA),
                    title: 'WebDAV 同步',
                    onTap: () => Get.to(() => const WebDavSettingPage()),
                  ),
                  _buildGroupedRow(
                    glasmio: glasmio,
                    icon: Icons.info_outline_rounded,
                    tint: const Color(0xFF8E8E93),
                    title: '关于 PiliPlus',
                    onTap: () => Get.to(() => const AboutPage()),
                  ),
                ],
              ),

              const ViewSafeArea.bottom(minBottom: 104),
            ],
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
          left: listLeftPad + 16.0,
          right: listRightPad + 16.0,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: widget.showBackBtn
                ? Row(
                    children: [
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
                    ],
                  )
                : ValueListenableBuilder<double>(
                    valueListenable: _compactProgress,
                    builder: (context, progress, _) => GlasmioLargeTitleHeader(
                      title: '我的',
                      compactProgress: progress,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountProfileRow(GlasmioColors glasmio) {
    return Obx(() {
      final userInfo = controller.userInfo.value;
      final bool isLogin = controller.isLogin;
      final int uid = Accounts.main.mid;
      final String subtitle = isLogin
          ? 'UID $uid · 个人主页'
          : '点击登录 B 站账号';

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
          padding: const EdgeInsets.fromLTRB(16.0, 14.0, 14.0, 14.0),
          child: Row(
            children: [
              userInfo.face != null
                  ? NetworkImgLayer(
                      src: userInfo.face,
                      type: .avatar,
                      width: 52,
                      height: 52,
                    )
                  : ClipOval(
                      child: Image.asset(
                        Assets.avatarPlaceHolder,
                        width: 52,
                        height: 52,
                        cacheHeight: 52.cacheSize(context),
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
                              fontSize: 16.5,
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
              const SizedBox(width: 8.0),
              Material(
                color: glasmio.isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.065),
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () =>
                      LoginPageController.switchAccountDialog(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11.0,
                      vertical: 7.0,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3.0,
                      children: [
                        Text(
                          'UID / 切换',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: glasmio.content,
                          ),
                        ),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 15.0,
                          color: glasmio.secondaryContent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildTintedBadge(
    GlasmioColors glasmio, {
    required IconData icon,
    required Color tint,
  }) {
    return Container(
      width: 32.0,
      height: 32.0,
      decoration: ShapeDecoration(
        color: tint.withValues(alpha: glasmio.isDark ? 0.24 : 0.14),
        shape: GlasmioShapes.continuous(9.0),
      ),
      child: Icon(icon, size: 18.0, color: tint),
    );
  }

  Widget _buildGroupedRow({
    required GlasmioColors glasmio,
    required IconData icon,
    required Color tint,
    required String title,
    String? subtitle,
    String? trailingText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
        child: Row(
          children: [
            _buildTintedBadge(glasmio, icon: icon, tint: tint),
            const SizedBox(width: 12.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.w400,
                      color: glasmio.content,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2.0),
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
                ],
              ),
            ),
            if (trailingText != null && trailingText.isNotEmpty) ...[
              const SizedBox(width: 8.0),
              Text(
                trailingText,
                style: TextStyle(
                  fontSize: 13.5,
                  color: glasmio.secondaryContent,
                ),
              ),
            ],
            const SizedBox(width: 4.0),
            Icon(
              Icons.chevron_right_rounded,
              size: 19.0,
              color: glasmio.tertiaryContent,
            ),
          ],
        ),
      ),
    );
  }
}
