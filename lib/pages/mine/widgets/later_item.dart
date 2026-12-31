import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/later/widgets/video_card_h_later.dart'
    show onPushLater;
import 'package:material_ui/material_ui.dart';

class MineLaterItem extends StatelessWidget {
  const MineLaterItem({
    super.key,
    required this.item,
    required this.onPop,
    this.width = 180.0,
    this.height = 112.0,
  });

  final LaterItemModel item;
  final VoidCallback onPop;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => onPushLater(item).whenComplete(onPop),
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
                      src: item.pic,
                      width: width,
                      height: height,
                      borderRadius: BorderRadius.zero,
                    ),
                    ?item.label,
                    ...item.progressIndicator(ColorScheme.of(context)),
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
