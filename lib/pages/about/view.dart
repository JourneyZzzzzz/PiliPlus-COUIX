import 'dart:async';
import 'dart:io';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/dialog/export_import.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/cache_manager.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class AboutPage extends StatefulWidget {
  const AboutPage({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final currentVersion =
      '${BuildConfig.versionName}+${BuildConfig.versionCode}';
  RxString cacheSize = ''.obs;

  late int _pressCount = 0;

  @override
  void initState() {
    super.initState();
    getCacheSize();
  }

  @override
  void dispose() {
    cacheSize.close();
    super.dispose();
  }

  void getCacheSize() {
    CacheManager.loadApplicationCache().then((res) {
      if (mounted) {
        cacheSize.value = res.formatSize;
      }
    });
  }

  void _showDialog() => showDialog(
    context: context,
    builder: (context) => AlertDialog(
      constraints: Style.dialogFixedConstraints,
      content: TextField(
        autofocus: true,
        onSubmitted: (value) {
          Get.back();
          if (value.isNotEmpty) {
            PiliScheme.routePushFromUrl(value);
          }
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glasmio = GlasmioColors.of(context);
    const style = TextStyle(fontSize: 15);
    final outline = glasmio.secondaryContent;
    final subTitleStyle = TextStyle(fontSize: 13, color: outline);
    final showAppBar = widget.showAppBar;
    final double topPad =
        MediaQuery.paddingOf(context).top +
        (showAppBar ? kToolbarHeight : 0.0) +
        14.0;
    final Widget chevron = Icon(
      Icons.chevron_right_rounded,
      size: 20,
      color: glasmio.tertiaryContent,
    );

    return SimpleScaffold(
      extendBodyBehindAppBar: showAppBar,
      appBar: showAppBar
          ? AppBar(
              backgroundColor: Colors.transparent,
              title: const Text('关于'),
            )
          : null,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: topPad)),
          ViewSliverSafeArea.bottom(
            left: widget.showAppBar,
            right: widget.showAppBar,
            sliver: SliverList.list(
              children: [
                // Brand header with iOS Liquid Glass PILIPLUS squircle icon
                Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (++_pressCount == 5) {
                          _pressCount = 0;
                          _showDialog();
                        }
                      },
                      onSecondaryTap: PlatformUtils.isDesktop
                          ? _showDialog
                          : null,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(24.0),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: glasmio.accent.withValues(
                                alpha: glasmio.isDark ? 0.28 : 0.24,
                              ),
                              blurRadius: 24.0,
                              offset: const Offset(0.0, 10.0),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          Assets.logo,
                          width: 104,
                          height: 104,
                          excludeFromSemantics: true,
                          cacheWidth: 104.cacheSize(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      Constants.appName,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge!.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: glasmio.content,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 4,
                      children: [
                        Text(
                          'Liquid Glass 液态玻璃风格 B 站第三方客户端',
                          style: TextStyle(fontSize: 13.5, color: outline),
                          semanticsLabel: 'PiliPlus-LiquidGlass 液态玻璃客户端',
                        ),
                        Icon(
                          Icons.accessibility_new,
                          semanticLabel: '无障碍适配',
                          size: 16,
                          color: outline,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),

                const GlasmioSectionTitle('版本与构建'),
                GlasmioGroupedCard(
                  children: [
                    ListTile(
                      onTap: () => Update.checkUpdate(false),
                      onLongPress: () => Utils.copyText(currentVersion),
                      onSecondaryTap: PlatformUtils.isMobile
                          ? null
                          : () => Utils.copyText(currentVersion),
                      title: const Text('当前版本'),
                      leading: Icon(
                        Icons.new_releases_outlined,
                        color: glasmio.accent,
                      ),
                      trailing: Text(
                        currentVersion,
                        style: subTitleStyle,
                      ),
                    ),
                    ListTile(
                      title: const Text('构建信息'),
                      subtitle: Text(
                        'Branch: liquidglass\n'
                        'Build Time: ${DateFormatUtils.format(BuildConfig.buildTime, format: DateFormatUtils.longFormatDs)}\n'
                        'Commit: ${BuildConfig.commitHash}',
                        style: subTitleStyle,
                      ),
                      leading: Icon(
                        Icons.info_outline_rounded,
                        color: glasmio.accent,
                      ),
                      trailing: chevron,
                      onTap: () => PageUtils.launchURL(
                        '${Constants.sourceCodeUrl}/commit/${BuildConfig.commitHash}',
                      ),
                      onLongPress: () => Utils.copyText(BuildConfig.commitHash),
                      onSecondaryTap: PlatformUtils.isMobile
                          ? null
                          : () => Utils.copyText(BuildConfig.commitHash),
                    ),
                  ],
                ),

                const GlasmioSectionTitle('项目信息'),
                GlasmioGroupedCard(
                  children: [
                    ListTile(
                      onTap: () => PageUtils.launchURL(Constants.sourceCodeUrl),
                      leading: Icon(Icons.code_rounded, color: glasmio.accent),
                      title: const Text('项目仓库 (PiliPlus-LiquidGlass)'),
                      subtitle: Text(
                        Constants.sourceCodeUrl,
                        style: subTitleStyle,
                      ),
                      trailing: chevron,
                    ),
                    if (Platform.isAndroid)
                      ListTile(
                        onTap: AndroidHelper.openLinkVerifySettings,
                        leading: Icon(
                          MdiIcons.linkBoxOutline,
                          color: glasmio.accent,
                        ),
                        title: const Text('打开受支持的链接'),
                        trailing: chevron,
                      ),
                    ListTile(
                      onTap: () => PageUtils.launchURL(
                        '${Constants.sourceCodeUrl}/issues',
                      ),
                      leading: Icon(
                        Icons.feedback_outlined,
                        color: glasmio.accent,
                      ),
                      title: const Text('问题反馈'),
                      trailing: chevron,
                    ),
                    ListTile(
                      onTap: () => Get.toNamed('/logs'),
                      onLongPress: LoggerUtils.clearLogs,
                      onSecondaryTap: PlatformUtils.isMobile
                          ? null
                          : LoggerUtils.clearLogs,
                      leading: Icon(
                        Icons.bug_report_outlined,
                        color: glasmio.accent,
                      ),
                      title: const Text('错误日志'),
                      subtitle: Text('长按清除日志', style: subTitleStyle),
                      trailing: chevron,
                    ),
                  ],
                ),

                const GlasmioSectionTitle('数据与维护'),
                GlasmioGroupedCard(
                  children: [
                    ListTile(
                      onTap: () {
                        if (cacheSize.value.isNotEmpty) {
                          showConfirmDialog(
                            context: context,
                            title: const Text('提示'),
                            content: const Text('该操作将清除图片及网络请求缓存数据，确认清除？'),
                            onConfirm: () async {
                              SmartDialog.showLoading(msg: '正在清除...');
                              try {
                                await CacheManager.clearLibraryCache();
                                SmartDialog.showToast('清除成功');
                              } catch (err) {
                                SmartDialog.showToast(err.toString());
                              } finally {
                                SmartDialog.dismiss();
                              }
                              getCacheSize();
                            },
                          );
                        }
                      },
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: glasmio.accent,
                      ),
                      title: const Text('清除缓存'),
                      subtitle: Obx(
                        () => Text(
                          '图片及网络缓存 ${cacheSize.value}',
                          style: subTitleStyle,
                        ),
                      ),
                    ),
                    ListTile(
                      title: const Text('导入/导出登录信息'),
                      leading: Icon(
                        Icons.import_export_outlined,
                        color: glasmio.accent,
                      ),
                      trailing: chevron,
                      onTap: () => showImportExportDialog<Map<String, dynamic>>(
                        context,
                        title: '登录信息',
                        localFileName: () => 'account',
                        onExport: () => Utils.jsonEncoder.convert(
                          Accounts.account.toMap(),
                        ),
                        onImport: Accounts.importJsonAccount,
                      ),
                    ),
                    ListTile(
                      title: const Text('导入/导出设置'),
                      dense: false,
                      leading: Icon(
                        Icons.import_export_outlined,
                        color: glasmio.accent,
                      ),
                      trailing: chevron,
                      onTap: () => showImportExportDialog<Map<String, dynamic>>(
                        context,
                        title: '设置',
                        localFileName: () =>
                            'setting_${DeviceUtils.platformName}',
                        onExport: GStorage.exportAllSettings,
                        onImport: GStorage.importAllJsonSettings,
                      ),
                    ),
                    ListTile(
                      title: const Text('导入/导出所有数据'),
                      dense: false,
                      leading: Icon(
                        Icons.archive_outlined,
                        color: glasmio.accent,
                      ),
                      trailing: chevron,
                      onTap: () => showDataImportExportDialog(context),
                    ),
                    ListTile(
                      title: Text(
                        '重置所有设置',
                        style: TextStyle(color: glasmio.destructive),
                      ),
                      leading: Icon(
                        Icons.settings_backup_restore_outlined,
                        color: glasmio.destructive,
                      ),
                      onTap: () => showDialog(
                        context: context,
                        builder: (context) {
                          return SimpleDialog(
                            clipBehavior: Clip.hardEdge,
                            title: const Text('是否重置所有设置？'),
                            children: [
                              DialogOption(
                                onPressed: () async {
                                  Get.back();
                                  await Future.wait([
                                    GStorage.setting.clear(),
                                    GStorage.video.clear(),
                                  ]);
                                  SmartDialog.showToast('重置成功');
                                },
                                child: const Text('重置可导出的设置', style: style),
                              ),
                              DialogOption(
                                onPressed: () async {
                                  Get.back();
                                  await GStorage.clear();
                                  SmartDialog.showToast('重置成功');
                                },
                                child: const Text(
                                  '重置所有数据（含登录信息）',
                                  style: style,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
