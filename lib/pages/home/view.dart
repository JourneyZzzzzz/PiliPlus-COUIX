import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends CommonPageState<HomePage>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  static const double _kHeaderHeight = 56.0;
  static const double _kBlurTail = 32.0;

  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();
  late List<Widget> _tabPages;
  late final AnimationController _menuController;
  bool _menuOpen = false;
  int _activeIndex = 0;

  // Header morphs in-place (Large Title -> compact floating glass capsule)
  // rather than shrinking viewport height, so do not adjust scroll position.
  @override
  bool get needsCorrection => false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabPages = _homeController.tabs.map((e) => e.page).toList();
    _activeIndex = _homeController.tabController.index;
    _homeController.tabController.addListener(_onTabChanged);
    _menuController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 180),
    );
  }

  @override
  void dispose() {
    _homeController.tabController.removeListener(_onTabChanged);
    _menuController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  void _onTabChanged() {
    final next = _homeController.tabController.index;
    if (next != _activeIndex && mounted) {
      setState(() => _activeIndex = next);
    }
  }

  void _setMenuOpen(bool open) {
    if (_menuOpen == open) return;
    _menuOpen = open;
    if (open) {
      if (enableFeedback) HapticFeedback.selectionClick();
      _menuController.forward();
    } else {
      _menuController.reverse();
    }
    if (mounted) setState(() {});
  }

  void _toggleMenu() {
    if (_homeController.tabs.length <= 1) {
      feedBack();
      _homeController.animateToTop();
      return;
    }
    _setMenuOpen(!_menuOpen);
  }

  void _selectChannel(int index) {
    feedBack();
    _setMenuOpen(false);
    if (index == _homeController.tabController.index) {
      _homeController.animateToTop();
    } else {
      _homeController.tabController.animateTo(index);
    }
  }

  static IconData _tabIcon(HomeTabType tab) => switch (tab) {
    HomeTabType.rcmd => Icons.auto_awesome_rounded,
    HomeTabType.hot => Icons.local_fire_department_rounded,
    HomeTabType.live => Icons.sensors_rounded,
    HomeTabType.rank => Icons.grid_view_rounded,
    HomeTabType.bangumi => Icons.live_tv_rounded,
    HomeTabType.cinema => Icons.movie_outlined,
  };

  @override
  bool onNotificationType1(UserScrollNotification notification) {
    if (_menuOpen) _setMenuOpen(false);
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (_menuOpen && notification is ScrollUpdateNotification) {
      if ((notification.scrollDelta ?? 0.0).abs() > 2.0) {
        _setMenuOpen(false);
      }
    }
    return super.onNotificationType2(notification);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final glasmio = GlasmioColors.of(context);
    final double topInset = MediaQuery.viewPaddingOf(context).top;
    final double staticHeaderHeight = topInset + _kHeaderHeight;

    final body = onBuild(
      tabBarView(
        controller: _homeController.tabController,
        children: _tabPages,
      ),
    );

    final Widget sampledFeed = GlasmioProgressiveTopBlur(
      blurHeight: staticHeaderHeight + _kBlurTail,
      child: GlasmioHeaderInset(
        height: staticHeaderHeight,
        child: body,
      ),
    );

    return GlasmioBackdropHost(
      sampledContent: sampledFeed,
      overlayContent: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: topInset + 6.0,
            left: 16.0,
            right: 16.0,
            height: 44.0,
            child: _buildMorphingHeader(glasmio),
          ),
          _buildChannelDropdownOverlay(glasmio, topInset),
        ],
      ),
    );
  }

  Widget _buildMorphingHeader(GlasmioColors glasmio) {
    final HomeTabType currentTab =
        _homeController.tabs[_activeIndex.clamp(
          0,
          _homeController.tabs.length - 1,
        )];
    final bool hasMultipleTabs = _homeController.tabs.length > 1;
    final bool showRightControls = !_mainController.useSideBar;

    Widget buildHeaderRow(double compactT) {
      final double expandedOpacity = (1.0 - compactT * 1.9).clamp(0.0, 1.0);
      final double compactOpacity = ((compactT - 0.22) * 1.65).clamp(0.0, 1.0);

      final Widget largeTitleTrigger = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleMenu,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                currentTab.label,
                style: TextStyle(
                  fontSize: 28.0,
                  height: 1.08,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w700,
                  color: glasmio.content,
                ),
              ),
              if (hasMultipleTabs) ...[
                const SizedBox(width: 4.0),
                AnimatedBuilder(
                  animation: _menuController,
                  builder: (_, child) => Transform.rotate(
                    angle: _menuController.value * math.pi,
                    child: child,
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22.0,
                    color: glasmio.secondaryContent,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      final Widget compactGlassPill = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(20.0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: glasmio.isDark ? 0.28 : 0.06,
              ),
              blurRadius: 12.0,
              spreadRadius: -2.0,
              offset: const Offset(0.0, 3.0),
            ),
          ],
        ),
        child: SizedBox(
          height: 40.0,
          child: GlasmioSurface(
            cornerRadius: 20.0,
            material: GlasmioMaterialPreset.regularSmall,
            pressProgress: _menuOpen ? 0.7 : 0.0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleMenu,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      currentTab.label,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: glasmio.content,
                      ),
                    ),
                    if (hasMultipleTabs) ...[
                      const SizedBox(width: 2.0),
                      AnimatedBuilder(
                        animation: _menuController,
                        builder: (_, child) => Transform.rotate(
                          angle: _menuController.value * math.pi,
                          child: child,
                        ),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18.0,
                          color: glasmio.secondaryContent,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (expandedOpacity > 0.01)
                IgnorePointer(
                  ignoring: expandedOpacity < 0.35,
                  child: Opacity(
                    opacity: expandedOpacity,
                    child: largeTitleTrigger,
                  ),
                ),
              if (compactOpacity > 0.01)
                IgnorePointer(
                  ignoring: compactOpacity < 0.35,
                  child: Opacity(
                    opacity: compactOpacity,
                    child: compactGlassPill,
                  ),
                ),
            ],
          ),
          const Spacer(),
          if (showRightControls && expandedOpacity > 0.01)
            IgnorePointer(
              ignoring: expandedOpacity < 0.4,
              child: Opacity(
                opacity: expandedOpacity,
                child: Transform.scale(
                  scale: 0.88 + 0.12 * expandedOpacity,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      msgBadge(_mainController),
                      const SizedBox(width: 8.0),
                      userAvatar(
                        colorScheme: _colorScheme,
                        mainController: _mainController,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }

    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return Obx(
          () => buildHeaderRow((barOffset.value / 28.0).clamp(0.0, 1.0)),
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return Obx(
          () => TweenAnimationBuilder<double>(
            tween: Tween<double>(end: showTopBar.value ? 0.0 : 1.0),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            builder: (_, t, _) => buildHeaderRow(t),
          ),
        );
      }
    }
    return buildHeaderRow(0.0);
  }

  Widget _buildChannelDropdownOverlay(GlasmioColors glasmio, double topInset) {
    return AnimatedBuilder(
      animation: _menuController,
      builder: (context, _) {
        final double v = _menuController.value;
        if (v <= 0.001) {
          return const SizedBox.shrink();
        }
        final double scaleT = Curves.easeOutBack.transform(v).clamp(0.0, 1.04);
        final double opacityT = Curves.easeOut.transform((v * 1.4).clamp(0.0, 1.0));
        final double scale = 0.72 + 0.28 * scaleT;

        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _setMenuOpen(false),
              child: const SizedBox.expand(),
            ),
            Positioned(
              top: topInset + 54.0,
              left: 16.0,
              child: Opacity(
                opacity: opacityT,
                child: Transform.scale(
                  alignment: Alignment.topLeft,
                  scale: scale,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(28.0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: glasmio.isDark ? 0.42 : 0.12,
                          ),
                          blurRadius: 28.0,
                          spreadRadius: -4.0,
                          offset: const Offset(0.0, 12.0),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: 196.0,
                      child: GlasmioSurface(
                        cornerRadius: 28.0,
                        material: GlasmioMaterialPreset.regularMedium,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (
                                  int i = 0;
                                  i < _homeController.tabs.length;
                                  i++
                                ) ...[
                                  _buildChannelMenuItem(
                                    tab: _homeController.tabs[i],
                                    selected: i == _activeIndex,
                                    glasmio: glasmio,
                                    onTap: () => _selectChannel(i),
                                  ),
                                  if (i < _homeController.tabs.length - 1)
                                    Divider(
                                      height: 0.5,
                                      thickness: 0.5,
                                      indent: 44.0,
                                      endIndent: 16.0,
                                      color: glasmio.separator.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChannelMenuItem({
    required HomeTabType tab,
    required bool selected,
    required GlasmioColors glasmio,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(18.0)),
      child: SizedBox(
        height: 46.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              SizedBox(
                width: 22.0,
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 18.0,
                        color: glasmio.content,
                      )
                    : null,
              ),
              Icon(
                _tabIcon(tab),
                size: 19.0,
                color: selected ? glasmio.content : glasmio.secondaryContent,
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.0,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: glasmio.content,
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

Widget userAvatar({
  required ColorScheme colorScheme,
  required MainController mainController,
}) {
  return Semantics(
    label: '我的',
    child: Obx(
      () {
        if (mainController.accountService.isLogin.value) {
          return GlasmioGlassButton.icon(
            size: 40.0,
            semanticLabel: '我的',
            onTap: mainController.toMinePage,
            child: Stack(
              clipBehavior: .none,
              alignment: Alignment.center,
              children: [
                NetworkImgLayer(
                  type: .avatar,
                  width: 32,
                  height: 32,
                  src: mainController.accountService.face.value,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Obx(
                    () => MineController.anonymity.value
                        ? IgnorePointer(
                            child: Container(
                              padding: const .all(2),
                              decoration: BoxDecoration(
                                shape: .circle,
                                color: colorScheme.secondaryContainer,
                              ),
                              child: Icon(
                                size: 12,
                                MdiIcons.incognito,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          );
        }
        return GlasmioGlassButton.icon(
          size: 40.0,
          semanticLabel: '点击登录',
          onTap: mainController.toMinePage,
          child: Icon(
            Icons.person_rounded,
            size: 20,
            color: colorScheme.primary,
          ),
        );
      },
    ),
  );
}

Widget msgBadge(MainController mainController) {
  return Obx(
    () {
      if (mainController.accountService.isLogin.value) {
        final count = mainController.msgUnReadCount.value;
        final isNumBadge = mainController.msgBadgeMode == .number;
        return GlasmioGlassButton.icon(
          size: 40.0,
          semanticLabel: '消息',
          onTap: () {
            mainController
              ..clearUnreadMsg()
              ..lastCheckUnreadAt = DateTime.now().millisecondsSinceEpoch;
            Get.toNamed('/whisper');
          },
          child: Badge(
            isLabelVisible:
                mainController.msgBadgeMode != .hidden && count != null,
            alignment: isNumBadge
                ? const Alignment(0.0, -0.85)
                : const Alignment(1.0, -0.85),
            label: isNumBadge && count != null ? Text(count) : null,
            child: const Icon(Icons.notifications_none_rounded, size: 20),
          ),
        );
      }
      return const SizedBox.shrink();
    },
  );
}
