import 'dart:convert' show utf8;
import 'dart:io' show Platform;
import 'dart:typed_data' show Uint8List;

import 'package:PiliPlus/common/widgets/button/icon_button.dart';
import 'package:PiliPlus/common/widgets/dialog/report.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/common/widgets/marquee.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/danmaku.dart';
import 'package:PiliPlus/http/danmaku_block.dart';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/super_resolution_type.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/common/video/cdn_type.dart';
import 'package:PiliPlus/models/common/video/video_decode_type.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/setting/models/play_settings.dart'
    show showPlayerVolumeDialog;
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/local/controller.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/action_item.dart';
import 'package:PiliPlus/pages/video/widgets/header_layout.dart';
import 'package:PiliPlus/pages/video/widgets/header_mixin.dart';
import 'package:PiliPlus/pages/video/widgets/time_battery_mixin.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/services/shutdown_timer_service.dart'
    show shutdownTimerService, ShutdownPanel;
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/android_helper.dart';
import 'package:PiliPlus/utils/connectivity_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/ios/pip_helper.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/storage_utils.dart';
import 'package:PiliPlus/utils/subtitle_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:collection/collection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide showBottomSheet;
import 'package:media_kit/media_kit.dart' show NativePlayer;

class HeaderControl extends StatefulWidget {
  const HeaderControl({
    required this.controller,
    required this.videoDetailCtr,
    required this.heroTag,
    this.showBackButton = false,
    super.key,
  });

  final PlPlayerController controller;
  final VideoDetailController videoDetailCtr;
  final String heroTag;
  final bool showBackButton;

  @override
  State<HeaderControl> createState() => HeaderControlState();

  static Future<bool> likeDanmaku(VideoDanmaku extra, int cid) async {
    if (!Accounts.main.isLogin) {
      SmartDialog.showToast('请先登录');
      return false;
    }
    final isLike = !extra.isLike;
    final res = await DanmakuHttp.danmakuLike(
      isLike: isLike,
      cid: cid,
      id: extra.id,
    );
    if (res.isSuccess) {
      extra.isLike = isLike;
      if (isLike) {
        extra.like++;
      } else {
        extra.like--;
      }
      SmartDialog.showToast('${isLike ? '' : '取消'}点赞成功');
      return true;
    } else {
      res.toast();
      if (res case Error(:final code)) {
        if (code == 65006) {
          extra.isLike = true;
          return true;
        }
        if (code == 65004) {
          extra.isLike = false;
          return true;
        }
      }
      return false;
    }
  }

  static Future<bool> deleteDanmaku(int id, int cid) async {
    final res = await DanmakuHttp.danmakuRecall(
      cid: cid,
      id: id,
    );
    if (res.isSuccess) {
      SmartDialog.showToast('删除成功');
      return true;
    } else {
      res.toast();
      return false;
    }
  }

  static Future<void> reportDanmaku(
    BuildContext context, {
    required VideoDanmaku extra,
    required PlPlayerController ctr,
  }) {
    if (Accounts.main.isLogin) {
      return autoWrapReportDialog(
        context,
        mid: () => int.parse(extra.mid),
        ReportOptions.danmakuReport,
        withContent: ReportOptions.danmakuReportCheck,
        contentRequired: ReportOptions.danmakuReportCheck,
        (reasonType, reasonDesc, banUid) {
          if (banUid) {
            final filter = ctr.filters;
            if (filter.dmUid.add(extra.mid)) {
              filter.count++;
              GStorage.localCache.put(LocalCacheKey.danmakuFilterRules, filter);
            }
            DanmakuFilterHttp.danmakuFilterAdd(filter: extra.mid, type: 2);
          }
          return DanmakuHttp.danmakuReport(
            reason: reasonType,
            cid: ctr.cid!,
            id: extra.id,
            content: reasonDesc,
          );
        },
      );
    } else {
      return SmartDialog.showToast('请先登录');
    }
  }

  static Future<void> reportLiveDanmaku(
    BuildContext context, {
    required int roomId,
    required String msg,
    required LiveDanmaku extra,
  }) {
    if (Accounts.main.isLogin) {
      return autoWrapReportDialog(
        context,
        ReportOptions.liveDanmakuReport,
        withContent: ReportOptions.liveDanmakuReportCheck,
        contentRequired: ReportOptions.liveDanmakuReportCheck,
        (reasonType, reasonDesc, banUid) {
          // if (banUid) {
          //   final filter = ctr.filters;
          //   if (filter.dmUid.add(extra.mid)) {
          //     filter.count++;
          //     GStorage.localCache.put(
          //       LocalCacheKey.danmakuFilterRules,
          //       filter,
          //     );
          //   }
          //   DanmakuFilterHttp.danmakuFilterAdd(
          //     filter: extra.mid,
          //     type: 2,
          //   );
          // }
          return LiveHttp.liveDmReport(
            roomId: roomId,
            mid: extra.mid,
            msg: msg,
            reason: ReportOptions.liveDanmakuReport['']![reasonType]!,
            reasonId: reasonType,
            dmType: extra.dmType,
            idStr: extra.id,
            ts: extra.ts,
            sign: extra.ct,
          );
        },
      );
    } else {
      return SmartDialog.showToast('请先登录');
    }
  }
}

class HeaderControlState extends State<HeaderControl>
    with HeaderMixin, TimeBatteryMixin, ToolbarAnimMixin {
  @override
  late final plPlayerController = widget.controller;
  late final videoDetailCtr = widget.videoDetailCtr;
  @override
  AnimationController get toolbarAnimCtr => videoDetailCtr.toolbarAnimCtr;
  late final CommonIntroController introController;

  late final videoInfo = videoDetailCtr.data;
  static const subTitleStyle = TextStyle(fontSize: 12);
  static const titleStyle = TextStyle(fontSize: 14);

  @override
  late bool isPortrait;
  @override
  late final horizontalScreen = videoDetailCtr.horizontalScreen;

  late final setting = GStorage.setting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    isPortrait = MediaQuery.isPortraitOf(context);
  }

  @override
  void initState() {
    super.initState();
    videoDetailCtr.onShowSettingSheet = showSettingSheet;
    final heroTag = widget.heroTag;
    if (isFileSource) {
      introController = Get.find<LocalIntroController>(tag: heroTag);
    } else if (videoDetailCtr.isUgc) {
      introController = Get.find<UgcIntroController>(tag: heroTag);
    } else {
      introController = Get.find<PgcIntroController>(tag: heroTag);
    }
  }

  /// Glasmio 枚举选择面板（用于超分辨率、播放顺序等）
  void _showGlasmioEnumSheet<T>({
    required String title,
    required List<T> values,
    required T current,
    required String Function(T) labelOf,
    required ValueChanged<T> onSelected,
  }) {
    showBottomSheet_(
      (context, setState) {
        final glasmio = GlasmioColors.of(context);
        final bool dark =
            !MediaQuery.isPortraitOf(context) || glasmio.isDark;
        final Color groupBg = dark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.72);
        final Color sepColor = dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.07);
        final Color textColor =
            dark ? const Color(0xF5FFFFFF) : const Color(0xF014151A);
        return GlasmioPlayerSheetContainer(
          title: title,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: groupBg,
                  shape: GlasmioShapes.continuous(18.0),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < values.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 0.5,
                          thickness: 0.5,
                          indent: 16,
                          endIndent: 16,
                          color: sepColor,
                        ),
                      InkWell(
                        onTap: () {
                          onSelected(values[i]);
                          Get.back();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  labelOf(values[i]),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: values[i] == current
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: values[i] == current
                                        ? glasmio.accent
                                        : textColor,
                                  ),
                                ),
                              ),
                              if (values[i] == current)
                                Icon(
                                  Icons.check_rounded,
                                  size: 19,
                                  color: glasmio.accent,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 设置面板（iOS 27 / Glasmio 分组液态玻璃面板）
  void showSettingSheet() {
    showBottomSheet_(
      (context, setState) {
        final glasmio = GlasmioColors.of(context);
        final bool dark =
            !MediaQuery.isPortraitOf(context) || glasmio.isDark;
        final Color groupBg = dark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.72);
        final Color tileBg = dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.76);
        final Color sepColor = dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06);
        final Color primaryText =
            dark ? const Color(0xF5FFFFFF) : const Color(0xF014151A);
        final Color secondaryText =
            dark ? const Color(0x99FFFFFF) : const Color(0x8A14151A);
        final Color chevronColor =
            dark ? const Color(0x5CFFFFFF) : const Color(0x4714151A);

        Widget buildQuickTile({
          required IconData icon,
          required String label,
          String? badge,
          required VoidCallback onTap,
        }) {
          return Material(
            color: tileBg,
            shape: GlasmioShapes.continuous(16.0),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 78,
                height: 70,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 21, color: primaryText),
                    const SizedBox(height: 6),
                    Text(
                      badge ?? label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: badge != null ? glasmio.accent : primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        Widget buildTogglePill({
          required IconData icon,
          required String label,
          required bool active,
          required VoidCallback onTap,
        }) {
          return Material(
            color: active ? glasmio.accent : tileBg,
            shape: GlasmioShapes.continuous(14.0),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 16.5,
                      color: active ? Colors.white : primaryText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        Widget buildRow({
          required IconData icon,
          required Color iconBg,
          required String title,
          String? value,
          bool destructive = false,
          bool showChevron = true,
          required VoidCallback onTap,
        }) {
          return InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: ShapeDecoration(
                      color: iconBg.withValues(alpha: dark ? 0.24 : 0.14),
                      shape: GlasmioShapes.continuous(8.0),
                    ),
                    child: Icon(icon, size: 16, color: iconBg),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: destructive
                            ? const Color(0xFFFF3B30)
                            : primaryText,
                      ),
                    ),
                  ),
                  if (value != null && value.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 148),
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: secondaryText,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (showChevron) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: chevronColor,
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        Widget buildSection(String header, List<Widget> rows) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                child: Text(
                  header,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: secondaryText,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: groupBg,
                  shape: GlasmioShapes.continuous(18.0),
                ),
                child: ClipPath(
                  clipper: ShapeBorderClipper(
                    shape: GlasmioShapes.continuous(18.0),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < rows.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 0.5,
                            thickness: 0.5,
                            indent: 54,
                            endIndent: 14,
                            color: sepColor,
                          ),
                        rows[i],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        final List<Widget> quickTiles = [
          buildQuickTile(
            icon: Icons.watch_later_outlined,
            label: '稍后再看',
            onTap: () {
              Get.back();
              introController.viewLater();
            },
          ),
          if (!isFileSource)
            buildQuickTile(
              icon: MdiIcons.folderDownloadOutline,
              label: '离线缓存',
              onTap: () {
                Get.back();
                videoDetailCtr.onDownload(this.context);
              },
            ),
          if (widget.videoDetailCtr.cover.value.isNotEmpty)
            buildQuickTile(
              icon: Icons.image_outlined,
              label: '保存封面',
              onTap: () {
                Get.back();
                ImageUtils.downloadImg([widget.videoDetailCtr.cover.value]);
              },
            ),
          if (shutdownTimerService.isActive)
            ShutdownPanel(
              buildCountdownText: (text) => buildQuickTile(
                icon: Icons.hourglass_top_rounded,
                label: '定时关闭',
                badge: text ?? '已结束',
                onTap: () {
                  Get.back();
                  shutdownTimerService.showScheduleExitDialog(this.context);
                },
              ),
              builder: (context, countdown, onCountdown, setState) => countdown,
            )
          else
            buildQuickTile(
              icon: Icons.hourglass_top_outlined,
              label: '定时关闭',
              onTap: () {
                Get.back();
                shutdownTimerService.showScheduleExitDialog(this.context);
              },
            ),
          if (videoDetailCtr.epId == null)
            buildQuickTile(
              icon: Icons.note_alt_outlined,
              label: '查看笔记',
              onTap: () {
                Get.back();
                videoDetailCtr.showNoteList(context);
              },
            ),
          if (!isFileSource)
            buildQuickTile(
              icon: Icons.refresh_rounded,
              label: '重载视频',
              onTap: () {
                Get.back();
                videoDetailCtr.queryVideoUrl(fromReset: true);
              },
            ),
        ];

        final List<Widget> videoRows = [
          if (!isFileSource) ...[
            buildRow(
              icon: Icons.high_quality_rounded,
              iconBg: const Color(0xFF007AFF),
              title: '选择画质',
              value: videoDetailCtr.currentVideoQa.value?.desc ?? '',
              onTap: () {
                Get.back();
                showSetVideoQa();
              },
            ),
            if (videoDetailCtr.currentAudioQa != null)
              buildRow(
                icon: Icons.graphic_eq_rounded,
                iconBg: const Color(0xFF5856D6),
                title: '选择音质',
                value: videoDetailCtr.currentAudioQa!.desc,
                onTap: () {
                  Get.back();
                  showSetAudioQa();
                },
              ),
            buildRow(
              icon: Icons.memory_rounded,
              iconBg: const Color(0xFF34C759),
              title: '解码格式',
              value: videoDetailCtr.currentDecodeFormats.description,
              onTap: () {
                Get.back();
                showSetDecodeFormats();
              },
            ),
          ],
          buildRow(
            icon: Icons.auto_awesome_rounded,
            iconBg: const Color(0xFFFF2D55),
            title: '超分辨率',
            value: plPlayerController.superResolutionType.value.label,
            onTap: () {
              Get.back();
              _showGlasmioEnumSheet<SuperResolutionType>(
                title: '超分辨率',
                values: SuperResolutionType.values,
                current: plPlayerController.superResolutionType.value,
                labelOf: (v) => v.label,
                onSelected: (v) {
                  plPlayerController.setShader(v);
                },
              );
            },
          ),
          buildRow(
            icon: Icons.repeat_rounded,
            iconBg: const Color(0xFFFF9500),
            title: '播放顺序',
            value: plPlayerController.playRepeat.label,
            onTap: () {
              Get.back();
              _showGlasmioEnumSheet<PlayRepeat>(
                title: '播放顺序',
                values: PlayRepeat.values,
                current: plPlayerController.playRepeat,
                labelOf: (v) => v.label,
                onSelected: plPlayerController.setPlayRepeat,
              );
            },
          ),
          if (PlatformUtils.isMobile)
            if (plPlayerController.videoPlayerController case final player?)
              Builder(
                builder: (context) => buildRow(
                  icon: Icons.volume_up_rounded,
                  iconBg: const Color(0xFF30B0C7),
                  title: '播放器音量',
                  value: '${Pref.playerVolume.toStringAsFixed(0)}%',
                  onTap: () => showPlayerVolumeDialog(
                    context,
                    () => (context as Element).markNeedsBuild(),
                    onChanged: player.setVolume,
                  ),
                ),
              ),
          if (!isFileSource)
            buildRow(
              icon: MdiIcons.cloudPlusOutline,
              iconBg: const Color(0xFF64D2FF),
              title: 'CDN 线路',
              value: VideoUtils.cdnService.desc,
              onTap: () async {
                Get.back();
                final result = await showDialog<CDNService>(
                  context: context,
                  builder: (context) => CdnSelectDialog(
                    sample: videoInfo.dash?.video?.firstOrNull,
                  ),
                );
                if (result != null) {
                  VideoUtils.cdnService = result;
                  setting.put(SettingBoxKey.CDNService, result.name);
                  SmartDialog.showToast('已设置为 ${result.desc}，正在重载视频');
                  videoDetailCtr.queryVideoUrl(fromReset: true);
                }
              },
            ),
        ];

        final List<Widget> dmSubRows = [
          buildRow(
            icon: CustomIcons.dm_on,
            iconBg: const Color(0xFFFF2D55),
            title: '弹幕列表',
            onTap: () {
              Get.back();
              showDanmakuPool();
            },
          ),
          buildRow(
            icon: CustomIcons.dm_settings,
            iconBg: const Color(0xFFAF52DE),
            title: '弹幕设置',
            onTap: () {
              Get.back();
              showSetDanmaku();
            },
          ),
          buildRow(
            icon: Icons.subtitles_outlined,
            iconBg: const Color(0xFF007AFF),
            title: '字幕设置',
            onTap: () {
              Get.back();
              showSetSubtitle();
            },
          ),
          buildRow(
            icon: Icons.file_open_outlined,
            iconBg: const Color(0xFF34C759),
            title: '加载本地字幕',
            onTap: () async {
              Get.back();
              try {
                final result = await FilePicker.pickFile(
                  type: .custom,
                  allowedExtensions: SubtitleUtils.exts,
                );
                if (result != null) {
                  final file = result.xFile;
                  final path = file.path;
                  final name = file.name;
                  final length = videoDetailCtr.subtitles.length;
                  await videoDetailCtr.loadFileSubtitle(
                    path: path,
                    fileName: name,
                  );
                  videoDetailCtr.subtitles.add(
                    Subtitle(
                      id: null,
                      lan: '',
                      lanDoc: name.split('.').firstOrNull ?? name,
                    ),
                  );
                  await videoDetailCtr.setSubtitle(length + 1);
                }
              } catch (e) {
                SmartDialog.showToast('加载失败: $e');
              }
            },
          ),
          if (!videoDetailCtr.isFileSource &&
              videoDetailCtr.subtitles.isNotEmpty)
            buildRow(
              icon: Icons.download_outlined,
              iconBg: const Color(0xFF5856D6),
              title: '保存字幕',
              onTap: () {
                Get.back();
                onExportSubtitle();
              },
            ),
        ];

        final List<Widget> moreRows = [
          if (!isFileSource)
            buildRow(
              icon: Icons.link_rounded,
              iconBg: const Color(0xFF8E8E93),
              title: '播放地址',
              onTap: () {
                Get.back();
                videoDetailCtr.editPlayUrl();
              },
            ),
          if (plPlayerController.videoPlayerController case final player?)
            buildRow(
              icon: Icons.info_outline_rounded,
              iconBg: const Color(0xFF8E8E93),
              title: '播放信息',
              onTap: () => showPlayerInfo(context, player: player),
            ),
          buildRow(
            icon: Icons.flag_outlined,
            iconBg: const Color(0xFFFF3B30),
            title: '举报视频',
            destructive: true,
            showChevron: false,
            onTap: () {
              if (!Accounts.main.isLogin) {
                SmartDialog.showToast('账号未登录');
                return;
              }
              Get.back();
              PageUtils.reportVideo(videoDetailCtr.aid);
            },
          ),
        ];

        return GlasmioPlayerSheetContainer(
          title: '播放设置',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: quickTiles,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    if (PlatformUtils.isDesktop) ...[
                      buildTogglePill(
                        icon: Icons.rotate_left_rounded,
                        label: '左转',
                        active: false,
                        onTap: () => videoDetailCtr.rotate =
                            videoDetailCtr.calcRotate(-90),
                      ),
                      buildTogglePill(
                        icon: Icons.rotate_right_rounded,
                        label: '右转',
                        active: false,
                        onTap: () => videoDetailCtr.rotate =
                            videoDetailCtr.calcRotate(90),
                      ),
                    ],
                    Obx(
                      () => buildTogglePill(
                        icon: Icons.flip_rounded,
                        label: '左右翻转',
                        active: plPlayerController.flipX.value,
                        onTap: plPlayerController.flipX.toggle,
                      ),
                    ),
                    Obx(
                      () => buildTogglePill(
                        icon: CustomIcons.flip_rotate_90,
                        label: '上下翻转',
                        active: plPlayerController.flipY.value,
                        onTap: plPlayerController.flipY.toggle,
                      ),
                    ),
                    if ((isFileSource &&
                            !(plPlayerController.dataSource as FileSource)
                                .isMp4) ||
                        (!isFileSource &&
                            videoDetailCtr.audioUrl?.isNotEmpty == true))
                      Obx(() {
                        final onlyPlayAudio =
                            plPlayerController.onlyPlayAudio.value;
                        return buildTogglePill(
                          icon: Icons.headphones_rounded,
                          label: '听视频',
                          active: onlyPlayAudio,
                          onTap: () {
                            plPlayerController.onlyPlayAudio.value =
                                !onlyPlayAudio;
                            final player =
                                plPlayerController.videoPlayerController!;
                            if (onlyPlayAudio &&
                                player.state.tracks.video.length <= 2) {
                              videoDetailCtr.playerInit();
                            } else {
                              player.setProperty(
                                'file-local-options/vid',
                                onlyPlayAudio ? 'auto' : 'no',
                              );
                            }
                          },
                        );
                      }),
                    if (PlatformUtils.isMobile)
                      Obx(
                        () => buildTogglePill(
                          icon: Icons.play_circle_outline_rounded,
                          label: '后台播放',
                          active: plPlayerController
                              .continuePlayInBackground
                              .value,
                          onTap: plPlayerController.setContinuePlayInBackground,
                        ),
                      ),
                  ],
                ),
              ),
              buildSection('画面与播放', videoRows),
              buildSection('弹幕与字幕', dmSubRows),
              buildSection('更多', moreRows),
            ],
          ),
        );
      },
    );
  }

  static void showPlayerInfo(
    BuildContext context, {
    required NativePlayer player,
  }) {
    final hwdec = player.getProperty('hwdec-current');
    final volume = player.getProperty('volume');
    showDialog(
      context: context,
      builder: (context) {
        final state = player.state;
        final colorScheme = ColorScheme.of(context);
        return AlertDialog(
          title: const Text('播放信息'),
          contentPadding: const EdgeInsets.only(top: 16),
          content: Material(
            type: MaterialType.transparency,
            child: ListTileTheme(
              contentPadding: const .symmetric(horizontal: 24),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      title: const Text("Resolution"),
                      subtitle: Text('${state.width}x${state.height}'),
                      onTap: () => Utils.copyText(
                        'Resolution\n${state.width}x${state.height}',
                      ),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("VideoParams"),
                      subtitle: Text(state.videoParams.toString()),
                      onTap: () =>
                          Utils.copyText('VideoParams\n${state.videoParams}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("AudioParams"),
                      subtitle: Text(state.audioParams.toString()),
                      onTap: () =>
                          Utils.copyText('AudioParams\n${state.audioParams}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("Media"),
                      subtitle: Text(state.playlist.toString()),
                      onTap: () => Utils.copyText('Media\n${state.playlist}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("AudioTrack"),
                      subtitle: Text(state.track.audio.toString()),
                      onTap: () =>
                          Utils.copyText('AudioTrack\n${state.track.audio}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("VideoTrack"),
                      subtitle: Text(state.track.video.toString()),
                      onTap: () =>
                          Utils.copyText('VideoTrack\n${state.track.video}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("rate"),
                      subtitle: Text(state.rate.toString()),
                      onTap: () => Utils.copyText('rate\n${state.rate}'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text("Volume"),
                      subtitle: Text(volume),
                      onTap: () => Utils.copyText('Volume\n$volume'),
                    ),
                    ListTile(
                      dense: true,
                      title: const Text('hwdec'),
                      subtitle: Text(hwdec),
                      onTap: () => Utils.copyText('hwdec\n$hwdec'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: Get.back,
              child: Text(
                '确定',
                style: TextStyle(color: colorScheme.outline),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 选择画质
  void showSetVideoQa() {
    if (videoInfo.dash == null) {
      SmartDialog.showToast('当前视频不支持选择画质');
      return;
    }
    final VideoQuality? currentVideoQa = videoDetailCtr.currentVideoQa.value;
    if (currentVideoQa == null) return;

    final List<FormatItem> videoFormat = videoInfo.supportFormats!;
    final availableQa = videoInfo.dash!.video!.availableVideoQualities;

    showBottomSheet_(
      (context, setState) {
        final theme = Theme.of(context);
        return GlasmioPlayerSheetContainer(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 45,
                  child: GestureDetector(
                      onTap: () => SmartDialog.showToast(
                        '标灰画质需要bilibili会员（已是会员？请关闭无痕模式）；4k和杜比视界播放效果可能不佳',
                      ),
                      child: Row(
                        spacing: 8,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('选择画质', style: titleStyle),
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: theme.colorScheme.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: videoFormat.length,
                  itemBuilder: (context, index) {
                    final item = videoFormat[index];
                    final isCurr = currentVideoQa.code == item.quality;
                    return ListTile(
                      dense: true,
                      onTap: () async {
                        if (isCurr) {
                          return;
                        }
                        Get.back();
                        final int quality = item.quality!;
                        final newQa = VideoQuality.fromCode(quality);
                        videoDetailCtr
                          ..plPlayerController.cacheVideoQa = newQa.code
                          ..currentVideoQa.value = newQa
                          ..updatePlayer();

                        SmartDialog.showToast("画质已变为：${newQa.desc}");

                        // update
                        if (!plPlayerController.tempPlayerConf) {
                          setting.put(
                            await ConnectivityUtils.isWiFi
                                ? SettingBoxKey.defaultVideoQa
                                : SettingBoxKey.defaultVideoQaCellular,
                            quality,
                          );
                        }
                      },
                      // 可能包含会员解锁画质
                      enabled: availableQa.contains(item.quality),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      title: Text(item.newDesc!),
                      trailing: isCurr
                          ? Icon(
                              Icons.done,
                              color: theme.colorScheme.primary,
                            )
                          : Text(
                              item.format!,
                              style: subTitleStyle,
                            ),
                    );
                  },
                ),
              ],
            ),
          );
      },
    );
  }

  /// 选择音质
  void showSetAudioQa() {
    final AudioQuality currentAudioQa = videoDetailCtr.currentAudioQa!;
    final List<AudioItem> audio = videoInfo.dash!.audio!;
    showBottomSheet_(
      (context, setState) {
        final theme = Theme.of(context);
        return GlasmioPlayerSheetContainer(
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(
                child: SizedBox(
                  height: 45,
                  child: Center(
                      child: Text('选择音质', style: titleStyle),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: audio.length,
                  itemBuilder: (context, index) {
                    final item = audio[index];
                    final isCurr = currentAudioQa.code == item.id;
                    return ListTile(
                      dense: true,
                      onTap: () async {
                        if (isCurr) {
                          return;
                        }
                        Get.back();
                        final int quality = item.id;
                        final newQa = AudioQuality.fromCode(quality);
                        videoDetailCtr
                          ..plPlayerController.cacheAudioQa = newQa.code
                          ..currentAudioQa = newQa
                          ..updatePlayer();

                        SmartDialog.showToast("音质已变为：${newQa.desc}");

                        // update
                        if (!plPlayerController.tempPlayerConf) {
                          setting.put(
                            await ConnectivityUtils.isWiFi
                                ? SettingBoxKey.defaultAudioQa
                                : SettingBoxKey.defaultAudioQaCellular,
                            quality,
                          );
                        }
                      },
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      title: Text(item.quality),
                      subtitle: item.codecs == null
                          ? null
                          : Text(
                              item.codecs!,
                              style: subTitleStyle,
                            ),
                      trailing: isCurr
                          ? Icon(
                              Icons.done,
                              color: theme.colorScheme.primary,
                            )
                          : null,
                    );
                  },
                ),
              ],
            ),
          );
      },
    );
  }

  // 选择解码格式
  void showSetDecodeFormats() {
    final firstCode = videoDetailCtr.firstVideo.quality.code;
    // 当前视频可用的解码格式
    final videoFormat = videoInfo.supportFormats!;

    final list = videoFormat.firstWhere((e) => e.quality == firstCode).codecs;
    if (list == null) {
      SmartDialog.showToast('当前视频不支持选择解码格式');
      return;
    }

    // 当前选中的解码格式
    final curCodecs = videoDetailCtr.currentDecodeFormats.codes;
    showBottomSheet_(
      (context, setState) {
        final colorScheme = ColorScheme.of(context);
        return GlasmioPlayerSheetContainer(
          child: Column(
            children: [
              const SizedBox(
                height: 45,
                child: Center(
                  child: Text('选择解码格式', style: titleStyle),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverList.builder(
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final item = list[index];
                          final format = VideoDecodeFormatType.fromString(item);
                          final isCurr = curCodecs.any(item.startsWith);
                          return ListTile(
                            dense: true,
                            onTap: () {
                              if (isCurr) return;
                              Get.back();
                              videoDetailCtr
                                ..currentDecodeFormats = format
                                ..updatePlayer();
                              SmartDialog.showToast("解码已变为：${format.name}");
                            },
                            contentPadding: const .symmetric(horizontal: 20),
                            title: Text(format.description),
                            subtitle: Text(item, style: subTitleStyle),
                            trailing: isCurr
                                ? Icon(Icons.done, color: colorScheme.primary)
                                : null,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
      },
    );
  }

  void onExportSubtitle() {
    showDialog(
      context: context,
      builder: (context) {
        SubtitleFormat format = .vtt;
        final subtitles = videoDetailCtr.subtitles;
        final secondary = ColorScheme.of(context).secondary;
        return SimpleDialog(
          clipBehavior: .hardEdge,
          contentPadding: const .only(bottom: 12),
          titlePadding: const .fromLTRB(20, 20, 20, 12),
          title: Row(
            children: [
              const Expanded(child: Text('保存字幕')),
              const Text('格式: ', style: TextStyle(fontSize: 14)),
              Builder(
                builder: (context) => PopupMenuButton<SubtitleFormat>(
                  tooltip: '',
                  initialValue: format,
                  onSelected: (value) {
                    format = value;
                    (context as Element).markNeedsBuild();
                  },
                  itemBuilder: (_) => SubtitleFormat.values
                      .map(
                        (e) => PopupMenuItem(
                          value: e,
                          height: 35,
                          child: Text(e.label),
                        ),
                      )
                      .toList(),
                  child: Padding(
                    padding: const .symmetric(horizontal: 2, vertical: 5),
                    child: Text.rich(
                      style: .new(fontSize: 14, color: secondary),
                      TextSpan(
                        children: [
                          TextSpan(text: format.label),
                          WidgetSpan(
                            alignment: .middle,
                            child: Icon(
                              size: 14,
                              MdiIcons.unfoldMoreHorizontal,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          children: List.generate(subtitles.length, (i) {
            final item = subtitles[i];
            return DialogOption(
              onPressed: () async {
                Get.back();
                final url = item.subtitleUrl;
                if (url == null || url.isEmpty) return;
                try {
                  final Uint8List bytes;
                  switch (format) {
                    case .vtt || .srt:
                      var subtitle = format == .vtt
                          ? videoDetailCtr.vttSubtitles[i]?.id
                          : null;
                      if (subtitle == null) {
                        final res = await VideoHttp.getSubtitles(
                          url,
                          format: format,
                        );
                        if (res == null) return;
                        subtitle = res;
                        if (format == .vtt) {
                          videoDetailCtr.vttSubtitles[i] = (
                            isData: true,
                            id: res,
                          );
                        }
                      }
                      bytes = utf8.encode(subtitle);
                    case .json:
                      final res = await SubtitleUtils.getSubtitle(url);
                      if (res == null) return;
                      bytes = res;
                  }
                  final videoDetail = introController.videoDetail.value;
                  final name =
                      '${videoDetail.title}-${videoDetail.owner?.name}(${videoDetail.owner?.mid})-${videoDetailCtr.bvid}-${videoDetailCtr.cid.value}-${item.lanDoc}.${format.name}'
                          .replaceAll(
                            Platform.isWindows ? RegExp(r'[<>:/\\|?*"]') : '/',
                            '_',
                          );
                  // Reserved characters may not be used in file names. See: https://docs.microsoft.com/en-us/windows/win32/fileio/naming-a-file#naming-conventions
                  StorageUtils.saveBytes2File(name: name, bytes: bytes);
                } catch (e, s) {
                  Utils.reportError(e, s);
                  SmartDialog.showToast(e.toString());
                }
              },
              child: Text(item.lanDoc ?? item.lan),
            );
          }),
        );
      },
    );
  }

  double get subtitleFontScale => plPlayerController.subtitleFontScale;
  double get subtitleFontScaleFS => plPlayerController.subtitleFontScaleFS;
  int get subtitlePaddingH => plPlayerController.subtitlePaddingH;
  int get subtitlePaddingB => plPlayerController.subtitlePaddingB;
  double get subtitleBgOpacity => plPlayerController.subtitleBgOpacity;
  double get subtitleStrokeWidth => plPlayerController.subtitleStrokeWidth;
  int get subtitleFontWeight => plPlayerController.subtitleFontWeight;

  /// 字幕设置
  void showSetSubtitle() {
    showBottomSheet_(
      padding: isFullScreen ? 70 : 0,
      (context, setState) {
        final theme = Theme.of(context);

        const EdgeInsets sliderPadding = .symmetric(vertical: 16);

        final sliderTheme = SliderThemeData(
          trackHeight: 10,
          padding: const .symmetric(horizontal: 6),
          trackShape: const MSliderTrackShape(),
          thumbColor: theme.colorScheme.primary,
          activeTrackColor: theme.colorScheme.primary,
          inactiveTrackColor: theme.colorScheme.onInverseSurface,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
        );

        void updateStrokeWidth(double val) {
          plPlayerController
            ..subtitleStrokeWidth = val
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateOpacity(double val) {
          plPlayerController
            ..subtitleBgOpacity = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateBottomPadding(double val) {
          plPlayerController
            ..subtitlePaddingB = val.round()
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateHorizontalPadding(double val) {
          plPlayerController
            ..subtitlePaddingH = val.round()
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontScaleFS(double val) {
          plPlayerController
            ..subtitleFontScaleFS = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontScale(double val) {
          plPlayerController
            ..subtitleFontScale = val.toPrecision(2)
            ..updateSubtitleStyle();
          setState(() {});
        }

        void updateFontWeight(double val) {
          plPlayerController
            ..subtitleFontWeight = val.toInt()
            ..updateSubtitleStyle();
          setState(() {});
        }

        return GlasmioPlayerSheetContainer(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SliderTheme(
              data: sliderTheme,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(
                    height: 45,
                    child: Center(child: Text('字幕设置', style: titleStyle)),
                  ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '字体大小 ${(subtitleFontScale * 100).toStringAsFixed(1)}%',
                        ),
                        resetBtn(theme, '100.0%', () => updateFontScale(1.0)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0.5,
                        max: 2.5,
                        value: subtitleFontScale,
                        divisions: 200,
                        label:
                            '${(subtitleFontScale * 100).toStringAsFixed(1)}%',
                        onChanged: updateFontScale,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '全屏字体大小 ${(subtitleFontScaleFS * 100).toStringAsFixed(1)}%',
                        ),
                        resetBtn(theme, '150.0%', () => updateFontScaleFS(1.5)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0.5,
                        max: 2.5,
                        value: subtitleFontScaleFS,
                        divisions: 200,
                        label:
                            '${(subtitleFontScaleFS * 100).toStringAsFixed(1)}%',
                        onChanged: updateFontScaleFS,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('字体粗细 ${subtitleFontWeight + 1}（可能无法精确调节）'),
                        resetBtn(theme, 6, () => updateFontWeight(5)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0,
                        max: 8,
                        value: subtitleFontWeight.toDouble(),
                        divisions: 8,
                        label: '${subtitleFontWeight + 1}',
                        onChanged: updateFontWeight,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('描边粗细 $subtitleStrokeWidth'),
                        resetBtn(theme, 2.0, () => updateStrokeWidth(2.0)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0,
                        max: 5,
                        value: subtitleStrokeWidth,
                        divisions: 10,
                        label: '$subtitleStrokeWidth',
                        onChanged: updateStrokeWidth,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('左右边距 $subtitlePaddingH'),
                        resetBtn(theme, 24, () => updateHorizontalPadding(24)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0,
                        max: 100,
                        value: subtitlePaddingH.toDouble(),
                        divisions: 100,
                        label: '$subtitlePaddingH',
                        onChanged: updateHorizontalPadding,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('底部边距 $subtitlePaddingB'),
                        resetBtn(theme, 24, () => updateBottomPadding(24)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0,
                        max: 200,
                        value: subtitlePaddingB.toDouble(),
                        divisions: 200,
                        label: '$subtitlePaddingB',
                        onChanged: updateBottomPadding,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '背景不透明度 ${(subtitleBgOpacity * 100).toStringAsFixed(1)}%',
                        ),
                        resetBtn(theme, '67%', () => updateOpacity(0.67)),
                      ],
                    ),
                    Padding(
                      padding: sliderPadding,
                      child: Slider(
                        min: 0,
                        max: 1,
                        divisions: 100,
                        value: subtitleBgOpacity,
                        onChanged: updateOpacity,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
      },
    )?.whenComplete(plPlayerController.putSubtitleSettings);
  }

  void showDanmakuPool() {
    final ctr = plPlayerController.danmakuController;
    if (ctr == null) return;
    showBottomSheet_((context, setState) {
      final theme = Theme.of(context);
      return GlasmioPlayerSheetContainer(
        child: Column(
          children: [
            Container(
              height: 45,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.1),
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('弹幕列表'),
                  iconButton(
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Material(
                type: .transparency,
                clipBehavior: .hardEdge,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
                child: CustomScrollView(
                  slivers: [
                    ?_buildDanmakuList(ctr.staticDanmaku.nonNulls.toList()),
                    ?_buildDanmakuList(
                      ctr.scrollDanmaku.expand((e) => e).toList(),
                    ),
                    ?_buildDanmakuList(ctr.specialDanmaku.toList()),
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget? _buildDanmakuList(List<DanmakuItem<DanmakuExtra>> list) {
    if (list.isEmpty) return null;

    return SliverList.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        final extra = item.content.extra! as VideoDanmaku;
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          onLongPress: () => Utils.copyText(item.content.text),
          title: Text(
            item.content.text,
            style: const TextStyle(fontSize: 14),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (context) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    iconButton(
                      onPressed: () async {
                        if (await HeaderControl.likeDanmaku(
                              extra,
                              plPlayerController.cid!,
                            ) &&
                            context.mounted) {
                          (context as Element).markNeedsBuild();
                        }
                      },
                      icon: extra.isLike
                          ? const Icon(CustomIcons.player_dm_tip_like_solid)
                          : const Icon(CustomIcons.player_dm_tip_like),
                    ),
                    if (extra.like > 0)
                      Positioned(
                        left: 24.5,
                        top: 1.5,
                        child: Text(
                          extra.like.toString(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0,
                            // fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (item.content.selfSend)
                iconButton(
                  onPressed: () => HeaderControl.deleteDanmaku(
                    extra.id,
                    plPlayerController.cid!,
                  ).then((_) => item.expired = true),
                  icon: const Icon(CustomIcons.player_dm_tip_recall),
                )
              else
                iconButton(
                  onPressed: () => HeaderControl.reportDanmaku(
                    context,
                    extra: extra,
                    ctr: plPlayerController,
                  ),
                  icon: const Icon(CustomIcons.player_dm_tip_back),
                ),
            ],
          ),
        );
      },
    );
  }

  late final isFileSource = videoDetailCtr.isFileSource;

  static const btnWidth = 42.0;
  static const btnHeight = 34.0;
  static const btnStyle = ButtonStyle(padding: WidgetStatePropertyAll(.zero));

  Widget _titleBuilder() {
    final videoDetail = introController.videoDetail.value;
    final String title;
    if (isFileSource || videoDetail.videos == 1) {
      title = videoDetail.title!;
    } else {
      title =
          videoDetail.pages
              ?.firstWhereOrNull(
                (e) => e.cid == videoDetailCtr.cid.value,
              )
              ?.part ??
          videoDetail.title!;
    }
    return MarqueeText(
      title,
      spacing: 30,
      velocity: 30,
      strutStyle: const StrutStyle(fontSize: 16, leading: 0),
      style: const TextStyle(color: Colors.white, fontSize: 16),
      provider: effectiveProvider,
    );
  }

  Widget _watchingBuilder() {
    return Text(
      '${introController.total.value}人正在看',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
      ),
    );
  }

  Widget _buildLeading() {
    return Row(
      mainAxisSize: .min,
      children: [
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: IconButton(
            tooltip: '返回',
            style: btnStyle,
            icon: const Icon(
              FontAwesomeIcons.arrowLeft,
              size: 15,
              color: Colors.white,
            ),
            onPressed: () =>
                plPlayerController.onPopInvokedWithResult(false, null),
          ),
        ),
        if (!plPlayerController.isDesktopPip && (!isFullScreen || !isPortrait))
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '返回主页',
              style: btnStyle,
              icon: const Icon(
                FontAwesomeIcons.house,
                size: 15,
                color: Colors.white,
              ),
              onPressed: plPlayerController.onCloseAll,
            ),
          ),
      ],
    );
  }

  Widget _buildActions(bool isFSOrPip) {
    return Row(
      mainAxisSize: .min,
      children: [
        ...timeBatteryWidgets,
        if (PlatformUtils.isDesktop)
          Obx(() {
            final isAlwaysOnTop = plPlayerController.isAlwaysOnTop.value;
            return SizedBox(
              width: btnWidth,
              height: btnHeight,
              child: IconButton(
                style: btnStyle,
                tooltip: '${isAlwaysOnTop ? '取消' : ''}置顶',
                onPressed: () =>
                    plPlayerController.setAlwaysOnTop(!isAlwaysOnTop),
                icon: isAlwaysOnTop
                    ? const Icon(
                        size: 19,
                        Icons.push_pin,
                        color: Colors.white,
                      )
                    : const Icon(
                        size: 19,
                        Icons.push_pin_outlined,
                        color: Colors.white,
                      ),
              ),
            );
          }),
        if (!isFSOrPip && videoDetailCtr.isUgc)
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '听音频',
              style: btnStyle,
              onPressed: videoDetailCtr.toAudioPage,
              icon: const Icon(
                Icons.headphones_outlined,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
        if (!isFileSource) ...[
          if (!isFSOrPip)
            SizedBox(
              width: btnWidth,
              height: btnHeight,
              child: IconButton(
                tooltip: '投屏',
                style: btnStyle,
                onPressed: videoDetailCtr.onCast,
                icon: const Icon(
                  Icons.cast,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
          if (kDebugMode || plPlayerController.enableSponsorBlock)
            SizedBox(
              width: btnWidth,
              height: btnHeight,
              child: IconButton(
                tooltip: '提交片段',
                style: btnStyle,
                onPressed: () => videoDetailCtr.onBlock(context),
                icon: const Icon(
                  CustomIcons.shield_play_arrow,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ),
        ],
        if (plPlayerController.enableBlock)
          Obx(
            () => videoDetailCtr.segmentProgressList.isNotEmpty
                ? SizedBox(
                    width: btnWidth,
                    height: btnHeight,
                    child: IconButton(
                      tooltip: '片段信息',
                      style: btnStyle,
                      onPressed: videoDetailCtr.showSBDetail,
                      icon: const Icon(
                        MdiIcons.advertisements,
                        size: 19,
                        color: Colors.white,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        if (!isPortrait || isFullScreen || PlatformUtils.isDesktop) ...[
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '发弹幕',
              style: btnStyle,
              onPressed: videoDetailCtr.showShootDanmakuSheet,
              icon: const Icon(
                Icons.comment_outlined,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: Obx(
              () {
                final enableShowDanmaku =
                    plPlayerController.enableShowDanmaku.value;
                return IconButton(
                  tooltip: "${enableShowDanmaku ? '关闭' : '开启'}弹幕",
                  style: btnStyle,
                  onPressed: () {
                    final newVal = !enableShowDanmaku;
                    plPlayerController.enableShowDanmaku.value = newVal;
                    if (!plPlayerController.tempPlayerConf) {
                      setting.put(
                        SettingBoxKey.enableShowDanmaku,
                        newVal,
                      );
                    }
                  },
                  icon: enableShowDanmaku
                      ? const Icon(
                          size: 20,
                          CustomIcons.dm_on,
                          color: Colors.white,
                        )
                      : const Icon(
                          size: 20,
                          CustomIcons.dm_off,
                          color: Colors.white,
                        ),
                );
              },
            ),
          ),
        ],
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: IconButton(
            tooltip: '弹幕设置',
            style: btnStyle,
            onPressed: showSetDanmaku,
            icon: const Icon(
              size: 20,
              CustomIcons.dm_settings,
              color: Colors.white,
            ),
          ),
        ),
        if ((Platform.isAndroid && PiliAndroidHelper.isPipAvailable) ||
            (Platform.isIOS && IOSPipHelper.isAvailable) ||
            (PlatformUtils.isDesktop &&
                (plPlayerController.isDesktopPip || !isFullScreen)))
          SizedBox(
            width: btnWidth,
            height: btnHeight,
            child: IconButton(
              tooltip: '画中画',
              style: btnStyle,
              onPressed: () {
                if (PlatformUtils.isDesktop) {
                  plPlayerController.toggleDesktopPip();
                } else {
                  plPlayerController.enterPip();
                }
              },
              icon: const Icon(
                Icons.picture_in_picture_outlined,
                size: 19,
                color: Colors.white,
              ),
            ),
          ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: IconButton(
            tooltip: "更多设置",
            style: btnStyle,
            onPressed: showSettingSheet,
            icon: const Icon(
              Icons.more_vert_outlined,
              size: 19,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubactions() {
    return Row(
      mainAxisAlignment: .end,
      crossAxisAlignment: .start,
      children: [
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: Obx(
            () => ActionItem(
              expand: false,
              icon: const Icon(
                FontAwesomeIcons.thumbsUp,
                color: Colors.white,
              ),
              selectIcon: const Icon(FontAwesomeIcons.solidThumbsUp),
              selectStatus: introController.hasLike.value,
              semanticsLabel: '点赞',
              animation: introController.tripleAnimation,
              onStartTriple: () {
                plPlayerController.tripling = true;
                introController.onStartTriple();
              },
              onCancelTriple: ([bool isTapUp = false]) {
                plPlayerController
                  ..tripling = false
                  ..hideTaskControls();
                introController.onCancelTriple(isTapUp);
              },
            ),
          ),
        ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: Obx(
            () => ActionItem(
              expand: false,
              animation: introController.tripleAnimation,
              icon: const Icon(
                FontAwesomeIcons.b,
                color: Colors.white,
              ),
              selectIcon: const Icon(FontAwesomeIcons.b),
              onTap: introController.actionCoinVideo,
              selectStatus: introController.hasCoin,
              semanticsLabel: '投币',
            ),
          ),
        ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: Obx(
            () => ActionItem(
              expand: false,
              animation: introController.tripleAnimation,
              icon: const Icon(
                FontAwesomeIcons.star,
                color: Colors.white,
              ),
              selectIcon: const Icon(FontAwesomeIcons.solidStar),
              onTap: () => introController.showFavBottomSheet(context),
              onLongPress: () => introController.showFavBottomSheet(
                context,
                isLongPress: true,
              ),
              selectStatus: introController.hasFav.value,
              semanticsLabel: '收藏',
            ),
          ),
        ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: ActionItem(
            expand: false,
            icon: const Icon(CustomIcons.download, color: Colors.white),
            onTap: () => videoDetailCtr.onDownload(context),
            text: '缓存',
            semanticsLabel: '缓存',
          ),
        ),
        SizedBox(
          width: btnWidth,
          height: btnHeight,
          child: ActionItem(
            expand: false,
            icon: const Icon(
              FontAwesomeIcons.shareFromSquare,
              color: Colors.white,
            ),
            onTap: () => introController.actionShareVideo(context),
            semanticsLabel: '分享',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFullScreen = this.isFullScreen;
    final isFSOrPip = isFullScreen || plPlayerController.isDesktopPip;

    showCurrTimeIfNeeded(isFullScreen);

    // Non-fullscreen mode: clean unobstructed iOS 26/27 video canvas.
    // On Pad split-screen (showBackButton == true), show a dark-media back orb
    // on top-left paired symmetrically with the top-right Cast orb.
    if (!isFSOrPip) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Row(
          children: [
            if (widget.showBackButton)
              GlasmioMediaOrb(
                size: 38.0,
                tooltip: '返回',
                onTap: () => Navigator.of(context).maybePop(),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 16.5,
                  color: Colors.white,
                ),
              ),
            const Spacer(),
            if (!isFileSource)
              GlasmioMediaOrb(
                size: 38.0,
                tooltip: '投屏',
                onTap: videoDetailCtr.onCast,
                icon: const Icon(
                  Icons.cast_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      );
    }

    // Fullscreen / landscape mode: iOS 26/27 floating dark-media Liquid Glass
    // title capsule on top-left + Cast orb & padded clock/battery status pill.
    final double maxTitleW =
        (MediaQuery.sizeOf(context).width * 0.52).clamp(180.0, 440.0);
    final statusWidgets = timeBatteryWidgets.toList();

    // AppBarAni already handles real cutout safe-area & removeSafeArea;
    // do not wrap a second SafeArea here or top-right controls get pushed inward.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (introController.videoDetail.value.title != null)
            GlasmioMediaTitlePill(
              height: 40.0,
              maxWidth: maxTitleW,
              onTap: () =>
                  plPlayerController.onPopInvokedWithResult(false, null),
              leading: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 15,
                color: Colors.white,
              ),
              child: Obx(_titleBuilder),
            )
          else
            GlasmioMediaOrb(
              size: 40.0,
              tooltip: '返回',
              onTap: () =>
                  plPlayerController.onPopInvokedWithResult(false, null),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: Colors.white,
              ),
            ),
          const Spacer(),
          if (!isFileSource) ...[
            GlasmioMediaOrb(
              size: 40.0,
              tooltip: '投屏',
              onTap: videoDetailCtr.onCast,
              icon: const Icon(
                Icons.cast_rounded,
                size: 19.5,
                color: Colors.white,
              ),
            ),
            if (statusWidgets.isNotEmpty) const SizedBox(width: 10),
          ],
          if (statusWidgets.isNotEmpty)
            GlasmioMediaGlass(
              cornerRadius: 18.0,
              blurSigma: 18.0,
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 7.0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: statusWidgets,
              ),
            ),
        ],
      ),
    );
  }
}
