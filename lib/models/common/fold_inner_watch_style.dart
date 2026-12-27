import 'package:PiliPlus/models/common/enum_with_label.dart';

enum FoldInnerWatchStyle with EnumWithLabel {
  dualPane('并行双栏'),
  cinema('全屏影院');

  @override
  final String label;

  const FoldInnerWatchStyle(this.label);
}
