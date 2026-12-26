import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> showConfirmDialog({
  required BuildContext context,
  required Widget title,
  Widget? content,
  // @Deprecated('use `bool result = await showConfirmDialog()` instead')
  VoidCallback? onConfirm,
}) async {
  return await showGlasmioDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final glasmio = GlasmioColors.of(dialogContext);
          return GlasmioAlertPanel(
            title: title,
            content: content,
            actions: [
              GlasmioGlassButton(
                height: 44,
                onTap: () => Get.back(result: false),
                child: Text(
                  '取消',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: glasmio.content,
                  ),
                ),
              ),
              GlasmioGlassButton(
                height: 44,
                prominent: true,
                onTap: () {
                  Get.back(result: true);
                  onConfirm?.call();
                },
                child: const Text(
                  '确认',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      ) ??
      false;
}

Widget _statusItem({
  required bool enabled,
  required String text,
  required VoidCallback onTap,
}) {
  return ListTile(
    dense: true,
    enabled: enabled,
    title: Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Text(
        '标记为 $text',
        style: const TextStyle(fontSize: 15),
      ),
    ),
    trailing: !enabled ? const Icon(size: 20, Icons.check_rounded) : null,
    onTap: onTap,
  );
}

void showPgcFollowDialog({
  required BuildContext context,
  required String type,
  required int followStatus,
  required ValueChanged<int> onUpdateStatus,
}) {
  showGlasmioDialog<void>(
    context: context,
    builder: (dialogContext) => GlasmioSurface(
      cornerRadius: GlasmioShapes.alertRadius,
      material: GlasmioMaterialPreset.regularMedium,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ...const [
                (followStatus: 3, title: '看过'),
                (followStatus: 2, title: '在看'),
                (followStatus: 1, title: '想看'),
              ].map(
                (item) => _statusItem(
                  enabled: followStatus != item.followStatus,
                  text: item.title,
                  onTap: () {
                    Get.back();
                    onUpdateStatus(item.followStatus);
                  },
                ),
              ),
              ListTile(
                dense: true,
                title: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    '取消$type',
                    style: TextStyle(
                      fontSize: 15,
                      color: GlasmioColors.of(dialogContext).destructive,
                    ),
                  ),
                ),
                onTap: () {
                  Get.back();
                  onUpdateStatus(-1);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
