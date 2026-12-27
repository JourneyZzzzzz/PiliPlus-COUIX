import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:material_ui/material_ui.dart';

class CommonSetting extends StatefulWidget {
  const CommonSetting({
    super.key,
    required this.settingType,
    this.showAppBar = true,
  });

  final bool showAppBar;
  final SettingType settingType;

  @override
  State<CommonSetting> createState() => _CommonSettingState();
}

class _CommonSettingState extends State<CommonSetting> {
  late List<SettingsModel> settings;
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0.0);

  void _initSettings() {
    settings = widget.settingType.settings;
  }

  @override
  void initState() {
    super.initState();
    _initSettings();
  }

  @override
  void didUpdateWidget(CommonSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settingType != oldWidget.settingType) {
      _initSettings();
      _compactProgress.value = 0.0;
    }
  }

  @override
  void dispose() {
    _compactProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final showAppBar = widget.showAppBar;
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;
    final double availW =
        (screenSize.width - viewPad.left - viewPad.right).clamp(280.0, 4096.0);
    final double extraMargin = showAppBar
        ? (GlasmioAdaptivePolicy.readableHorizontalMargin(
                    availW,
                    baseInset: 16.0,
                  ) -
                  16.0)
              .clamp(0.0, 600.0)
        : 0.0;

    final Widget scrollContent = NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (showAppBar &&
            notification.depth == 0 &&
            notification.metrics.axis == Axis.vertical) {
          final double next = (notification.metrics.pixels / 36.0).clamp(
            0.0,
            1.0,
          );
          if ((next - _compactProgress.value).abs() > 0.01) {
            _compactProgress.value = next;
          }
        }
        return false;
      },
      child: CustomScrollView(
        key: ValueKey(widget.settingType),
        cacheExtent: 480.0,
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(height: totalHeaderHeight + 8.0),
          ),
          ViewSliverSafeArea.bottom(
            left: showAppBar,
            right: showAppBar,
            sliver: SliverPadding(
              padding: EdgeInsets.fromLTRB(
                extraMargin + 16.0,
                6.0,
                extraMargin + 16.0,
                28.0,
              ),
              sliver: SliverList.builder(
                itemCount: settings.length,
                itemBuilder: (context, index) {
                  final bool isFirst = index == 0;
                  final bool isLast = index == settings.length - 1;
                  final BorderRadius radius = BorderRadius.vertical(
                    top: isFirst
                        ? const Radius.circular(GlasmioShapes.mediumRadius)
                        : Radius.zero,
                    bottom: isLast
                        ? const Radius.circular(GlasmioShapes.mediumRadius)
                        : Radius.zero,
                  );
                  return Material(
                    color: glasmio.elevatedBackground,
                    borderRadius: radius,
                    clipBehavior: isFirst || isLast ? Clip.antiAlias : Clip.none,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        settings[index].widget,
                        if (!isLast)
                          Divider(
                            height: 0.5,
                            thickness: 0.5,
                            indent: 16.0,
                            endIndent: 0.0,
                            color: glasmio.separator,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    if (!showAppBar) {
      return ColoredBox(
        color: glasmio.groupedBackground,
        child: scrollContent,
      );
    }

    return SimpleScaffold(
      backgroundColor: glasmio.groupedBackground,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 28.0,
          child: scrollContent,
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: viewPad.left + extraMargin + 16.0,
          right: viewPad.right + extraMargin + 16.0,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: Row(
              spacing: 10.0,
              children: [
                GlasmioGlassButton.icon(
                  size: GlasmioSpacing.headerButtonSize,
                  semanticLabel: '返回',
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: glasmio.content,
                  ),
                ),
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _compactProgress,
                    builder: (context, progress, _) => GlasmioLargeTitleHeader(
                      title: widget.settingType.title,
                      compactProgress: progress,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
