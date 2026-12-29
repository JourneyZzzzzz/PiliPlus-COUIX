import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/login.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/about/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/setting_layout.dart';
import 'package:PiliPlus/pages/setting/widgets/multi_select_dialog.dart';
import 'package:PiliPlus/pages/webdav/view.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class _SettingsModel {
  final SettingType type;
  final String? subtitle;
  final IconData icon;
  final Color badgeColor;

  const _SettingsModel({
    required this.type,
    this.subtitle,
    required this.icon,
    required this.badgeColor,
  });
}

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  late SettingType _type = .styleSetting;
  final RxBool _noAccount = Accounts.account.isEmpty.obs;
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0.0);
  late bool _isPortrait;
  late ThemeData theme;

  static const List<_SettingsModel> _experienceItems = [
    _SettingsModel(
      type: .styleSetting,
      subtitle: '主题、首页与动态列数、图片质量、字体、帧率',
      icon: Icons.palette_rounded,
      badgeColor: Color(0xFF34C759),
    ),
    _SettingsModel(
      type: .playSetting,
      subtitle: '倍速、空降助手、画质音质、硬解、手势与画中画',
      icon: Icons.play_circle_filled_rounded,
      badgeColor: Color(0xFFFF9500),
    ),
    _SettingsModel(
      type: .interactionSetting,
      subtitle: '弹幕、评论、动态过滤、快速收藏、AI总结',
      icon: CustomIcons.dm_settings,
      badgeColor: Color(0xFFAF52DE),
    ),
  ];

  static const List<_SettingsModel> _contentSystemItems = [
    _SettingsModel(
      type: .recommendSetting,
      subtitle: '推荐来源、关键词与时长过滤、搜索建议',
      icon: Icons.explore_rounded,
      badgeColor: Color(0xFF5856D6),
    ),
    _SettingsModel(
      type: .privacySetting,
      subtitle: '黑名单、代理、缓存上限、震动反馈、检查更新',
      icon: Icons.shield_rounded,
      badgeColor: Color(0xFF007AFF),
    ),
  ];

  static const _SettingsModel _webdavItem = _SettingsModel(
    type: .webdavSetting,
    subtitle: '设置备份与云端同步',
    icon: MdiIcons.databaseCogOutline,
    badgeColor: Color(0xFF5AC8FA),
  );

  static const _SettingsModel _aboutItem = _SettingsModel(
    type: .about,
    icon: Icons.info_rounded,
    badgeColor: Color(0xFF8E8E93),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
    final Size size = MediaQuery.sizeOf(context);
    _isPortrait = !GlasmioAdaptivePolicy.shouldUseMasterDetail(size);
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;
    final double availW =
        (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
    final double sidebarW =
        GlasmioAdaptivePolicy.masterDetailSidebarWidth(availW);

    final Widget body = ViewSafeArea.horizontal(
      child: SettingLayout(
        left: RepaintBoundary(child: _buildList(totalHeaderHeight)),
        dividerColor: glasmio.separator.withValues(alpha: 0.45),
        right: _isPortrait
            ? null
            : RepaintBoundary(
                child: switch (_type) {
                  .webdavSetting => const WebDavSettingPage(showAppBar: false),
                  .about => const AboutPage(showAppBar: false),
                  _ => CommonSetting(settingType: _type, showAppBar: false),
                },
              ),
      ),
    );

    return SimpleScaffold(
      backgroundColor: glasmio.groupedBackground,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 4.0,
          child: body,
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: viewPad.left + 16.0,
          right: viewPad.right + 16.0,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: _isPortrait
                ? Row(
                    spacing: 10.0,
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
                      Expanded(
                        child: ValueListenableBuilder<double>(
                          valueListenable: _compactProgress,
                          builder: (context, progress, _) =>
                              GlasmioLargeTitleHeader(
                                title: '设置',
                                compactProgress: progress,
                              ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(
                        width: (sidebarW - 16.0).clamp(220.0, 380.0),
                        child: Row(
                          spacing: 10.0,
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
                            Expanded(
                              child: ValueListenableBuilder<double>(
                                valueListenable: _compactProgress,
                                builder: (context, progress, _) =>
                                    GlasmioLargeTitleHeader(
                                      title: '设置',
                                      compactProgress: progress,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20.0),
                      Expanded(
                        child: Text(
                          _type.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20.0,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.2,
                            color: glasmio.content,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _compactProgress.dispose();
    _noAccount.close();
    super.dispose();
  }

  void _toPage(SettingType type) {
    if (_isPortrait) {
      Get.to(
        () => switch (type) {
          .webdavSetting => const WebDavSettingPage(),
          .about => const AboutPage(),
          _ => CommonSetting(settingType: type),
        },
      );
    } else {
      _type = type;
      setState(() {});
    }
  }

  Color? _getTileColor(SettingType type, GlasmioColors glasmio) {
    if (_isPortrait) {
      return null;
    } else {
      return type == _type
          ? glasmio.accent.withValues(alpha: glasmio.isDark ? 0.20 : 0.10)
          : null;
    }
  }

  Widget _buildList(double totalHeaderHeight) {
    final glasmio = GlasmioColors.of(context);
    final titleStyle = theme.textTheme.titleMedium!.copyWith(
      fontWeight: FontWeight.w500,
      color: glasmio.content,
    );
    final subTitleStyle = theme.textTheme.labelMedium!.copyWith(
      color: glasmio.secondaryContent,
    );
    final Widget chevron = Icon(
      Icons.chevron_right_rounded,
      size: 20,
      color: glasmio.tertiaryContent,
    );

    ListTile buildSettingTile(_SettingsModel item) {
      final bool isSelected = !_isPortrait && item.type == _type;
      return ListTile(
        tileColor: _getTileColor(item.type, glasmio),
        onTap: () => _toPage(item.type),
        leading: GlasmioIconBadge(
          icon: item.icon,
          color: item.badgeColor,
        ),
        title: Text(
          item.type.title,
          style: isSelected
              ? titleStyle.copyWith(color: glasmio.accent)
              : titleStyle,
        ),
        subtitle: item.subtitle == null
            ? null
            : Text(item.subtitle!, style: subTitleStyle),
        trailing: _isPortrait ? chevron : null,
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            notification.metrics.axis == Axis.vertical) {
          final double next = (notification.metrics.pixels / 36.0).clamp(
            0.0,
            1.0,
          );
          if ((next - _compactProgress.value).abs() > 0.01) {
            _compactProgress.value = next;
          }
        }
        return false;
      },
      child: CustomScrollView(
        slivers: [
          SliverList.list(
            children: [
              SizedBox(height: totalHeaderHeight + 8),
              _buildSearchItem(glasmio),
              const GlasmioSectionTitle('常规与体验'),
              GlasmioGroupedCard(
                dividerIndent: 58,
                children: _experienceItems.map(buildSettingTile).toList(),
              ),
              const GlasmioSectionTitle('内容与系统'),
              GlasmioGroupedCard(
                dividerIndent: 58,
                children: _contentSystemItems.map(buildSettingTile).toList(),
              ),
              const GlasmioSectionTitle('备份与关于'),
              GlasmioGroupedCard(
                dividerIndent: 58,
                children: [
                  buildSettingTile(_webdavItem),
                  ListTile(
                    onTap: () => LoginPageController.switchAccountDialog(context),
                    leading: const GlasmioIconBadge(
                      icon: Icons.switch_account_rounded,
                      color: Color(0xFF007AFF),
                    ),
                    title: Text('切换账号', style: titleStyle),
                    trailing: _isPortrait ? chevron : null,
                  ),
                  Obx(
                    () => _noAccount.value
                        ? const SizedBox.shrink()
                        : ListTile(
                            leading: GlasmioIconBadge(
                              icon: Icons.logout_rounded,
                              color: glasmio.destructive,
                            ),
                            onTap: () => _logoutDialog(context),
                            title: Text(
                              '退出登录',
                              style: titleStyle.copyWith(
                                color: glasmio.destructive,
                              ),
                            ),
                          ),
                  ),
                  buildSettingTile(_aboutItem),
                ],
              ),
              const SizedBox(height: 18),
            ],
          ),
          const ViewSliverSafeArea.bottom(),
        ],
      ),
    );
  }

  Future<void> _removeAccounts(Set<LoginAccount> accounts) async {
    await Accounts.deleteAll(accounts);
    if (mounted) _noAccount.value = Accounts.account.isEmpty;
  }

  static Future<LoginAccount?> _logoutWrapper(LoginAccount account) async {
    try {
      final res = await LoginHttp.logout(account);
      return res.isSuccess ? account : null;
    } catch (e, s) {
      Utils.reportError(e, s);
      return null;
    }
  }

  Future<void> _logoutDialog(BuildContext context) async {
    final result = await showDialog<Set<LoginAccount>>(
      context: context,
      builder: (context) => MultiSelectDialog<LoginAccount>(
        title: '选择要登出的账号uid',
        initValues: const Iterable.empty(),
        values: {
          for (final i in Accounts.account.values) i: i.mid.toString(),
        },
      ),
    );
    if (!context.mounted || result == null || result.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('提示'),
          content: Text(
            "确认要退出以下账号登录吗\n\n${result.map((i) => i.mid).join('\n')}",
          ),
          actions: [
            TextButton(
              onPressed: Get.back,
              child: Text(
                '点错了',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                _removeAccounts(result);
              },
              child: Text(
                '仅登出',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
            TextButton(
              onPressed: () async {
                SmartDialog.showLoading();
                final res = await Future.wait(result.map(_logoutWrapper));
                SmartDialog.dismiss();
                final logoutAccounts = res.nonNulls.toSet();
                if (logoutAccounts.isEmpty) {
                  SmartDialog.showToast('所选账号均退出登录失败');
                } else {
                  Get.back();
                  _removeAccounts(logoutAccounts);
                  if (logoutAccounts.length != result.length) {
                    result.removeWhere(logoutAccounts.contains);
                    SmartDialog.showToast(
                      '账号 ${result.map((i) => i.mid).join(",")} 退出登录失败',
                    );
                  }
                }
              },
              child: const Text('确认'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchItem(GlasmioColors glasmio) => Padding(
    padding: const EdgeInsets.only(
      left: 16,
      right: 16,
      bottom: 10,
    ),
    child: Material(
      color: glasmio.elevatedBackground,
      shape: StadiumBorder(
        side: BorderSide(
          color: glasmio.isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.6,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Get.toNamed('/settingsSearch'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  size: 18,
                  applyTextScaling: true,
                  Icons.search_rounded,
                  color: glasmio.secondaryContent,
                ),
                const SizedBox(width: 4),
                Text(
                  '搜索设置',
                  style: TextStyle(
                    height: 1,
                    fontSize: 14,
                    color: glasmio.secondaryContent,
                  ),
                  strutStyle: const StrutStyle(height: 1, leading: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
