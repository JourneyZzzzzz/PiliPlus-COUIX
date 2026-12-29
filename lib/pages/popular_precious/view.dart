import 'package:PiliPlus/common/skeleton/video_card_v.dart';
import 'package:PiliPlus/common/sliver_single_child_delegate.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_v.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models/model_hot_video_item.dart';
import 'package:PiliPlus/pages/common/play_all_btn_mixin.dart';
import 'package:PiliPlus/pages/popular_precious/controller.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class PopularPreciousPage extends StatefulWidget {
  const PopularPreciousPage({super.key});

  @override
  State<PopularPreciousPage> createState() => _PopularPreciousPageState();
}

class _PopularPreciousPageState extends State<PopularPreciousPage>
    with PlayAllBtnMixin {
  final _controller = Get.put(PopularPreciousController());

  @override
  Widget build(BuildContext context) {
    return SimpleScaffold(
      appBar: AppBar(title: const Text('入站必刷')),
      body: ListenableBuilder(
        listenable: Grid.homeFeedListenable,
        builder: (context, _) {
          final layout = Grid.homeFeedLayout(
            context,
            childAspectRatio: Style.aspectRatio,
            textExtent: 68.0,
          );
          return refreshIndicator(
            onRefresh: _controller.onRefresh,
            child: CustomScrollView(
              cacheExtent: 640.0,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                ViewSliverSafeArea.all(
                  minLeft: layout.sidePad,
                  minRight: layout.sidePad,
                  minTop: 8.0,
                  minBottom: 24.0,
                  sliver: Obx(
                    () => _buildBody(
                      _controller.loadingState.value,
                      layout.delegate,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      fab: ViewSafeArea.fab(
        minRight: kFloatingActionButtonMargin,
        minBottom: kFloatingActionButtonMargin,
        child: Obx(() {
          if (_controller.loadingState.value case Success(:final response)) {
            return playAllBtn(() => toVideoPage(response!.first));
          }
          return const SizedBox.shrink();
        }),
      ),
    );
  }

  void toVideoPage(
    HotVideoItemModel item, {
    int index = 0,
    bool isPlayAll = true,
  }) {
    PageUtils.toVideoPage(
      bvid: item.bvid,
      cid: item.cid!,
      dimension: item.dimension,
      title: item.title,
      cover: item.cover,
      extraArguments: isPlayAll
          ? {
              'sourceType': SourceType.playlist,
              'favTitle': '入站必刷',
              'mediaId': _controller.mediaId,
              'desc': true,
              'oid': item.aid,
              'isContinuePlaying': index != 0,
            }
          : null,
    );
  }

  Widget _buildBody(
    LoadingState<List<HotVideoItemModel>?> value,
    SliverGridDelegate gridDelegate,
  ) {
    switch (value) {
      case Loading _:
        return SliverGrid(
          gridDelegate: gridDelegate,
          delegate: const SliverSingleChildDelegate(
            count: 10,
            child: VideoCardVSkeleton(),
          ),
        );
      case Success<List<HotVideoItemModel>?>(:final response):
        return SliverGrid.builder(
          gridDelegate: gridDelegate,
          itemCount: response!.length,
          itemBuilder: (context, index) {
            final item = response[index];
            return VideoCardVHorizontal(
              videoItem: item,
              onTap: () => toVideoPage(
                item,
                index: index,
                isPlayAll: isPlayAll.value,
              ),
            );
          },
        );
      case Error(:final errMsg):
        return HttpError(
          errMsg: errMsg,
          onReload: _controller.onReload,
        );
    }
  }
}
