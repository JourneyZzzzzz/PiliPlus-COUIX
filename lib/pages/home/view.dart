import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass.dart';
import 'package:PiliPlus/common/widgets/scroll_header_inset.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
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
  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();
  late final List<Widget> _tabWidgets = _homeController.tabs
      .map((e) => Tab(text: e.label))
      .toList(growable: false);
  late final List<Widget> _tabPages = _homeController.tabs
      .map((e) => e.page)
      .toList(growable: false);

  @override
  bool get needsCorrection => _homeController.hideTopBar;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  Widget _buildTabBar(bool dark) {
    if (_homeController.tabs.length <= 1) {
      return const SizedBox(height: 6);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 10),
      child: SizedBox(
        height: 40,
        width: double.infinity,
        child: TabBar(
          controller: _homeController.tabController,
          tabs: _tabWidgets,
          isScrollable: true,
          dividerColor: Colors.transparent,
          dividerHeight: 0,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.symmetric(vertical: 3),
          labelPadding: const EdgeInsets.symmetric(horizontal: 14),
          labelColor: _colorScheme.primary,
          unselectedLabelColor: _colorScheme.onSurfaceVariant,
          labelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
          ),
          indicator: BoxDecoration(
            color: dark
                ? Colors.white.withValues(alpha: .15)
                : Colors.white.withValues(alpha: .92),
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? .18 : .90),
              width: .6,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .20 : .05),
                blurRadius: 10,
                spreadRadius: -2,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          splashBorderRadius: const BorderRadius.all(Radius.circular(18)),
          tabAlignment: TabAlignment.center,
          onTap: (_) {
            feedBack();
            if (!_homeController.tabController.indexIsChanging) {
              _homeController.animateToTop();
            }
          },
        ),
      ),
    );
  }

  Widget _buildCollapsibleToolbar(Widget toolbar) {
    if (!_homeController.hideTopBar) {
      return toolbar;
    }
    if (_mainController.barOffset case final offset?) {
      return Obx(() {
        final factor =
            ((Style.topBarHeight - offset.value) / Style.topBarHeight)
                .clamp(0.0, 1.0);
        if (factor <= 0.0) return const SizedBox.shrink();
        if (factor >= 1.0) return toolbar;
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: factor,
            child: toolbar,
          ),
        );
      });
    }
    if (_homeController.showTopBar case final visible?) {
      return Obx(
        () => TweenAnimationBuilder<double>(
          tween: Tween(end: visible.value ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          child: toolbar,
          builder: (context, factor, child) {
            if (factor <= 0.0) return const SizedBox.shrink();
            if (factor >= 1.0) return child!;
            return ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: factor,
                child: child,
              ),
            );
          },
        ),
      );
    }
    return toolbar;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dark = _colorScheme.brightness == Brightness.dark;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final tabBar = _buildTabBar(dark);
    final body = onBuild(tabBarView(
      controller: _homeController.tabController,
      children: _tabPages,
    ));
    final hasToolbar =
        !_mainController.useSideBar && MediaQuery.isPortraitOf(context);
    final toolbar = hasToolbar ? _buildCollapsibleToolbar(customAppBar()) : null;
    final tabBarHeight = _homeController.tabs.length > 1 ? 52.0 : 6.0;
    final baseHeaderHeight = topInset + tabBarHeight;
    final staticInsetHeight =
        baseHeaderHeight + (hasToolbar ? Style.topBarHeight : 0.0);

    final insetBody = ScrollHeaderInset(height: staticInsetHeight, child: body);
    final Widget defocusedBody;
    if (hasToolbar && _homeController.hideTopBar) {
      if (_mainController.barOffset case final offset?) {
        defocusedBody = Obx(
          () => TopDefocusBlur(
            blurHeight:
                baseHeaderHeight +
                (Style.topBarHeight - offset.value).clamp(0.0, Style.topBarHeight),
            child: insetBody,
          ),
        );
      } else if (_homeController.showTopBar case final visible?) {
        defocusedBody = Obx(
          () => TweenAnimationBuilder<double>(
            tween: Tween(
              end: visible.value
                  ? baseHeaderHeight + Style.topBarHeight
                  : baseHeaderHeight,
            ),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            child: insetBody,
            builder: (context, h, child) =>
                TopDefocusBlur(blurHeight: h, child: child!),
          ),
        );
      } else {
        defocusedBody = TopDefocusBlur(
          blurHeight: staticInsetHeight,
          child: insetBody,
        );
      }
    } else {
      defocusedBody = TopDefocusBlur(
        blurHeight: staticInsetHeight,
        child: insetBody,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        defocusedBody,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?toolbar,
                tabBar,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget customAppBar() {
    const padding = EdgeInsets.fromLTRB(14, 6, 14, 0);
    final dark = _colorScheme.brightness == Brightness.dark;
    final glassFill = dark
        ? const Color(0xFF1F2026).withValues(alpha: .68)
        : Colors.white.withValues(alpha: .74);
    final glassBorder = Colors.white.withValues(alpha: dark ? .14 : .86);
    final child = Row(
      children: [
        searchBar(glassFill, glassBorder),
        const SizedBox(width: 6),
        msgBadge(
          _mainController,
          toolbarColor: glassFill,
          borderColor: glassBorder,
        ),
        Obx(() => IconButton(
          tooltip: '我的',
          onPressed: _mainController.toMinePage,
          style: _toolbarStyle(glassFill, glassBorder),
          icon: Icon(_mainController.accountService.isLogin.value && MineController.anonymity.value
              ? MdiIcons.incognito
              : Icons.person_outline_rounded),
        )),
      ],
    );
    return Container(
      height: Style.topBarHeight,
      padding: padding,
      child: child,
    );
  }

  Widget searchBar(Color glassFill, Color glassBorder) {
    const borderRadius = BorderRadius.all(Radius.circular(25));
    return Expanded(
      child: SizedBox(
        height: 44,
        child: Material(
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius,
            side: BorderSide(color: glassBorder, width: .8),
          ),
          color: glassFill,
          child: InkWell(
            borderRadius: borderRadius,
            splashColor: _colorScheme.primaryContainer.withValues(
              alpha: 0.3,
            ),
            onTap: () => Get.toNamed(
              '/search',
              parameters: _homeController.enableSearchWord
                  ? {'hintText': _homeController.defaultSearch.value}
                  : null,
            ),
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(
                  Icons.search_outlined,
                  color: _colorScheme.onSecondaryContainer,
                  semanticLabel: '搜索',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Obx(
                    () => Text(
                      _homeController.defaultSearch.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _colorScheme.outline),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
              ],
            ),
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
    label: "我的",
    child: Obx(
      () {
        if (mainController.accountService.isLogin.value) {
          return Stack(
            clipBehavior: .none,
            children: [
              NetworkImgLayer(
                type: .avatar,
                width: 34,
                height: 34,
                src: mainController.accountService.face.value,
              ),
              Positioned.fill(
                child: Material(
                  type: .transparency,
                  child: InkWell(
                    onTap: mainController.toMinePage,
                    splashColor: colorScheme.primaryContainer.withValues(
                      alpha: 0.3,
                    ),
                    customBorder: const CircleBorder(),
                  ),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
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
                              size: 14,
                              MdiIcons.incognito,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
        }
        return SizedBox(
          width: 38,
          height: 38,
          child: IconButton(
            tooltip: '点击登录',
            style: IconButton.styleFrom(
              padding: .zero,
              backgroundColor: colorScheme.onInverseSurface,
            ),
            onPressed: mainController.toMinePage,
            icon: Icon(
              Icons.person_rounded,
              size: 22,
              color: colorScheme.primary,
            ),
          ),
        );
      },
    ),
  );
}

ButtonStyle _toolbarStyle(Color surface, [Color? borderColor]) =>
    IconButton.styleFrom(
      backgroundColor: surface,
      fixedSize: const Size.square(40),
      iconSize: 22,
      padding: EdgeInsets.zero,
      shape: CircleBorder(
        side: borderColor == null
            ? BorderSide.none
            : BorderSide(color: borderColor, width: .8),
      ),
    );

Widget msgBadge(
  MainController mainController, {
  Color? toolbarColor,
  Color? borderColor,
}) {
  return Obx(() {
    final loggedIn = mainController.accountService.isLogin.value;
    final count = mainController.msgUnReadCount.value;
    final isNumBadge = mainController.msgBadgeMode == .number;
    return IconButton(
      tooltip: '消息',
      style: toolbarColor == null
          ? null
          : _toolbarStyle(toolbarColor, borderColor),
      onPressed: () {
        if (!loggedIn) {
          Get.toNamed('/loginPage');
          return;
        }
        mainController
          ..clearUnreadMsg()
          ..lastCheckUnreadAt = DateTime.now().millisecondsSinceEpoch;
        Get.toNamed('/whisper');
      },
      icon: Badge(
        isLabelVisible: loggedIn && mainController.msgBadgeMode != .hidden && count != null,
        alignment: isNumBadge
            ? const Alignment(0.0, -0.85)
            : const Alignment(1.0, -0.85),
        label: isNumBadge && count != null ? Text(count) : null,
        child: const Icon(Icons.chat_bubble_outline_rounded),
      ),
    );
  });
}
