import 'dart:async';

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/dynamic_panel.dart';
import 'package:PiliPlus/pages/dynamics_tab/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/waterfall.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class DynamicsTabPage extends StatefulWidget {
  const DynamicsTabPage({
    super.key,
    required this.dynamicsType,
    this.topHeader,
  });

  final DynamicsTabType dynamicsType;
  final Widget? topHeader;

  @override
  State<DynamicsTabPage> createState() => _DynamicsTabPageState();
}

class _DynamicsTabPageState extends State<DynamicsTabPage>
    with AutomaticKeepAliveClientMixin, DynMixin {
  final dynamicsController = Get.putOrFind(DynamicsController.new);
  late final DynamicsTabController controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    controller = Get.putOrFind(
      () => DynamicsTabController(dynamicsType: widget.dynamicsType),
      tag: widget.dynamicsType.name,
    );
    super.initState();
  }

  Future<void> onRefresh() {
    dynamicsController.singleRefresh();
    return controller.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final bool isLandscape = GlasmioAdaptivePolicy.isLandscape(screenSize);

    return ListenableBuilder(
      listenable: Listenable.merge([
        GlobalData().dynamicsColumns,
        GlasmioAdaptivePolicy.hardwareVersion,
      ]),
      builder: (context, _) {
        final int preferredCols = GlobalData().dynamicsColumns.value;
        return LayoutBuilder(
        builder: (context, constraints) {
          final double effectiveWidth =
              (constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : (screenSize.width - viewPad.left - viewPad.right))
                  .clamp(280.0, 4096.0);
          final int adaptiveCols = GlasmioAdaptivePolicy.dynamicWaterfallColumns(
            Size(effectiveWidth, screenSize.height),
            screenSize: screenSize,
            preferredColumns: preferredCols,
          );
          final bool useMultiColumn =
              adaptiveCols > 1 || GlobalData().dynamicsWaterfallFlow;
          final int cols = adaptiveCols > 1
              ? adaptiveCols
              : (preferredCols > 0 ? preferredCols.clamp(2, 3) : 2);
          final double hPad = useMultiColumn
              ? GlasmioAdaptivePolicy.readableHorizontalMargin(
                  effectiveWidth,
                  baseInset: GlasmioAdaptivePolicy.horizontalInset(screenSize),
                  maxContentWidth: GlasmioAdaptivePolicy.multiColumnFeedMaxWidth,
                )
              : 0.0;

          final double headerInset = GlasmioHeaderInset.of(context);
          final double masonryCardWidth = useMultiColumn
              ? ((effectiveWidth - hPad * 2.0 - 12.0 * (cols - 1)) / cols)
                    .clamp(140.0, 2000.0)
              : effectiveWidth;
          return refreshIndicator(
            key: controller.refreshKey,
            onRefresh: onRefresh,
            child: CustomScrollView(
              cacheExtent: useMultiColumn ? 360.0 : 640.0,
              physics: const AlwaysScrollableScrollPhysics(),
              controller: controller.scrollController,
              slivers: [
                if (widget.topHeader != null)
                  SliverPadding(
                    padding: EdgeInsets.only(
                      top: headerInset,
                      left: hPad,
                      right: hPad,
                    ),
                    sliver: SliverToBoxAdapter(child: widget.topHeader),
                  ),
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: widget.topHeader != null ? 2.0 : headerInset,
                    left: hPad,
                    right: hPad,
                    bottom: (isLandscape ? 36.0 : 100.0) + viewPad.bottom,
                  ),
                  sliver: useMultiColumn
                      ? Obx(
                          () => _buildBody(
                            controller.loadingState.value,
                            cols: cols,
                            useMultiColumn: true,
                            cardWidth: masonryCardWidth,
                          ),
                        )
                      : buildPage(
                          Obx(
                            () => _buildBody(
                              controller.loadingState.value,
                              cols: 1,
                              useMultiColumn: false,
                              cardWidth: null,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      );
      },
    );
  }

  Widget _buildBody(
    LoadingState<List<DynamicItemModel>?> loadingState, {
    required int cols,
    required bool useMultiColumn,
    double? cardWidth,
  }) {
    return switch (loadingState) {
      Loading() => dynSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? useMultiColumn
                  ? _buildMasonryGrid(
                      response,
                      cols: cols,
                      cardWidth: cardWidth,
                    )
                  : SliverList.builder(
                      itemBuilder: (context, index) =>
                          _itemBuilder(response, index),
                      itemCount: response.length,
                    )
            : HttpError(onReload: controller.onReload),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: controller.onReload,
      ),
    };
  }

  Widget _buildMasonryGrid(
    List<DynamicItemModel> response, {
    required int cols,
    double? cardWidth,
  }) {
    // Filter out hidden/folded items before SliverMasonryGrid so they never
    // leave empty gaps in the waterfall columns.
    final visibleEntries = <(int, DynamicItemModel)>[
      for (int i = 0; i < response.length; i++)
        if (response[i].visible != false) (i, response[i]),
    ];
    if (visibleEntries.isEmpty) {
      return HttpError(onReload: controller.onReload);
    }
    return SliverMasonryGrid(
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      gridDelegate: SliverSimpleGridDelegateWithFixedColumns(
        crossAxisCount: cols,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, visibleIndex) {
          if (visibleIndex >= visibleEntries.length - 3) {
            controller.onLoadMore();
          }
          final (origIndex, item) = visibleEntries[visibleIndex];
          return DynamicPanel(
            key: ValueKey(item.idStr),
            item: item,
            isMultiColumn: true,
            cardWidth: cardWidth,
            onRemove: (idStr) => controller.onRemove(origIndex, idStr),
            onBlock: () => controller.onBlock(origIndex),
            onUnfold: () => controller.onUnfold(item, origIndex),
          );
        },
        childCount: visibleEntries.length,
        addAutomaticKeepAlives: false,
      ),
    );
  }

  Widget _itemBuilder(
    List<DynamicItemModel> list,
    int index, {
    bool isMultiColumn = false,
  }) {
    if (index >= list.length - 3) {
      controller.onLoadMore();
    }
    final item = list[index];
    return DynamicPanel(
      key: ValueKey(item.idStr),
      item: item,
      isMultiColumn: isMultiColumn,
      onRemove: (idStr) => controller.onRemove(index, idStr),
      onBlock: () => controller.onBlock(index),
      onUnfold: () => controller.onUnfold(item, index),
    );
  }
}
