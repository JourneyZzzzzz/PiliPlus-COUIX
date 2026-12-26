import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:material_ui/material_ui.dart';

class DualSliderDialog extends StatefulWidget {
  final double value1;
  final double value2;
  final Widget title;
  final Widget description1;
  final Widget description2;
  final double min;
  final double max;
  final int? divisions;
  final String suffix;
  final int precise;

  const DualSliderDialog({
    super.key,
    required this.value1,
    required this.value2,
    required this.description1,
    required this.description2,
    required this.title,
    required this.min,
    required this.max,
    this.divisions,
    this.suffix = '',
    this.precise = 1,
  });

  @override
  State<DualSliderDialog> createState() => _DualSliderDialogState();
}

class _DualSliderDialogState extends State<DualSliderDialog> {
  late double _tempValue1;
  late double _tempValue2;

  @override
  void initState() {
    super.initState();
    _tempValue1 = widget.value1;
    _tempValue2 = widget.value2;
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final sliderTheme = SliderTheme.of(context).copyWith(
      trackHeight: 5.0,
      activeTrackColor: glasmio.accent,
      inactiveTrackColor: glasmio.segmentedBackground,
      thumbColor: Colors.white,
      overlayColor: glasmio.accent.withValues(alpha: 0.14),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 330),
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: SliderTheme(
                  data: sliderTheme,
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DefaultTextStyle.merge(
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17.0,
                          fontWeight: FontWeight.w600,
                          color: glasmio.content,
                        ),
                        child: widget.title,
                      ),
                      const SizedBox(height: 14),
                      Builder(
                        builder: (context) {
                          final label =
                              '${_tempValue1.toStringAsFixed(widget.precise)}${widget.suffix}';
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  DefaultTextStyle.merge(
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: glasmio.secondaryContent,
                                    ),
                                    child: widget.description1,
                                  ),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: glasmio.accent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _tempValue1,
                                min: widget.min,
                                max: widget.max,
                                divisions: widget.divisions,
                                label: label,
                                onChanged: (double value) {
                                  _tempValue1 = value.toPrecision(
                                    widget.precise,
                                  );
                                  (context as Element).markNeedsBuild();
                                },
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Builder(
                        builder: (context) {
                          final label =
                              '${_tempValue2.toStringAsFixed(widget.precise)}${widget.suffix}';
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  DefaultTextStyle.merge(
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: glasmio.secondaryContent,
                                    ),
                                    child: widget.description2,
                                  ),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: glasmio.accent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _tempValue2,
                                min: widget.min,
                                max: widget.max,
                                divisions: widget.divisions,
                                label: label,
                                onChanged: (double value) {
                                  _tempValue2 = value.toPrecision(
                                    widget.precise,
                                  );
                                  (context as Element).markNeedsBuild();
                                },
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: Material(
                              color: glasmio.segmentedBackground,
                              shape: GlasmioShapes.continuous(18.0),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: Navigator.of(context).pop,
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
                                onTap: () => Navigator.pop(
                                  context,
                                  (_tempValue1, _tempValue2),
                                ),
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
