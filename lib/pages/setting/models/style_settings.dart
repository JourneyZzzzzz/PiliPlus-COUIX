import 'dart:io';

import 'package:PiliPlus/common/widgets/scale_app.dart';
import 'package:PiliPlus/common/widgets/stateful_builder.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/dynamic/dynamic_badge_mode.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/common/fold_inner_watch_style.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/models/common/theme/theme_type.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/slider_dialog.dart';
import 'package:PiliPlus/utils/extension/file_ext.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/foldable_utils.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide StatefulBuilder;
import 'package:path/path.dart' as path;

List<SettingsModel> get styleSettings => [
  if (PlatformUtils.isDesktop) ...[
    const SwitchModel(
      title: '显示窗口标题栏',
      leading: Icon(Icons.window),
      setKey: SettingBoxKey.showWindowTitleBar,
      defaultVal: true,
      needReboot: true,
    ),
    const SwitchModel(
      title: '显示托盘图标',
      leading: Icon(Icons.donut_large_rounded),
      setKey: SettingBoxKey.showTrayIcon,
      defaultVal: true,
      needReboot: true,
    ),
    const SwitchModel(
      title: '首页显示刷新按钮',
      leading: Icon(Icons.refresh),
      setKey: SettingBoxKey.showRefreshFAB,
      defaultVal: true,
      needReboot: true,
    ),
  ],
  if (Platform.isLinux) _useSSDModel(),
  PopupModel(
    leading: const Icon(Icons.flashlight_on_outlined),
    title: '主题模式',
    value: () => Pref.themeType,
    items: ThemeType.values,
    onSelected: _setThemeType,
  ),
  SwitchModel(
    leading: const Icon(Icons.invert_colors),
    title: '纯黑主题',
    setKey: SettingBoxKey.isPureBlackTheme,
    defaultVal: false,
    onChanged: (value) {
      if (ThemeUtils.isDarkMode || Pref.darkVideoPage) {
        Get.updateMyAppTheme();
      }
    },
  ),
  NormalModel(
    leading: const Icon(Icons.grid_view_outlined),
    title: '首页推荐列数',
    getSubtitle: () {
      final Size size = MediaQuery.sizeOf(Get.context!);
      final GlasmioDeviceForm form = GlasmioAdaptivePolicy.deviceForm(size);
      final int pref = GlobalData().homeFeedColumns.value;
      final int active = GlasmioAdaptivePolicy.feedGridColumns(
        size,
        screenSize: size,
        preferredColumns: pref,
      );
      final String modeLabel = pref == 0 ? '自动（$active列）' : '$active列';
      final String hwTag = GlasmioAdaptivePolicy.hardwareTelemetryTag(size);
      final String hwSuffix = hwTag.isNotEmpty ? ' · $hwTag' : '';
      return '当前：$modeLabel · 已识别${form.label}（${size.width.round()}×${size.height.round()}dp$hwSuffix）';
    },
    onTap: _showHomeFeedColumnsDialog,
  ),
  NormalModel(
    leading: const Icon(Icons.view_column_outlined),
    title: '动态页列数',
    getSubtitle: () {
      final Size size = MediaQuery.sizeOf(Get.context!);
      final GlasmioDeviceForm form = GlasmioAdaptivePolicy.deviceForm(size);
      final int pref = GlobalData().dynamicsColumns.value;
      final int active = GlasmioAdaptivePolicy.dynamicWaterfallColumns(
        size,
        screenSize: size,
        preferredColumns: pref,
      );
      final String modeLabel = pref == 0 ? '自动（$active列）' : '$active列';
      final String hwTag = GlasmioAdaptivePolicy.hardwareTelemetryTag(size);
      final String hwSuffix = hwTag.isNotEmpty ? ' · $hwTag' : '';
      return '当前：$modeLabel · ${form.label}（${size.width.round()}dp$hwSuffix，折叠屏/平板可选 2/3 列）';
    },
    onTap: _showDynamicsColumnsDialog,
  ),
  if (Platform.isAndroid) ...[
    SwitchModel(
      title: '折叠屏适配（小米 18 Fold）',
      subtitle: '自动识别内外屏与半折态，内屏自动切换并行双栏或影院模式',
      leading: const Icon(Icons.devices),
      setKey: SettingBoxKey.foldAutoAdaptation,
      defaultVal: true,
      onChanged: (_) => FoldableUtils.notifyPrefsChanged(),
    ),
    SwitchModel(
      title: '半折悬停观影',
      subtitle: '半折横屏时上半屏播放视频、下半屏看简介评论；书本态左右避让折痕',
      leading: const Icon(Icons.chrome_reader_mode_outlined),
      setKey: SettingBoxKey.foldEnableHoverMode,
      defaultVal: true,
      onChanged: (_) => FoldableUtils.notifyPrefsChanged(),
    ),
    SwitchModel(
      title: '悬停上半屏画面铺满',
      subtitle: '半折悬停时视频裁切铺满上半屏，也可在悬停栏一键切换',
      leading: const Icon(Icons.fit_screen_outlined),
      setKey: SettingBoxKey.foldHoverFillTop,
      defaultVal: false,
      onChanged: (_) => FoldableUtils.notifyPrefsChanged(),
    ),
    PopupModel<FoldInnerWatchStyle>(
      title: '内屏横屏打开视频模式',
      leading: const Icon(Icons.fullscreen_outlined),
      value: () => Pref.foldInnerWatchStyle,
      items: FoldInnerWatchStyle.values,
      onSelected: (value, setState) {
        GStorage.setting
            .put(SettingBoxKey.foldInnerWatchStyle, value.index)
            .whenComplete(() {
              FoldableUtils.notifyPrefsChanged();
              setState();
            });
      },
    ),
    SwitchModel(
      title: '外屏浏览锁定竖屏',
      subtitle: '折叠到外屏浏览列表时保持竖屏，视频全屏仍可自由横屏',
      leading: const Icon(Icons.stay_current_landscape_outlined),
      setKey: SettingBoxKey.foldOuterLockPortrait,
      defaultVal: true,
      onChanged: (_) => FoldableUtils.notifyPrefsChanged(),
    ),
    NormalModel(
      title: '折叠屏分屏推荐列数',
      leading: const Icon(Icons.grid_view_rounded),
      getSubtitle: () =>
          '外屏:${_foldColsLabel(Pref.foldColsOuter)}  内屏竖:${_foldColsLabel(Pref.foldColsInnerPortrait)}  内屏横:${_foldColsLabel(Pref.foldColsInnerLandscape)}',
      onTap: _showFoldColumnsDialog,
    ),
    SwitchModel(
      title: '折叠屏动态刷新率（LTPO/ARR）',
      subtitle: '按视频帧率同步物理屏幕刷新率（兼容小米 18 Fold 120Hz/60Hz 切换）',
      leading: const Icon(Icons.speed_outlined),
      setKey: SettingBoxKey.foldDynamicRefreshRate,
      defaultVal: false,
      onChanged: (_) => FoldableUtils.notifyPrefsChanged(),
    ),
  ],
  PopupModel(
    title: '动态页UP主显示位置',
    leading: const Icon(Icons.person_outlined),
    value: () => Pref.upPanelPosition,
    items: UpPanelPosition.values,
    onSelected: (value, setState) {
      GStorage.setting
          .put(SettingBoxKey.upPanelPosition, value.index)
          .whenComplete(setState);
      SmartDialog.showToast('重启生效');
    },
  ),
  NormalModel(
    onTap: (context, setState) => _showQualityDialog(
      context: context,
      title: const Text('图片质量'),
      initValue: Pref.picQuality,
      onChanged: (picQuality) async {
        GlobalData().imgQuality = picQuality;
        await GStorage.setting.put(SettingBoxKey.defaultPicQa, picQuality);
        setState();
      },
    ),
    title: '图片质量',
    subtitle: '选择合适的图片清晰度，上限100%',
    leading: const Icon(Icons.image_outlined),
    getTrailing: (theme) => Text(
      '${Pref.picQuality}%',
      style: theme.textTheme.titleSmall,
    ),
  ),
  NormalModel(
    onTap: (context, setState) => _showQualityDialog(
      context: context,
      title: const Text('查看大图质量'),
      initValue: Pref.previewQ,
      onChanged: (picQuality) async {
        await GStorage.setting.put(SettingBoxKey.previewQuality, picQuality);
        setState();
      },
    ),
    title: '查看大图质量',
    subtitle: '选择合适的图片清晰度，上限100%',
    leading: const Icon(Icons.image_outlined),
    getTrailing: (theme) => Text(
      '${Pref.previewQ}%',
      style: theme.textTheme.titleSmall,
    ),
  ),
  NormalModel(
    title: 'App字体设置',
    subtitle: '点击设置',
    leading: const Icon(Icons.text_fields),
    onTap: (context, setState) => Get.toNamed('/fontSetting'),
  ),
  NormalModel(
    title: '界面缩放',
    getSubtitle: () => '当前缩放比例：${Pref.uiScale.toStringAsFixed(2)}',
    leading: const Icon(Icons.zoom_in_outlined),
    onTap: _showUiScaleDialog,
  ),
  if (Platform.isAndroid)
    NormalModel(
      onTap: (context, setState) => Get.toNamed('/displayModeSetting'),
      title: '屏幕帧率',
      leading: const Icon(Icons.autofps_select_outlined),
    ),
  NormalModel(
    onTap: (context, setState) => Get.toNamed(
      '/barSetting',
      arguments: {
        'key': SettingBoxKey.tabBarSort,
        'defaultBars': HomeTabType.values
            .where((t) => t != HomeTabType.bangumi && t != HomeTabType.rank)
            .toList(),
        'title': '首页标签页',
      },
    ),
    title: '首页标签页',
    subtitle: '调整首页标签页显示与顺序',
    leading: const Icon(Icons.toc_outlined),
  ),
  PopupModel(
    leading: const Icon(Icons.home_outlined),
    title: '默认启动页',
    value: () => Pref.defaultHomePage,
    items: NavigationBarType.values,
    onSelected: (value, setState) {
      GStorage.setting
          .put(SettingBoxKey.defaultHomePage, value.index)
          .whenComplete(setState);
      SmartDialog.showToast('重启生效');
    },
  ),
  PopupModel(
    title: '动态未读标记',
    leading: const Icon(Icons.motion_photos_on_outlined),
    value: () => Pref.dynamicBadgeType,
    items: DynamicBadgeMode.values,
    onSelected: _setDynBadge,
  ),
  PopupModel(
    title: '消息未读标记',
    leading: const Icon(MdiIcons.bellBadgeOutline),
    value: () => Pref.msgBadgeMode,
    items: DynamicBadgeMode.values,
    onSelected: _setMsgBadge,
  ),
];

void _showQualityDialog({
  required BuildContext context,
  required Widget title,
  required int initValue,
  required ValueChanged<int> onChanged,
}) {
  showDialog<double>(
    context: context,
    builder: (context) => SliderDialog(
      value: initValue.toDouble(),
      title: title,
      min: 10,
      max: 100,
      divisions: 9,
      suffix: '%',
      precise: 0,
    ),
  ).then((result) {
    if (result != null) {
      SmartDialog.showToast('设置成功');
      onChanged(result.toInt());
    }
  });
}

void _showUiScaleDialog(
  BuildContext context,
  VoidCallback setState,
) {
  const minUiScale = 0.5;
  const maxUiScale = 2.0;

  double uiScale = Pref.uiScale;
  final textController = TextEditingController(
    text: uiScale.toStringAsFixed(2),
  );

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('界面缩放'),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      content: StatefulBuilder(
        onDispose: textController.dispose,
        builder: (context, setDialogState) => Column(
          spacing: 20,
          mainAxisSize: MainAxisSize.min,
          children: [
            Slider(
              padding: .zero,
              value: uiScale,
              min: minUiScale,
              max: maxUiScale,
              secondaryTrackValue: 1.0,
              divisions: ((maxUiScale - minUiScale) * 20).toInt(),
              label: textController.text,
              onChanged: (value) => setDialogState(() {
                uiScale = value.toPrecision(2);
                textController.text = uiScale.toStringAsFixed(2);
              }),
            ),
            TextFormField(
              controller: textController,
              keyboardType: const .numberWithOptions(decimal: true),
              inputFormatters: [
                LengthLimitingTextInputFormatter(4),
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]+')),
              ],
              decoration: const InputDecoration(
                labelText: '缩放比例',
                hintText: '0.50 - 2.00',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                final parsed = double.tryParse(value);
                if (parsed != null &&
                    parsed >= minUiScale &&
                    parsed <= maxUiScale) {
                  setDialogState(() {
                    uiScale = parsed;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            GStorage.setting.delete(SettingBoxKey.uiScale).whenComplete(() {
              setState();
              Get.appUpdate();
              ScaledWidgetsFlutterBinding.instance.scaleFactor = 1.0;
            });
          },
          child: const Text('重置'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            '取消',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            GStorage.setting.put(SettingBoxKey.uiScale, uiScale).whenComplete(
              () {
                setState();
                Get.appUpdate();
                ScaledWidgetsFlutterBinding.instance.scaleFactor = uiScale;
              },
            );
          },
          child: const Text('确定'),
        ),
      ],
    ),
  );
}

Future<void> _showHomeFeedColumnsDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final Size size = MediaQuery.sizeOf(context);
  final GlasmioDeviceForm form = GlasmioAdaptivePolicy.deviceForm(size);
  final List<int> choices = GlasmioAdaptivePolicy.homeFeedColumnChoices(size);
  final int autoCols = GlasmioAdaptivePolicy.feedGridColumns(
    size,
    screenSize: size,
    preferredColumns: 0,
  );
  final String autoDesc = switch (form) {
    GlasmioDeviceForm.foldable => '自动（按 dp 宽度，当前 $autoCols 列 · 折叠屏 3/4 列）',
    GlasmioDeviceForm.tablet => '自动（按 dp 宽度，当前 $autoCols 列 · 平板 3/4/5 列）',
    GlasmioDeviceForm.phone => '自动（按 dp 宽度，当前 $autoCols 列 · 宽屏生效）',
  };
  final int current = GlobalData().homeFeedColumns.value;
  final res = await showDialog<int>(
    context: context,
    builder: (context) => SelectDialog<int>(
      title: '首页推荐列数（${form.label} ${size.width.round()}dp）',
      value: current == 0 || choices.contains(current) ? current : 0,
      values: <(int, String)>[
        (0, autoDesc),
        for (final c in choices) (c, '$c 列'),
      ],
    ),
  );
  if (res != null) {
    GlobalData().homeFeedColumns.value = res;
    await GStorage.setting.put(SettingBoxKey.homeFeedColumns, res);
    SmartDialog.showToast(res == 0 ? '已切换为自动列数' : '已设为首页 $res 列');
    setState();
  }
}

Future<void> _showDynamicsColumnsDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final Size size = MediaQuery.sizeOf(context);
  final GlasmioDeviceForm form = GlasmioAdaptivePolicy.deviceForm(size);
  final List<int> choices = GlasmioAdaptivePolicy.dynamicsColumnChoices(size);
  final int autoCols = GlasmioAdaptivePolicy.dynamicWaterfallColumns(
    size,
    screenSize: size,
    preferredColumns: 0,
  );
  final int current = GlobalData().dynamicsColumns.value;
  final res = await showDialog<int>(
    context: context,
    builder: (context) => SelectDialog<int>(
      title: '动态页列数（${form.label} ${size.width.round()}dp）',
      value: current == 0 || choices.contains(current) ? current : 0,
      values: <(int, String)>[
        (0, '自动（按 dp 宽度，当前 $autoCols 列 · 2/3 列）'),
        for (final c in choices) (c, '$c 列'),
      ],
    ),
  );
  if (res != null) {
    GlobalData().dynamicsColumns.value = res;
    await GStorage.setting.put(SettingBoxKey.dynamicsColumns, res);
    SmartDialog.showToast(res == 0 ? '已切换为自动列数' : '已设为动态页 $res 列');
    setState();
  }
}

void _setDynBadge(DynamicBadgeMode value, VoidCallback setState) {
  final mainController = Get.find<MainController>()..dynamicBadgeMode = value;
  if (value != DynamicBadgeMode.hidden) mainController.getUnreadDynamic();
  GStorage.setting
      .put(SettingBoxKey.dynamicBadgeMode, value.index)
      .whenComplete(setState);
}

void _setMsgBadge(DynamicBadgeMode value, VoidCallback setState) {
  final mainController = Get.find<MainController>()..msgBadgeMode = value;
  if (value != DynamicBadgeMode.hidden) {
    mainController.queryUnreadMsg(true);
  } else {
    mainController.clearUnreadMsg();
  }
  GStorage.setting
      .put(SettingBoxKey.msgBadgeMode, value.index)
      .whenComplete(setState);
}

void _setThemeType(ThemeType value, VoidCallback setState) {
  try {
    Get.find<MineController>().themeType.value = value;
  } catch (_) {}
  GStorage.setting.put(SettingBoxKey.themeMode, value.index);
  Get.changeThemeMode(ThemeUtils.themeMode = value.toThemeMode);
  setState();
}

NormalModel _useSSDModel() {
  final file = File(path.join(appSupportDirPath, 'use_ssd'));
  void onChanged(BuildContext context, VoidCallback setState) {
    (file.existsSync() ? file.tryDel() : file.create()).whenComplete(setState);
  }

  return NormalModel(
    title: '使用SSD（Server-Side Decoration）',
    leading: const Icon(Icons.web_asset),
    onTap: onChanged,
    getTrailing: (theme) => Builder(
      builder: (context) => GlasmioSwitch(
        value: file.existsSync(),
        onChanged: (_) =>
            onChanged(context, (context as Element).markNeedsBuild),
      ),
    ),
  );
}

String _foldColsLabel(int cols) => cols <= 0 ? '自动' : '$cols列';

Future<void> _showFoldColumnsDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final slot = await showDialog<FoldableSlot>(
    context: context,
    builder: (context) => SelectDialog<FoldableSlot>(
      title: '选择要配置的屏幕形态',
      values: [
        (
          FoldableSlot.outerPortrait,
          '外屏（当前：${_foldColsLabel(Pref.foldColsOuter)}）',
        ),
        (
          FoldableSlot.innerPortrait,
          '内屏竖屏（当前：${_foldColsLabel(Pref.foldColsInnerPortrait)}）',
        ),
        (
          FoldableSlot.innerLandscape,
          '内屏横屏（当前：${_foldColsLabel(Pref.foldColsInnerLandscape)}）',
        ),
      ],
    ),
  );
  if (slot == null || !context.mounted) return;

  final int current = switch (slot) {
    FoldableSlot.innerLandscape => Pref.foldColsInnerLandscape,
    FoldableSlot.innerPortrait => Pref.foldColsInnerPortrait,
    FoldableSlot.outerPortrait || FoldableSlot.outerLandscape =>
      Pref.foldColsOuter,
  };

  final cols = await showDialog<int>(
    context: context,
    builder: (context) => SelectDialog<int>(
      title: '${slot.label} 推荐列数',
      value: current,
      values: const [
        (0, '自动（跟随自适应列数）'),
        (2, '2 列'),
        (3, '3 列'),
        (4, '4 列'),
      ],
    ),
  );
  if (cols != null) {
    await FoldableUtils.setColumnsForSlot(slot, cols);
    SmartDialog.showToast('已设置${slot.label}为${_foldColsLabel(cols)}');
    setState();
  }
}
