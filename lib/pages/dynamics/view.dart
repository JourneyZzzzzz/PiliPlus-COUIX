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

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _compactProgress.dispose();
    super.dispose();
  }

  Widget _createDynamicBtn(GlasmioColors glasmio) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(22.0)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: glasmio.isDark ? 0.28 : 0.05),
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
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                iconSize: 21,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                style: const ButtonStyle(tapTargetSize: .shrinkWrap),
                tooltip: '全部动态 / 刷新',
                onPressed: () {
                  if (_dynamicsController.currentMid != -1) {
                    _dynamicsController.onSelectUp(-1);
                  } else {
                    _dynamicsController.animateToTop();
                  }
                },
                icon: Icon(
                  Icons.format_list_bulleted_rounded,
                  color: glasmio.content,
                ),
              ),
              IconButton(
                iconSize: 22,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                style: const ButtonStyle(tapTargetSize: .shrinkWrap),
                tooltip: '发布动态',
                onPressed: () => CreateDynPanel.onCreateDyn(context),
                icon: Icon(
                  Icons.filter_list_rounded,
                  color: glasmio.content,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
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
    final Widget scrollArea = SizedBox(
      width: isTop ? null : 68,
      height: isTop ? 82 : null,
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

    // Single lightweight feed (All dynamics / selected UP) without the legacy
    // 5-tab top bar — faster switching, lower memory, cleaner iOS 26/27 layout.
    Widget child = Obx(
      () => IndexedStack(
        index: _dynamicsController.isUpMode.value ? 1 : 0,
        children: const [
          DynamicsTabPage(dynamicsType: DynamicsTabType.all),
          DynamicsTabPage(dynamicsType: DynamicsTabType.up),
        ],
      ),
    );

    final bool topHandlesInset = upPanelPosition == .top;

    switch (upPanelPosition) {
      case .top:
        child = Column(
          children: [
            Padding(
              padding: EdgeInsets.only(top: totalHeaderHeight),
              child: upPanelPart(colorScheme, glasmio),
            ),
            Expanded(child: child),
          ],
        );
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
      backgroundColor: glasmio.groupedBackground,
      drawer: drawer,
      endDrawer: endDrawer,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 28.0,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.axis == Axis.vertical) {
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
            child: GlasmioHeaderInset(
              height: topHandlesInset ? 0.0 : totalHeaderHeight + 6.0,
              child: onBuild(child),
            ),
          ),
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: 16.0,
          right: 16.0,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: Row(
              spacing: 10.0,
              children: [
                ?leading,
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _compactProgress,
                    builder: (context, progress, _) => GlasmioLargeTitleHeader(
                      title: '动态',
                      compactProgress: progress,
                      onTitleTap: _dynamicsController.animateToTop,
                      hideTrailingWhenCompact: false,
                      trailing: actions,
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
}
