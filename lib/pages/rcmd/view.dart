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
import 'package:PiliPlus/utils/foldable_utils.dart';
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

  SliverGridDelegateWithExtentAndRatio? _cachedDelegate;
  int? _cachedFixedCols;
  double? _cachedMainAxisExtent;

  @override
  bool get wantKeepAlive => true;

  SliverGridDelegateWithExtentAndRatio _resolveGridDelegate(
    Size viewportSize,
    double mainAxisExtent,
  ) {
    final int? fixedCols = FoldableUtils.columnsForViewport(viewportSize);
    if (_cachedDelegate != null &&
        _cachedFixedCols == fixedCols &&
        _cachedMainAxisExtent == mainAxisExtent) {
      return _cachedDelegate!;
    }
    _cachedFixedCols = fixedCols;
    _cachedMainAxisExtent = mainAxisExtent;
    return _cachedDelegate = SliverGridDelegateWithExtentAndRatio(
      mainAxisSpacing: 14,
      crossAxisSpacing: 12,
      maxCrossAxisExtent: Pref.recommendCardWidth,
      childAspectRatio: Style.aspectRatio,
      mainAxisExtent: mainAxisExtent,
      fixedCrossAxisCount: fixedCols,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = ColorScheme.of(context);
    final viewportSize = MediaQuery.sizeOf(context);
    final mainAxisExtent = MediaQuery.textScalerOf(context).scale(68);
    final child = Container(
      clipBehavior: .hardEdge,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(borderRadius: Style.mdRadius),
      child: refreshIndicator(
        key: controller.refreshKey,
        onRefresh: controller.onRefresh,
        child: CustomScrollView(
          controller: controller.scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(
                top: GlasmioHeaderInset.of(context) + Style.cardSpace,
                bottom: 100,
              ),
              sliver: Obx(() {
                FoldableUtils.revision.value;
                final gridDelegate = _resolveGridDelegate(
                  viewportSize,
                  mainAxisExtent,
                );
                return _buildBody(
                  colorScheme,
                  controller.loadingState.value,
                  gridDelegate,
                );
              }),
            ),
          ],
        ),
      ),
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
    SliverGridDelegateWithExtentAndRatio gridDelegate,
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
                      return GestureDetector(
                        onTap: () => controller
                          ..animateToTop()
                          ..showRefresh(),
                        child: Card(
                          child: Container(
                            alignment: Alignment.center,
                            padding: const .symmetric(horizontal: 10),
                            child: Text(
                              '上次看到这里\n点击刷新',
                              textAlign: .center,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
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

  Widget _buildSkeleton(SliverGridDelegateWithExtentAndRatio gridDelegate) =>
      SliverGrid(
        gridDelegate: gridDelegate,
        delegate: const SliverSingleChildDelegate(
          count: 10,
          child: VideoCardVSkeleton(),
        ),
      );
}
