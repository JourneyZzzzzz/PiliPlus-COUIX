import 'package:PiliPlus/common/skeleton/video_card_v.dart';
import 'package:PiliPlus/common/sliver_single_child_delegate.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_v.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/rcmd/controller.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class RcmdPage extends StatefulWidget {
  const RcmdPage({super.key});

  @override
  State<RcmdPage> createState() => _RcmdPageState();
}

class _RcmdPageState extends State<RcmdPage>
    with AutomaticKeepAliveClientMixin {
  final controller = Get.put(RcmdController());

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = ColorScheme.of(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final bool isLandscape = GlasmioAdaptivePolicy.isLandscape(screenSize);
    final double hInset = GlasmioAdaptivePolicy.horizontalInset(screenSize);
    final double availWidth =
        (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
    final double sidePad = GlasmioAdaptivePolicy.readableHorizontalMargin(
      availWidth,
      baseInset: hInset,
      maxContentWidth: GlasmioAdaptivePolicy.multiColumnFeedMaxWidth,
    );
    const double crossSpacing = 12.0;

    final child = ListenableBuilder(
      listenable: Listenable.merge([
        GlobalData().homeFeedColumns,
        GlasmioAdaptivePolicy.hardwareVersion,
      ]),
      builder: (context, _) {
        final int preferredCols = GlobalData().homeFeedColumns.value;
        final int cols = GlasmioAdaptivePolicy.feedGridColumns(
          Size(availWidth, screenSize.height),
          screenSize: screenSize,
          preferredColumns: preferredCols,
        );
        final gridDelegate = SliverGridDelegateWithFixedColumnsAndRatio(
          crossAxisCount: cols,
          mainAxisSpacing: 14,
          crossAxisSpacing: crossSpacing,
          childAspectRatio: Style.aspectRatio,
          mainAxisExtent: MediaQuery.textScalerOf(context).scale(68),
        );
        return refreshIndicator(
          key: controller.refreshKey,
          onRefresh: controller.onRefresh,
          child: CustomScrollView(
            cacheExtent: 640.0,
            controller: controller.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(
                  top: GlasmioHeaderInset.of(context) + Style.cardSpace,
                  left: viewPad.left + sidePad,
                  right: viewPad.right + sidePad,
                  bottom: (isLandscape ? 32.0 : 100.0) + viewPad.bottom,
                ),
                sliver: Obx(
                  () => _buildBody(
                    colorScheme,
                    controller.loadingState.value,
                    gridDelegate,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (PlatformUtils.isDesktop && Pref.showRefreshFAB) {
      return ScaffoldLayout(
        body: child,
        fab: Padding(
          padding: const .only(
            right: kFloatingActionButtonMargin,
            bottom: 80 + kFloatingActionButtonMargin,
          ),
          child: FloatingActionButton(
            tooltip: '刷新',
            onPressed: controller.toTopAndRefresh,
            backgroundColor: colorScheme.secondaryContainer,
            foregroundColor: colorScheme.onSecondaryContainer,
            child: const Icon(Icons.refresh),
          ),
        ),
      );
    }
    return child;
  }

  Widget _buildBody(
    ColorScheme colorScheme,
    LoadingState<List<dynamic>?> loadingState,
    SliverGridDelegate gridDelegate,
  ) {
    return switch (loadingState) {
      Loading() => _buildSkeleton(gridDelegate),
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemBuilder: (context, index) {
                  if (index >= response.length - 4) {
                    controller.onLoadMore();
                  }
                  if (controller.lastRefreshAt != null) {
                    if (controller.lastRefreshAt == index) {
                      final glasmio = GlasmioColors.of(context);
                      return GestureDetector(
                        onTap: () => controller
                          ..animateToTop()
                          ..showRefresh(),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: ShapeDecoration(
                            color: glasmio.isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.black.withValues(alpha: 0.035),
                            shape: GlasmioShapes.continuous(
                              14.0,
                              side: BorderSide(
                                color: glasmio.separator.withValues(
                                  alpha: glasmio.isDark ? 0.25 : 0.45,
                                ),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6.0,
                            children: [
                              Icon(
                                Icons.refresh_rounded,
                                size: 22.0,
                                color: glasmio.secondaryContent,
                              ),
                              Text(
                                '上次看到这里\n点击刷新',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.0,
                                  height: 1.4,
                                  color: glasmio.secondaryContent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final actualIndex = index > controller.lastRefreshAt!
                        ? index - 1
                        : index;
                    return VideoCardV(
                      videoItem: response[actualIndex],
                      onRemove: () {
                        if (controller.lastRefreshAt != null &&
                            actualIndex < controller.lastRefreshAt!) {
                          controller.lastRefreshAt =
                              controller.lastRefreshAt! - 1;
                        }
                        controller.loadingState
                          ..value.data!.removeAt(actualIndex)
                          ..refresh();
                      },
                    );
                  } else {
                    return VideoCardV(
                      videoItem: response[index],
                      onRemove: () => controller.loadingState
                        ..value.data!.removeAt(index)
                        ..refresh(),
                    );
                  }
                },
                itemCount: controller.lastRefreshAt != null
                    ? response.length + 1
                    : response.length,
              )
            : HttpError(onReload: controller.onReload),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: controller.onReload,
      ),
    };
  }

  Widget _buildSkeleton(SliverGridDelegate gridDelegate) =>
      SliverGrid(
        gridDelegate: gridDelegate,
        delegate: const SliverSingleChildDelegate(
          count: 10,
          child: VideoCardVSkeleton(),
        ),
      );
}
