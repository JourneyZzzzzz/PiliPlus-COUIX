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
    final double availWidth =
        (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
    final int adaptiveCols = GlasmioAdaptivePolicy.dynamicWaterfallColumns(
      Size(availWidth, screenSize.height),
    );
    final bool useMultiColumn =
        adaptiveCols > 1 || GlobalData().dynamicsWaterfallFlow;
    final double hPad = useMultiColumn
        ? GlasmioAdaptivePolicy.readableHorizontalMargin(
            availWidth,
            baseInset: GlasmioAdaptivePolicy.horizontalInset(screenSize),
            maxContentWidth: GlasmioAdaptivePolicy.multiColumnFeedMaxWidth,
          )
        : 0.0;

    return refreshIndicator(
      key: controller.refreshKey,
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: controller.scrollController,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              top: GlasmioHeaderInset.of(context),
              left: viewPad.left + hPad,
              right: viewPad.right + hPad,
              bottom: (isLandscape ? 36.0 : 100.0) + viewPad.bottom,
            ),
            sliver: useMultiColumn
                ? Obx(
                    () => _buildBody(
                      controller.loadingState.value,
                      adaptiveCols: adaptiveCols,
                      useMultiColumn: true,
                    ),
                  )
                : buildPage(
                    Obx(
                      () => _buildBody(
                        controller.loadingState.value,
                        adaptiveCols: 1,
                        useMultiColumn: false,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    LoadingState<List<DynamicItemModel>?> loadingState, {
    required int adaptiveCols,
    required bool useMultiColumn,
  }) {
    return switch (loadingState) {
      Loading() => dynSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? useMultiColumn
                  ? SliverMasonryGrid(
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      gridDelegate: adaptiveCols > 1
                          ? SliverSimpleGridDelegateWithFixedColumns(
                              crossAxisCount: adaptiveCols,
                            )
                          : dynGridDelegate,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _itemBuilder(
                          response,
                          index,
                          isMultiColumn: true,
                        ),
                        childCount: response.length,
                      ),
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
      item: item,
      isMultiColumn: isMultiColumn,
      onRemove: (idStr) => controller.onRemove(index, idStr),
      onBlock: () => controller.onBlock(index),
      onUnfold: () => controller.onUnfold(item, index),
    );
  }
}
