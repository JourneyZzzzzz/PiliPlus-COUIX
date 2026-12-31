import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:get/get.dart';

class SearchResultController extends GetxController {
  String keyword = Get.parameters['keyword'] ?? '';

  final Map<SearchType, RxInt> _counts = {
    for (final type in SearchType.values) type: (-1).obs,
  };

  final Rxn<SearchType> toTopType = Rxn<SearchType>();

  int countOf(SearchType type) => _counts[type]!.value;

  void setCount(SearchType type, int value) {
    _counts[type]!.value = value;
  }

  void triggerToTop(SearchType type) {
    if (toTopType.value == type) {
      toTopType.refresh();
    } else {
      toTopType.value = type;
    }
  }

  @override
  void onClose() {
    for (final rx in _counts.values) {
      rx.close();
    }
    toTopType.close();
    super.onClose();
  }
}
