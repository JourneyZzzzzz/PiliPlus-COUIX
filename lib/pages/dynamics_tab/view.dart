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
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class DynamicsTabPage extends StatefulWidget {
  const DynamicsTabPage({super.key, required this.dynamicsType});

  final DynamicsTabType dynamicsType;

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

    return LayoutBuilder(
      builder: (context, constraints) {
        final double effectiveWidth =
            (constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : (screenSize.width - viewPad.left - viewPad.right))
                .clamp(280.0, 4096.0);
        final int adaptiveCols = GlasmioAdaptivePolicy.dynamicWaterfallColumns(
          Size(effectiveWidth, screenSize.height),
        );
        final bool useMultiColumn =
            adaptiveCols > 1 || GlobalData().dynamicsWaterfallFlow;
        final int cols = adaptiveCols > 1 ? adaptiveCols : 2;
        final double hPad = useMultiColumn
            ? GlasmioAdaptivePolicy.readableHorizontalMargin(
                effectiveWidth,
                baseInset: GlasmioAdaptivePolicy.horizontalInset(screenSize),
                maxContentWidth: GlasmioAdaptivePolicy.multiColumnFeedMaxWidth,
              )
            : 0.0;
        const double gridSpacing = 12.0;
        final double cellWidth =
            ((effectiveWidth - hPad * 2 - gridSpacing * (cols - 1)) / cols)
                .clamp(220.0, 520.0);
        final double coverHeight = ((cellWidth - 24.0) / 1.66).clamp(
          132.0,
          212.0,
        );
        final double mainAxisExtent = (coverHeight + 216.0).clamp(
          376.0,
          446.0,
        );

        return refreshIndicator(
          key: controller.refreshKey,
          onRefresh: onRefresh,
          child: CustomScrollView(
            cacheExtent: 640.0,
            physics: const AlwaysScrollableScrollPhysics(),
            controller: controller.scrollController,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(
                  top: GlasmioHeaderInset.of(context),
                  left: hPad,
                  right: hPad,
                  bottom: (isLandscape ? 36.0 : 100.0) + viewPad.bottom,
                ),
                sliver: useMultiColumn
                    ? Obx(
                        () => _buildBody(
                          controller.loadingState.value,
                          cols: cols,
                          mainAxisExtent: mainAxisExtent,
                          useMultiColumn: true,
                        ),
                      )
                    : buildPage(
                        Obx(
                          () => _buildBody(
                            controller.loadingState.value,
                            cols: 1,
                            mainAxisExtent: mainAxisExtent,
                            useMultiColumn: false,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(
    LoadingState<List<DynamicItemModel>?> loadingState, {
    required int cols,
    required double mainAxisExtent,
    required bool useMultiColumn,
  }) {
    return switch (loadingState) {
      Loading() => dynSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? useMultiColumn
                  ? _buildUniformGrid(
                      response,
                      cols: cols,
                      mainAxisExtent: mainAxisExtent,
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

  Widget _buildUniformGrid(
    List<DynamicItemModel> response, {
    required int cols,
    required double mainAxisExtent,
  }) {
    // Filter out hidden/folded items before SliverGrid so they never occupy
    // blank fixed-height grid slots.
    final visibleEntries = <(int, DynamicItemModel)>[
      for (int i = 0; i < response.length; i++)
        if (response[i].visible != false) (i, response[i]),
    ];
    if (visibleEntries.isEmpty) {
      return HttpError(onReload: controller.onReload);
    }
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: mainAxisExtent,
      ),
      itemCount: visibleEntries.length,
      itemBuilder: (context, visibleIndex) {
        if (visibleIndex >= visibleEntries.length - 3) {
          controller.onLoadMore();
        }
        final (origIndex, item) = visibleEntries[visibleIndex];
        return DynamicPanel(
          key: ValueKey(item.idStr),
          item: item,
          isMultiColumn: true,
          onRemove: (idStr) => controller.onRemove(origIndex, idStr),
          onBlock: () => controller.onBlock(origIndex),
          onUnfold: () => controller.onUnfold(item, origIndex),
        );
      },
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
