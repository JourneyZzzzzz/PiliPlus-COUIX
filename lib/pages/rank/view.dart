import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/pages/rank/controller.dart';
import 'package:PiliPlus/pages/rank/zone/view.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class RankPage extends StatefulWidget {
  const RankPage({super.key});

  @override
  State<RankPage> createState() => _RankPageState();
}

class _RankPageState extends State<RankPage>
    with AutomaticKeepAliveClientMixin {
  final RankController _rankController = Get.put(RankController());

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final glasmio = GlasmioColors.of(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPad = MediaQuery.viewPaddingOf(context);
    final bool isWide = screenSize.width >= 760.0;
    final types = RankController.enabledTypes;

    return Row(
      children: [
        _buildCategoryRail(glasmio, viewPad: viewPad, isWide: isWide),
        VerticalDivider(
          width: 0.5,
          thickness: 0.5,
          color: glasmio.separator.withValues(alpha: 0.45),
        ),
        Expanded(
          child: TabBarView(
            physics: const NeverScrollableScrollPhysics(),
            controller: _rankController.tabController,
            children: types
                .map(
                  (item) => ZonePage(
                    rid: item.rid,
                    seasonType: item.seasonType,
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryRail(
    GlasmioColors glasmio, {
    required EdgeInsets viewPad,
    required bool isWide,
  }) {
    final types = RankController.enabledTypes;
    final double railWidth = isWide ? 88.0 : 72.0;
    return SizedBox(
      width: railWidth + viewPad.left,
      child: Obx(() {
        final active = _rankController.tabIndex.value;
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            viewPad.left + (isWide ? 10.0 : 6.0),
            GlasmioHeaderInset.of(context) + 10.0,
            isWide ? 10.0 : 6.0,
            viewPad.bottom + (isWide ? 36.0 : 104.0),
          ),
          itemCount: types.length,
          separatorBuilder: (_, _) => const SizedBox(height: 4.0),
          itemBuilder: (context, index) {
            final bool selected = index == active;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (selected && !_rankController.tabController.indexIsChanging) {
                  _rankController.animateToTop();
                } else {
                  _rankController
                    ..tabIndex.value = index
                    ..tabController.animateTo(index);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 9.0,
                ),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(12.0)),
                  color: selected
                      ? glasmio.accent.withValues(
                          alpha: glasmio.isDark ? 0.22 : 0.12,
                        )
                      : Colors.transparent,
                ),
                child: Text(
                  types[index].label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isWide ? 14.0 : 13.0,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                    color: selected ? glasmio.accent : glasmio.secondaryContent,
                  ),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
