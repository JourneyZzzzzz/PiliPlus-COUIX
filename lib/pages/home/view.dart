import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/custom_height_widget.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/glasmio/glasmio.dart';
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
  late List<Widget> _tabPages;

  @override
  bool get needsCorrection => _homeController.hideTopBar;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabPages = _homeController.tabs.map((e) => e.page).toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  Widget _buildTabBar(GlasmioColors glasmio) {
    if (_homeController.tabs.length <= 1) {
      return const SizedBox(height: 6);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: glasmio.isDark ? 0.28 : 0.05,
              ),
              blurRadius: 12,
              spreadRadius: -2,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: SizedBox(
          height: 40,
          width: double.infinity,
          child: GlasmioSurface(
            cornerRadius: 20,
            material: GlasmioMaterialPreset.regularSmall,
            child: TabBar(
              controller: _homeController.tabController,
              tabs: _homeController.tabs
                  .map(
                    (e) => Tab(
                      height: 32,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(e.label),
                      ),
                    ),
                  )
                  .toList(),
              isScrollable: true,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              dividerColor: Colors.transparent,
              dividerHeight: 0,
              labelPadding: const EdgeInsets.symmetric(horizontal: 2),
              indicator: BoxDecoration(
                color: glasmio.isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.black.withValues(alpha: 0.065),
                borderRadius: const BorderRadius.all(Radius.circular(16)),
              ),
              labelColor: glasmio.content,
              unselectedLabelColor: glasmio.secondaryContent,
              labelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              splashBorderRadius: const BorderRadius.all(Radius.circular(16)),
              tabAlignment: TabAlignment.center,
              onTap: (_) {
                feedBack();
                if (!_homeController.tabController.indexIsChanging) {
                  _homeController.animateToTop();
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final glasmio = GlasmioColors.of(context);
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final tabBar = _buildTabBar(glasmio);
    final body = onBuild(
      tabBarView(
        controller: _homeController.tabController,
        children: _tabPages,
      ),
    );

    final hasToolbar =
        !_mainController.useSideBar && MediaQuery.isPortraitOf(context);
    final toolbar = hasToolbar ? customAppBar() : null;
    final tabBarHeight = _homeController.tabs.length > 1 ? 50.0 : 6.0;
    final baseHeaderHeight = topInset + tabBarHeight;
    final staticHeaderHeight =
        baseHeaderHeight + (hasToolbar ? Style.topBarHeight : 0.0);
    // Extend progressive defocus 34dp below the header so blur holds 100% behind
    // the floating controls and fades smoothly into the feed underneath.
    const double blurTail = 34.0;

    final insetBody = GlasmioHeaderInset(
      height: staticHeaderHeight,
      child: body,
    );

    final Widget sampledFeed;
    if (hasToolbar && _homeController.hideTopBar) {
      if (_mainController.barOffset case final offset?) {
        sampledFeed = Obx(
          () => GlasmioProgressiveTopBlur(
            blurHeight:
                baseHeaderHeight +
                blurTail +
                (Style.topBarHeight - offset.value).clamp(
                  0.0,
                  Style.topBarHeight,
                ),
            child: insetBody,
          ),
        );
      } else if (_homeController.showTopBar case final visible?) {
        sampledFeed = Obx(
          () => TweenAnimationBuilder<double>(
            tween: Tween<double>(
              end:
                  (visible.value
                      ? baseHeaderHeight + Style.topBarHeight
                      : baseHeaderHeight) +
                  blurTail,
            ),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: insetBody,
            builder: (context, h, child) => GlasmioProgressiveTopBlur(
              blurHeight: h,
              child: child!,
            ),
          ),
        );
      } else {
        sampledFeed = GlasmioProgressiveTopBlur(
          blurHeight: staticHeaderHeight + blurTail,
          child: insetBody,
        );
      }
    } else {
      sampledFeed = GlasmioProgressiveTopBlur(
        blurHeight: staticHeaderHeight + blurTail,
        child: insetBody,
      );
    }

    // Two-slot GlasmioBackdropHost (docs/backdrop.md):
    // sampledContent = live scrolling feed + progressive top blur;
    // overlayContent = floating Liquid Glass search pill, 44x44 orbs & tabs.
    return GlasmioBackdropHost(
      sampledContent: sampledFeed,
      overlayContent: Align(
        alignment: Alignment.topCenter,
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
    );
  }

  Widget customAppBar() {
    const padding = EdgeInsets.fromLTRB(16, 6, 16, 0);
    final child = Row(
      children: [
        searchBar(),
        const SizedBox(width: 8),
        msgBadge(_mainController),
        const SizedBox(width: 8),
        userAvatar(colorScheme: _colorScheme, mainController: _mainController),
      ],
    );
    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return Obx(
          () {
            final offset = barOffset.value.clamp(0.0, Style.topBarHeight);
            final remaining = (Style.topBarHeight - offset).clamp(
              0.0,
              Style.topBarHeight,
            );
            return ClipRect(
              child: CustomHeightWidget(
                offset: Offset(0, -offset),
                height: remaining,
                child: Padding(
                  padding: padding,
                  child: child,
                ),
              ),
            );
          },
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return Obx(() {
          final showSearchBar = showTopBar.value;
          return ClipRect(
            child: AnimatedOpacity(
              opacity: showSearchBar ? 1 : 0,
              duration: const Duration(milliseconds: 240),
              child: AnimatedContainer(
                curve: Curves.easeInOutCubicEmphasized,
                duration: const Duration(milliseconds: 380),
                height: showSearchBar ? Style.topBarHeight : 0,
                padding: padding,
                child: child,
              ),
            ),
          );
        });
      }
    }
    return Container(
      height: Style.topBarHeight,
      padding: padding,
      child: child,
    );
  }

  Widget searchBar() {
    final glasmio = GlasmioColors.of(context);
    return Expanded(
      child: GlasmioGlassButton(
        height: GlasmioSpacing.headerButtonSize,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        semanticLabel: '搜索',
        onTap: () => Get.toNamed(
          '/search',
          parameters: _homeController.enableSearchWord
              ? {'hintText': _homeController.defaultSearch.value}
              : null,
        ),
        child: Row(
          children: [
            Icon(
              Icons.search_rounded,
              size: 20,
              color: glasmio.secondaryContent,
              semanticLabel: '搜索',
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(
                () => Text(
                  _homeController.defaultSearch.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    color: glasmio.secondaryContent,
                  ),
                ),
              ),
            ),
          ],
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
            size: GlasmioSpacing.headerButtonSize,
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
          size: GlasmioSpacing.headerButtonSize,
          semanticLabel: '点击登录',
          onTap: mainController.toMinePage,
          child: Icon(
            Icons.person_rounded,
            size: 22,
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
          size: GlasmioSpacing.headerButtonSize,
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
            child: const Icon(Icons.notifications_none_rounded, size: 22),
          ),
        );
      }
      return const SizedBox.shrink();
    },
  );
}
