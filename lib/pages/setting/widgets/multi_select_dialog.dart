import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class MultiSelectDialog<T> extends StatefulWidget {
  final Iterable<T> initValues;
  final String title;
  final Map<T, String> values;

  const MultiSelectDialog({
    super.key,
    required this.initValues,
    required this.values,
    required this.title,
  });

  @override
  State<MultiSelectDialog<T>> createState() => _MultiSelectDialogState<T>();
}

class _MultiSelectDialogState<T> extends State<MultiSelectDialog<T>> {
  late Set<T> _tempValues;

  @override
  void initState() {
    super.initState();
    _tempValues = widget.initValues.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final entries = widget.values.entries.toList();
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.65;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 280,
          maxWidth: 330,
          maxHeight: maxHeight,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(
              Radius.circular(GlasmioShapes.alertRadius),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: glasmio.isDark ? 0.45 : 0.14,
                ),
                blurRadius: 32.0,
                offset: const Offset(0.0, 12.0),
              ),
            ],
          ),
          child: GlasmioSurface(
            cornerRadius: GlasmioShapes.alertRadius,
            material: GlasmioMaterialPreset.regularMedium,
            child: Material(
              type: .transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17.0,
                        fontWeight: FontWeight.w600,
                        color: glasmio.content,
                      ),
                    ),
                  ),
                  Divider(
                    height: 0.5,
                    thickness: 0.5,
                    color: glasmio.separator.withValues(alpha: 0.45),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(entries.length, (index) {
                          final i = entries[index];
                          return Builder(
                            builder: (context) {
                              final bool isChecked = _tempValues.contains(i.key);
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () {
                                      isChecked
                                          ? _tempValues.remove(i.key)
                                          : _tempValues.add(i.key);
                                      (context as Element).markNeedsBuild();
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              i.value,
                                              style: TextStyle(
                                                fontSize: 15.0,
                                                fontWeight: isChecked
                                                    ? FontWeight.w600
                                                    : FontWeight.w400,
                                                color: glasmio.content,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            width: 22,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isChecked
                                                  ? glasmio.accent
                                                  : Colors.transparent,
                                              border: Border.all(
                                                color: isChecked
                                                    ? glasmio.accent
                                                    : glasmio.tertiaryContent,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: isChecked
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 15,
                                                    color: Colors.white,
                                                  )
                                                : null,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (index < entries.length - 1)
                                    Divider(
                                      height: 0.5,
                                      thickness: 0.5,
                                      indent: 20,
                                      color: glasmio.separator.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                ],
                              );
                            },
                          );
                        }),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                    child: Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: Material(
                            color: glasmio.segmentedBackground,
                            shape: GlasmioShapes.continuous(18.0),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: Get.back,
                              child: SizedBox(
                                height: 42,
                                child: Center(
                                  child: Text(
                                    '取消',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: glasmio.secondaryContent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Material(
                            color: glasmio.accent,
                            shape: GlasmioShapes.continuous(18.0),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Get.back(result: _tempValues),
                              child: const SizedBox(
                                height: 42,
                                child: Center(
                                  child: Text(
                                    '确定',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
