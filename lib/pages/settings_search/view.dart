import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_insets_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/pages/search/controller.dart' show DebounceStreamState;
import 'package:PiliPlus/pages/setting/models/dm_settings.dart';
import 'package:PiliPlus/pages/setting/models/dyn_settings.dart';
import 'package:PiliPlus/pages/setting/models/extra_settings.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/models/play_settings.dart';
import 'package:PiliPlus/pages/setting/models/privacy_settings.dart';
import 'package:PiliPlus/pages/setting/models/recommend_settings.dart';
import 'package:PiliPlus/pages/setting/models/reply_settings.dart';
import 'package:PiliPlus/pages/setting/models/style_settings.dart';
import 'package:PiliPlus/pages/setting/models/video_settings.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class SettingsSearchPage extends StatefulWidget {
  const SettingsSearchPage({super.key});

  @override
  State<SettingsSearchPage> createState() => _SettingsSearchPageState();
}

class _SettingsSearchPageState
    extends DebounceStreamState<SettingsSearchPage, String> {
  final _textEditingController = TextEditingController();
  final RxList<SettingsModel> _list = <SettingsModel>[].obs;
  late final _settings = [
    ...extraSettings,
    ...dmSettings,
    ...replySettings,
    ...dynSettings,
    ...privacySettings,
    ...recommendSettings,
    ...videoSettings,
    ...playSettings,
    ...styleSettings,
  ];

  @override
  void onValueChanged(String value) {
    if (value.isEmpty) {
      _list.clear();
    } else {
      value = value.toLowerCase();
      _list.value = _settings
          .where(
            (item) =>
                item.effectiveTitle.toLowerCase().contains(value) ||
                item.effectiveSubtitle?.toLowerCase().contains(value) == true,
          )
          .toList();
    }
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;

    final Widget scrollContent = ViewInsetsSafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: totalHeaderHeight + 10.0)),
          ViewSliverSafeArea.bottom(
            sliver: Obx(
              () => _list.isEmpty
                  ? const HttpError()
                  : SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: GlasmioGroupedCard(
                          children: [
                            for (final item in _list) item.widget,
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );

    return SimpleScaffold(
      backgroundColor: glasmio.groupedBackground,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 28.0,
          child: scrollContent,
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: 16.0,
          right: 16.0,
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(GlasmioSpacing.headerButtonSize * 0.5),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: glasmio.isDark ? 0.28 : 0.06,
                          ),
                          blurRadius: 12,
                          spreadRadius: -2,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      height: GlasmioSpacing.headerButtonSize,
                      child: GlasmioSurface(
                        cornerRadius: GlasmioSpacing.headerButtonSize * 0.5,
                        material: GlasmioMaterialPreset.regularSmall,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14.0),
                          child: Row(
                            spacing: 8.0,
                            children: [
                              Icon(
                                Icons.search_rounded,
                                size: 19,
                                color: glasmio.secondaryContent,
                              ),
                              Expanded(
                                child: TextField(
                                  autofocus: true,
                                  controller: _textEditingController,
                                  textAlignVertical: TextAlignVertical.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: glasmio.content,
                                  ),
                                  onChanged: ctr!.add,
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: '搜索设置',
                                    hintStyle: TextStyle(
                                      color: glasmio.secondaryContent,
                                    ),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (_textEditingController.text.isNotEmpty) {
                                    _textEditingController.clear();
                                    _list.clear();
                                  } else {
                                    Get.back();
                                  }
                                },
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: glasmio.secondaryContent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
