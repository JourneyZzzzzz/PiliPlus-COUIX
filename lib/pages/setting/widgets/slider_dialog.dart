import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:material_ui/material_ui.dart';

class SliderDialog extends StatefulWidget {
  const SliderDialog({
    super.key,
    required this.value,
    required this.title,
    required this.min,
    required this.max,
    this.divisions,
    this.suffix = '',
    this.precise = 1,
  });

  final double value;
  final Widget title;
  final double min;
  final double max;
  final int? divisions;
  final String suffix;
  final int precise;

  @override
  State<SliderDialog> createState() => _SliderDialogState();
}

class _SliderDialogState extends State<SliderDialog> {
  late double _tempValue;

  @override
  void initState() {
    super.initState();
    _tempValue = widget.value;
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final String valueLabel =
        '${_tempValue.toStringAsFixed(widget.precise)}${widget.suffix}';
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 320),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                    const SizedBox(height: 12),
                    Center(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: glasmio.segmentedBackground,
                          shape: GlasmioShapes.continuous(12.0),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Text(
                            valueLabel,
                            style: TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.w700,
                              color: glasmio.accent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 5.0,
                        activeTrackColor: glasmio.accent,
                        inactiveTrackColor: glasmio.segmentedBackground,
                        thumbColor: Colors.white,
                        overlayColor: glasmio.accent.withValues(alpha: 0.14),
                      ),
                      child: Slider(
                        value: _tempValue,
                        min: widget.min,
                        max: widget.max,
                        divisions: widget.divisions,
                        label: valueLabel,
                        onChanged: (double value) {
                          setState(() {
                            _tempValue = value.toPrecision(widget.precise);
                          });
                        },
                      ),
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
                              onTap: () => Navigator.pop(context, _tempValue),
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
    );
  }
}
