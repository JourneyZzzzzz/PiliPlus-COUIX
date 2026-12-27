import 'package:PiliPlus/common/widgets/badge.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models_new/sub/sub/list.dart';
import 'package:PiliPlus/pages/subscription/widgets/item.dart' show onPushSub;
import 'package:PiliPlus/utils/utils.dart';
import 'package:material_ui/material_ui.dart';

class MineSubItem extends StatelessWidget {
  const MineSubItem({
    super.key,
    required this.item,
    required this.onPop,
    this.width = 180.0,
    this.height = 112.0,
  });

  final SubItemModel item;
  final VoidCallback onPop;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final heroTag = Utils.makeHeroTag(item.id);
    final label = item.type2Label;
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => onPushSub(label, heroTag, item)?.whenComplete(onPop),
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Hero(
                  tag: heroTag,
                  child: NetworkImgLayer(
                    src: item.cover,
                    width: width,
                    height: height,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                PBadge(right: 6, top: 6, text: label),
              ],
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
