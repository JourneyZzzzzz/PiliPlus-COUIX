import 'dart:async';

import 'package:PiliPlus/models/common/rank_type.dart';
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:PiliPlus/pages/rank/zone/controller.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class RankController extends GetxController
    with GetSingleTickerProviderStateMixin, ScrollOrRefreshMixin {
  // Exclude PGC-only season ranks (bangumi/guochuang/pgc) for a pure UGC feed.
  static final List<RankType> enabledTypes = RankType.values
      .where((e) => e.seasonType == null)
      .toList(growable: false);

  RxInt tabIndex = 0.obs;
  late TabController tabController;

  ZoneController get controller {
    final item = enabledTypes[tabController.index];
    return Get.find<ZoneController>(tag: '${item.rid}${item.seasonType}');
  }

  @override
  ScrollController get scrollController => controller.scrollController;

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: enabledTypes.length, vsync: this);
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }

  @override
  Future<void> onRefresh() => controller.onRefresh();

  @override
  Future<void> showRefresh() => controller.showRefresh();
}
