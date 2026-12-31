import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models_new/history/list.dart';
import 'package:PiliPlus/pages/history/widgets/item.dart' show onPushHistory;
import 'package:material_ui/material_ui.dart';

class MineHistoryItem extends StatelessWidget {
  const MineHistoryItem({
    super.key,
    required this.item,
    required this.onPop,
    this.width = 180.0,
    this.height = 112.0,
  });

  final HistoryItemModel item;
  final VoidCallback onPop;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final hasDuration = item.hasDuration;
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => onPushHistory(item).whenComplete(onPop),
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NetworkImgLayer(
                      src: item.cover,
                      width: width,
                      height: height,
                      borderRadius: BorderRadius.zero,
                    ),
                    if (hasDuration)
                      ...item.progressIndicator(ColorScheme.of(context)),
                    ?item.label,
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              item.title ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.32,
                fontWeight: FontWeight.w400,
                color: glasmio.content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
