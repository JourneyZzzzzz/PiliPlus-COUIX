import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FavFolderItem extends StatelessWidget {
  const FavFolderItem({
    super.key,
    required this.item,
    required this.onPop,
    this.width = 180.0,
    this.height = 112.0,
  });

  final FavFolderInfo item;
  final VoidCallback onPop;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final heroTag = Utils.makeHeroTag(item.id);
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: () => Get.toNamed(
          '/favDetail',
          arguments: item,
          parameters: {
            'mediaId': item.id.toString(),
            'heroTag': heroTag,
          },
        )?.whenComplete(onPop),
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                boxShadow: [
                  BoxShadow(
                    color: glasmio.isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.07),
                    offset: const Offset(0, -4),
                    blurRadius: 0.0,
                    spreadRadius: -4.0,
                  ),
                ],
              ),
              child: Hero(
                tag: heroTag,
                child: NetworkImgLayer(
                  src: item.cover,
                  width: width,
                  height: height,
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.32,
                fontWeight: FontWeight.w400,
                color: glasmio.content,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '共${item.mediaCount}条 · ${BiliUtils.isPublicFavText(item.attr)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.0,
                color: glasmio.secondaryContent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
