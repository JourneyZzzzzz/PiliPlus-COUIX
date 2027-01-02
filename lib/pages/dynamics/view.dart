import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel.dart';
import 'package:PiliPlus/pages/dynamics_create/view.dart';
import 'package:PiliPlus/pages/dynamics_tab/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide DraggableScrollableSheet;

class DynamicsPage extends StatefulWidget {
  const DynamicsPage({super.key});

  @override
  State<DynamicsPage> createState() => _DynamicsPageState();
}

class _DynamicsPageState extends CommonPageState<DynamicsPage>
    with AutomaticKeepAliveClientMixin {
  final _dynamicsController = Get.putOrFind(DynamicsController.new);
  UpPanelPosition get upPanelPosition => _dynamicsController.upPanelPosition;
  late final MainController _mainController = Get.find<MainController>();
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0.0);
  final List<bool> _mountedTabs = <bool>[true, false, false, false];
  bool _feedMenuOpen = false;

  void _setFeedMenuOpen(bool open) {
    if (_feedMenuOpen == open) return;
    setState(() => _feedMenuOpen = open);
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _compactProgress.dispose();
    super.dispose();
  }

  Widget _buildPadInlineSwitcher(GlasmioColors glasmio) {
    const items = <(DynamicsTabType, String)>[
      (DynamicsTabType.all, '全部'),
      (DynamicsTabType.video, '视频'),
      (DynamicsTabType.article, '专栏'),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10.0,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(22.0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: glasmio.isDark ? 0.28 : 0.05,
                ),
                blurRadius: 12.0,
                spreadRadius: -2.0,
                offset: const Offset(0.0, 3.0),
              ),
            ],
          ),
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: GlasmioSurface(
              cornerRadius: 22.0,
              material: GlasmioMaterialPreset.regularSmall,
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: Obx(() {
                  final bool isUp = _dynamicsController.isUpMode.value;
                  final DynamicsTabType current =
                      _dynamicsController.feedType.value;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (type, label) in items)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            _setFeedMenuOpen(false);
                            _dynamicsController.setFeedType(type);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14.0,
                              vertical: 7.0,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.all(
                                Radius.circular(18.0),
                              ),
                              color: !isUp && current == type
                                  ? (glasmio.isDark
                                        ? Colors.white.withValues(alpha: 0.14)
                                        : Colors.black.withValues(alpha: 0.075))
                                  : Colors.transparent,
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 14.0,
                                fontWeight: !isUp && current == type
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                                color: !isUp && current == type
                                    ? glasmio.content
                                    : glasmio.secondaryContent,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
        GlasmioGlassButton.icon(
          size: GlasmioSpacing.headerButtonSize,
          semanticLabel: '发布动态',
          onTap: () {
            if (_dynamicsController.accountService.isLogin.value) {
              CreateDynPanel.onCreateDyn(context);
            } else {
              SmartDialog.showToast('账号未登录');
            }
          },
          child: Icon(
            Icons.edit_outlined,
            size: 19.5,
            color: glasmio.content,
          ),
        ),
      ],
    );
  }

  Widget _createDynamicBtn(GlasmioColors glasmio) => LayoutBuilder(
    builder: (context, _) {
      final Size screenSize = MediaQuery.sizeOf(context);
      final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
      final double availWidth =
          (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
      if (availWidth >= 840.0) {
        return _buildPadInlineSwitcher(glasmio);
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(22.0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: glasmio.isDark ? 0.28 : 0.05,
              ),
              blurRadius: 12.0,
              spreadRadius: -2.0,
              offset: const Offset(0.0, 3.0),
            ),
          ],
        ),
        child: SizedBox(
          height: GlasmioSpacing.headerButtonSize,
          child: GlasmioSurface(
            cornerRadius: 22.0,
            material: GlasmioMaterialPreset.regularSmall,
            pressProgress: _feedMenuOpen ? 0.7 : 0.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Obx(() {
                final current = _dynamicsController.feedType.value;
                final bool videoOnly =
                    !_dynamicsController.isUpMode.value &&
                    current == DynamicsTabType.video;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      iconSize: 21,
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
                      style: const ButtonStyle(tapTargetSize: .shrinkWrap),
                      tooltip: '动态内容筛选',
                      onPressed: () => _setFeedMenuOpen(!_feedMenuOpen),
                      icon: Icon(
                        Icons.format_list_bulleted_rounded,
                        color: _feedMenuOpen ||
                                (!_dynamicsController.isUpMode.value &&
                                    current != DynamicsTabType.all)
                            ? glasmio.accent
                            : glasmio.content,
                      ),
                    ),
                    IconButton(
                      iconSize: 22,
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
                      style: const ButtonStyle(tapTargetSize: .shrinkWrap),
                      tooltip: videoOnly ? '切换回全部动态' : '仅看视频投稿',
                      onPressed: () {
                        _setFeedMenuOpen(false);
                        if (videoOnly) {
                          _dynamicsController.setFeedType(DynamicsTabType.all);
                          SmartDialog.showToast('已切换：全部动态');
                        } else {
                          _dynamicsController.setFeedType(
                            DynamicsTabType.video,
                          );
                          SmartDialog.showToast('已切换：仅看视频');
                        }
                      },
                      icon: Icon(
                        Icons.filter_list_rounded,
                        color: videoOnly ? glasmio.accent : glasmio.content,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      );
    },
  );

  Widget _drawerOrbBtn(GlasmioColors glasmio, {required bool isEnd}) => Builder(
    builder: (ctx) => GlasmioGlassButton.icon(
      size: GlasmioSpacing.headerButtonSize,
      semanticLabel: '关注列表',
      onTap: () {
        if (isEnd) {
          Scaffold.of(ctx).openEndDrawer();
        } else {
          Scaffold.of(ctx).openDrawer();
        }
      },
      child: Icon(
        Icons.menu_rounded,
        size: 20,
        color: glasmio.content,
      ),
    ),
  );

  Widget upPanelPart(ColorScheme colorScheme, GlasmioColors glasmio) {
    final isTop = upPanelPosition == .top;
    final isDrawer = upPanelPosition.index > 2;
    return Obx(() {
      if (!_dynamicsController.accountService.isLogin.value) {
        return const SizedBox.shrink();
      }
      return _buildUpPanelContainer(
        colorScheme,
        glasmio,
        isTop: isTop,
        isDrawer: isDrawer,
      );
    });
  }

  Widget _buildUpPanelContainer(
    ColorScheme colorScheme,
    GlasmioColors glasmio, {
    required bool isTop,
    required bool isDrawer,
  }) {
    if (isTop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 2.0, 16.0, 2.0),
            child: Text(
              '最常访问',
              style: TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.w500,
                color: glasmio.secondaryContent,
              ),
            ),
          ),
          SizedBox(
            height: 88,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (notification) {
                final metrics = notification.metrics;
                if (metrics.pixels >= metrics.maxScrollExtent - 300) {
                  _dynamicsController.onLoadMore();
                }
                return false;
              },
              child: Obx(
                () => _buildUpPanel(_dynamicsController.loadingState.value),
              ),
            ),
          ),
        ],
      );
    }

    final Widget scrollArea = SizedBox(
      width: 68,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (notification) {
          final metrics = notification.metrics;
          if (metrics.pixels >= metrics.maxScrollExtent - 300) {
            _dynamicsController.onLoadMore();
          }
          return false;
        },
        child: Obx(
          () => _buildUpPanel(_dynamicsController.loadingState.value),
        ),
      ),
    );

    if (isDrawer) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(28.0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: glasmio.isDark ? 0.42 : 0.14,
                  ),
                  blurRadius: 24.0,
                  spreadRadius: -4.0,
                  offset: const Offset(0.0, 8.0),
                ),
              ],
            ),
            child: GlasmioSurface(
              cornerRadius: 28.0,
              material: GlasmioMaterialPreset.regularLarge,
              child: Material(
                type: .transparency,
                child: scrollArea,
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: glasmio.elevatedBackground.withValues(alpha: 0.72),
        border: Border(
          right: upPanelPosition == .leftFixed
              ? BorderSide(
                  color: glasmio.separator.withValues(alpha: 0.45),
                  width: 0.5,
                )
              : BorderSide.none,
          left: upPanelPosition == .rightFixed
              ? BorderSide(
                  color: glasmio.separator.withValues(alpha: 0.45),
                  width: 0.5,
                )
              : BorderSide.none,
        ),
      ),
      child: Material(
        type: .transparency,
        child: scrollArea,
      ),
    );
  }

  Widget _buildUpPanel(LoadingState<FollowUpModel> upState) {
    if (!_dynamicsController.accountService.isLogin.value) {
      return const SizedBox.shrink();
    }
    return switch (upState) {
      Loading() => const SizedBox.shrink(),
      Success(:final response) => UpPanel(
        upData: response,
        dynamicsController: _dynamicsController,
      ),
      Error() => Center(
        child: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _dynamicsController.onReload,
        ),
      ),
    };
  }

  bool get checkPage =>
      _mainController.navigationBars[0] != .dynamics &&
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
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = ColorScheme.of(context);
    final glasmio = GlasmioColors.of(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;

    Widget? drawer;
    Widget? endDrawer;

    Widget? leading;
    Widget actions;

    // When upPanelPosition == .top, embed the "最常访问" UP strip as the first
    // sliver inside each DynamicsTabPage's CustomScrollView so it scrolls away
    // smoothly with the feed instead of staying pinned at the top.
    final Widget? topUpHeader = upPanelPosition == .top
        ? upPanelPart(colorScheme, glasmio)
        : null;

    // Lazily mount DynamicsTabPage tabs on first visit so switching into
    // Dynamics only instantiates and fetches the active feed instead of all 4.
    Widget child = Obx(() {
      final int idx = _dynamicsController.isUpMode.value
          ? 3
          : switch (_dynamicsController.feedType.value) {
              DynamicsTabType.video => 1,
              DynamicsTabType.article => 2,
              _ => 0,
            };
      _mountedTabs[idx] = true;
      return IndexedStack(
        index: idx,
        children: [
          _mountedTabs[0]
              ? DynamicsTabPage(
                  dynamicsType: DynamicsTabType.all,
                  topHeader: topUpHeader,
                )
              : const SizedBox.shrink(),
          _mountedTabs[1]
              ? DynamicsTabPage(
                  dynamicsType: DynamicsTabType.video,
                  topHeader: topUpHeader,
                )
              : const SizedBox.shrink(),
          _mountedTabs[2]
              ? DynamicsTabPage(
                  dynamicsType: DynamicsTabType.article,
                  topHeader: topUpHeader,
                )
              : const SizedBox.shrink(),
          _mountedTabs[3]
              ? DynamicsTabPage(
                  dynamicsType: DynamicsTabType.up,
                  topHeader: topUpHeader,
                )
              : const SizedBox.shrink(),
        ],
      );
    });

    switch (upPanelPosition) {
      case .top:
        actions = _createDynamicBtn(glasmio);
      case .leftFixed:
        child = Row(
          children: [
            Padding(
              padding: EdgeInsets.only(top: totalHeaderHeight),
              child: upPanelPart(colorScheme, glasmio),
            ),
            Expanded(child: child),
          ],
        );
        actions = _createDynamicBtn(glasmio);
      case .rightFixed:
        child = Row(
          children: [
            Expanded(child: child),
            Padding(
              padding: EdgeInsets.only(top: totalHeaderHeight),
              child: upPanelPart(colorScheme, glasmio),
            ),
          ],
        );
        actions = _createDynamicBtn(glasmio);
      case .leftDrawer:
        drawer = upPanelPart(colorScheme, glasmio);
        actions = _createDynamicBtn(glasmio);
        leading = _drawerOrbBtn(glasmio, isEnd: false);
      case .rightDrawer:
        endDrawer = upPanelPart(colorScheme, glasmio);
        leading = _createDynamicBtn(glasmio);
        actions = _drawerOrbBtn(glasmio, isEnd: true);
    }

    return Scaffold(
      primary: false,
      resizeToAvoidBottomInset: false,
      backgroundColor: glasmio.systemBackground,
      drawer: drawer,
      endDrawer: endDrawer,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 24.0,
          backgroundColor: glasmio.systemBackground,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.axis == Axis.vertical) {
                if (_feedMenuOpen && notification is ScrollUpdateNotification) {
                  if ((notification.scrollDelta ?? 0.0).abs() > 2.0) {
                    _setFeedMenuOpen(false);
                  }
                }
                final double next =
                    ((notification.metrics.pixels - 8.0) / 48.0).clamp(
                      0.0,
                      1.0,
                    );
                if ((next - _compactProgress.value).abs() > 0.015) {
                  _compactProgress.value = next;
                }
              }
              return false;
            },
            child: GlasmioHeaderInset(
              height: totalHeaderHeight + 6.0,
              child: onBuild(child),
            ),
          ),
        ),
        overlayContent: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: topInset + 6.0,
              left:
                  MediaQuery.viewPaddingOf(context).left +
                  GlasmioAdaptivePolicy.horizontalInset(
                    MediaQuery.sizeOf(context),
                  ),
              right:
                  MediaQuery.viewPaddingOf(context).right +
                  GlasmioAdaptivePolicy.horizontalInset(
                    MediaQuery.sizeOf(context),
                  ),
              child: SizedBox(
                height: GlasmioSpacing.headerButtonSize,
                child: Row(
                  spacing: 10.0,
                  children: [
                    ?leading,
                    Expanded(
                      child: ValueListenableBuilder<double>(
                        valueListenable: _compactProgress,
                        child: actions,
                        builder: (context, progress, trailingChild) => Obx(() {
                          final String titleText =
                              !_dynamicsController.isUpMode.value &&
                                  _dynamicsController.feedType.value ==
                                      DynamicsTabType.video
                              ? '视频动态'
                              : !_dynamicsController.isUpMode.value &&
                                    _dynamicsController.feedType.value ==
                                        DynamicsTabType.article
                              ? '专栏动态'
                              : '动态';
                          return GlasmioLargeTitleHeader(
                            title: titleText,
                            compactProgress: progress,
                            onTitleTap: _dynamicsController.animateToTop,
                            hideTrailingWhenCompact: false,
                            trailing: trailingChild,
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Obx(() {
              final current = _dynamicsController.feedType.value;
              final bool isUp = _dynamicsController.isUpMode.value;
              return GlasmioPopUpMenu(
                visible: _feedMenuOpen,
                anchorTop: topInset + 54.0,
                anchorRight:
                    MediaQuery.viewPaddingOf(context).right +
                    GlasmioAdaptivePolicy.horizontalInset(
                      MediaQuery.sizeOf(context),
                    ),
                width: 192.0,
                itemHeight: 44.0,
                items: [
                  GlasmioPopUpMenuItem(
                    label: '全部动态',
                    icon: Icons.dynamic_feed_rounded,
                    selected: !isUp && current == DynamicsTabType.all,
                  ),
                  GlasmioPopUpMenuItem(
                    label: '投稿视频',
                    icon: Icons.play_circle_outline_rounded,
                    selected: !isUp && current == DynamicsTabType.video,
                  ),
                  GlasmioPopUpMenuItem(
                    label: '专栏文章',
                    icon: Icons.article_outlined,
                    selected: !isUp && current == DynamicsTabType.article,
                  ),
                  const GlasmioPopUpMenuItem(
                    label: '发布动态',
                    icon: Icons.edit_outlined,
                  ),
                ],
                onSelected: (index) {
                  _setFeedMenuOpen(false);
                  switch (index) {
                    case 0:
                      _dynamicsController.setFeedType(DynamicsTabType.all);
                    case 1:
                      _dynamicsController.setFeedType(DynamicsTabType.video);
                    case 2:
                      _dynamicsController.setFeedType(DynamicsTabType.article);
                    case 3:
                      CreateDynPanel.onCreateDyn(context);
                  }
                },
                onDismiss: () => _setFeedMenuOpen(false),
              );
            }),
          ],
        ),
      ),
    );
  }
}
