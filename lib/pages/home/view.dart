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
    with AutomaticKeepAliveClientMixin {
  static const double _kHeaderHeight = 56.0;
  static const double _kBlurTail = 32.0;

  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();
  final GlobalKey<GlasmioPopUpMenuState> _menuKey =
      GlobalKey<GlasmioPopUpMenuState>();
  final ValueNotifier<double> _menuProgress = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _scrollCompact = ValueNotifier<double>(0.0);

  late List<Widget> _tabPages;
  bool _menuOpen = false;
  int _activeIndex = 0;

  // Title drag state: supports both pull-down scrub into GlasmioPopUpMenu and
  // quick horizontal swipe directly on the channel title/pill.
  Offset? _titleDragStart;
  Offset? _titleDragLast;
  bool _titleDragOpenedMenu = false;
  bool _titleDragSwipedHorizontal = false;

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
    _homeController.tabController.animation?.addListener(_onTabAnimation);
  }

  @override
  void dispose() {
    _homeController.tabController.animation?.removeListener(_onTabAnimation);
    _homeController.tabController.removeListener(_onTabChanged);
    _menuProgress.dispose();
    _scrollCompact.dispose();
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

  void _onTabAnimation() {
    final anim = _homeController.tabController.animation;
    if (anim == null || _homeController.tabs.isEmpty) return;
    final int rounded = anim.value.round().clamp(
      0,
      _homeController.tabs.length - 1,
    );
    if (rounded != _activeIndex && mounted) {
      setState(() => _activeIndex = rounded);
    }
  }

  void _setMenuOpen(bool open) {
    if (_menuOpen == open) return;
    _menuOpen = open;
    if (open && enableFeedback) {
      HapticFeedback.selectionClick();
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

  void _onTitlePanStart(DragStartDetails details) {
    if (_homeController.tabs.length <= 1) return;
    _titleDragStart = details.globalPosition;
    _titleDragLast = details.globalPosition;
    _titleDragOpenedMenu = _menuOpen;
    _titleDragSwipedHorizontal = false;
  }

  void _onTitlePanUpdate(DragUpdateDetails details) {
    final start = _titleDragStart;
    if (start == null || _homeController.tabs.length <= 1) return;
    _titleDragLast = details.globalPosition;
    final Offset delta = details.globalPosition - start;

    if (_titleDragOpenedMenu) {
      _menuKey.currentState?.updateExternalPointer(details.globalPosition);
      return;
    }

    // Pulling downward on the channel title opens GlasmioPopUpMenu immediately
    // and enters live finger-scrub selection in one continuous gesture.
    if (delta.dy > 8.0 && delta.dy >= delta.dx.abs() * 0.75) {
      _titleDragOpenedMenu = true;
      _setMenuOpen(true);
      _menuKey.currentState?.updateExternalPointer(details.globalPosition);
      return;
    }

    // Swiping horizontally on the channel title steps directly to prev/next tab.
    if (!_titleDragSwipedHorizontal &&
        delta.dx.abs() > 28.0 &&
        delta.dx.abs() > delta.dy.abs() * 1.4) {
      _titleDragSwipedHorizontal = true;
      final int step = delta.dx < 0 ? 1 : -1;
      final int next = (_homeController.tabController.index + step).clamp(
        0,
        _homeController.tabs.length - 1,
      );
      if (next != _homeController.tabController.index) {
        if (enableFeedback) HapticFeedback.selectionClick();
        _homeController.tabController.animateTo(next);
      }
    }
  }

  void _onTitlePanEnd(DragEndDetails details) {
    if (_titleDragOpenedMenu) {
      final Offset releasePos = _titleDragLast ?? _titleDragStart ?? Offset.zero;
      final bool selected =
          _menuKey.currentState?.commitExternalPointer(releasePos) ?? false;
      if (!selected && _menuOpen) {
        _setMenuOpen(false);
      }
    }
    _titleDragStart = null;
    _titleDragLast = null;
    _titleDragOpenedMenu = false;
    _titleDragSwipedHorizontal = false;
  }

  void _onTitlePanCancel() {
    if (_titleDragOpenedMenu) {
      _menuKey.currentState?.cancelExternalPointer();
    }
    _titleDragStart = null;
    _titleDragLast = null;
    _titleDragOpenedMenu = false;
    _titleDragSwipedHorizontal = false;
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
    if (notification.metrics.axis == Axis.vertical) {
      final double next = (notification.metrics.pixels / 18.0).clamp(0.0, 1.0);
      if ((next - _scrollCompact.value).abs() > 0.01) {
        _scrollCompact.value = next;
      }
    }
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
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final double topInset = viewPad.top;
    final double hInset = GlasmioAdaptivePolicy.horizontalInset(screenSize);
    final double leftPad = viewPad.left + hInset;
    final double rightPad = viewPad.right + hInset;
    final double staticHeaderHeight = topInset + _kHeaderHeight;

    final body = onBuild(
      tabBarView(
        controller: _homeController.tabController,
        children: _tabPages,
      ),
    );

    final Widget sampledFeed = ColoredBox(
      color: glasmio.systemBackground,
      child: GlasmioProgressiveTopBlur(
        blurHeight: staticHeaderHeight + _kBlurTail,
        backgroundColor: glasmio.systemBackground,
        child: GlasmioHeaderInset(
          height: staticHeaderHeight,
          child: body,
        ),
      ),
    );

    return GlasmioBackdropHost(
      sampledContent: sampledFeed,
      overlayContent: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: topInset + 6.0,
            left: leftPad,
            right: rightPad,
            height: 44.0,
            child: _buildMorphingHeader(glasmio),
          ),
          GlasmioPopUpMenu(
            key: _menuKey,
            visible: _menuOpen,
            anchorTop: topInset + 52.0,
            anchorLeft: leftPad,
            width: 212.0,
            itemHeight: 46.0,
            onProgressChanged: (v) => _menuProgress.value = v,
            items: [
              for (int i = 0; i < _homeController.tabs.length; i++)
                GlasmioPopUpMenuItem(
                  label: _homeController.tabs[i].label,
                  icon: _tabIcon(_homeController.tabs[i]),
                  selected: i == _activeIndex,
                ),
            ],
            onSelected: _selectChannel,
            onDismiss: () => _setMenuOpen(false),
          ),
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
      return GlasmioLargeTitleHeader(
        title: currentTab.label,
        compactProgress: compactT,
        onTitleTap: _toggleMenu,
        onTitlePanStart: hasMultipleTabs ? _onTitlePanStart : null,
        onTitlePanUpdate: hasMultipleTabs ? _onTitlePanUpdate : null,
        onTitlePanEnd: hasMultipleTabs ? _onTitlePanEnd : null,
        onTitlePanCancel: hasMultipleTabs ? _onTitlePanCancel : null,
        pressHighlight: _menuOpen,
        expandedTitleTrailing: hasMultipleTabs
            ? ValueListenableBuilder<double>(
                valueListenable: _menuProgress,
                builder: (_, v, child) => Transform.rotate(
                  angle: v * math.pi,
                  child: child,
                ),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 22.0,
                  color: glasmio.secondaryContent,
                ),
              )
            : null,
        compactTitleTrailing: hasMultipleTabs
            ? ValueListenableBuilder<double>(
                valueListenable: _menuProgress,
                builder: (_, v, child) => Transform.rotate(
                  angle: v * math.pi,
                  child: child,
                ),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18.0,
                  color: glasmio.secondaryContent,
                ),
              )
            : null,
        trailing: showRightControls
            ? userAvatar(
                colorScheme: _colorScheme,
                mainController: _mainController,
              )
            : null,
      );
    }

    if (_menuOpen) {
      return Align(
        alignment: Alignment.centerRight,
        child: showRightControls
            ? userAvatar(
                colorScheme: _colorScheme,
                mainController: _mainController,
              )
            : const SizedBox.shrink(),
      );
    }

    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return ValueListenableBuilder<double>(
          valueListenable: _scrollCompact,
          builder: (_, scrollT, _) => Obx(
            () => buildHeaderRow(
              math.max(scrollT, (barOffset.value / 24.0).clamp(0.0, 1.0)),
            ),
          ),
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return ValueListenableBuilder<double>(
          valueListenable: _scrollCompact,
          builder: (_, scrollT, _) => Obx(
            () => TweenAnimationBuilder<double>(
              tween: Tween<double>(end: showTopBar.value ? scrollT : 1.0),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (_, t, _) => buildHeaderRow(t),
            ),
          ),
        );
      }
    }
    return ValueListenableBuilder<double>(
      valueListenable: _scrollCompact,
      builder: (_, scrollT, _) => buildHeaderRow(scrollT),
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
            size: 42.0,
            semanticLabel: '我的',
            onTap: mainController.toMinePage,
            child: Stack(
              clipBehavior: .none,
              alignment: Alignment.center,
              children: [
                NetworkImgLayer(
                  type: .avatar,
                  width: 34,
                  height: 34,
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
