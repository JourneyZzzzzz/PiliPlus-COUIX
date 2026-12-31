import 'dart:io' show File;

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;

class MineDownloadItem extends StatelessWidget {
  const MineDownloadItem({
    super.key,
    required this.item,
    required this.onPop,
    this.width = 180.0,
    this.height = 112.0,
  });

  final BiliDownloadEntryInfo item;
  final VoidCallback onPop;
  final double width;
  final double height;

  Future<void> _onTap() async {
    if (item.audioOnly) {
      item.toAudioPage();
      return;
    }
    await PageUtils.toVideoPage(
      aid: item.avid,
      cid: item.cid,
      cover: item.cover,
      title: item.showTitle,
      dimension: item.pageData?.dimension,
      extraArguments: {
        'sourceType': SourceType.file,
        'entry': item,
      },
    );
    onPop();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final coverFile = File(path.join(item.entryDirPath, PathUtils.coverName));
    final bool hasLocalCover = coverFile.existsSync();

    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: _onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (hasLocalCover)
                  ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                    child: Image.file(
                      coverFile,
                      width: width,
                      height: height,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: width.cacheSize(context),
                    ),
                  )
                else
                  NetworkImgLayer(
                    src: item.cover,
                    width: width,
                    height: height,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                item.qaBadge,
              ],
            ),
            const SizedBox(height: 7),
            Text(
              item.showTitle,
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
