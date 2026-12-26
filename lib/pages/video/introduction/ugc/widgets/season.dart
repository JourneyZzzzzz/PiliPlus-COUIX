import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart';
import 'package:PiliPlus/models_new/video/video_detail/ugc_season.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:material_ui/material_ui.dart';

class SeasonPanel extends StatefulWidget {
  const SeasonPanel({
    super.key,
    this.canTap = true,
    required this.showEpisodes,
    required this.ugcIntroController,
  });

  final bool canTap;
  final ShowEpisodes showEpisodes;
  final UgcIntroController ugcIntroController;

  @override
  State<SeasonPanel> createState() => _SeasonPanelState();
}

class _SeasonPanelState extends State<SeasonPanel> {
  late UgcSeason _ugcSeason;
  int get _sectionIndex => _ugcController.sectionIndex;
  int get _seasonIndex => _ugcController.seasonIndex;

  late ColorScheme colorScheme;
  late final _ugcController = widget.ugcIntroController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    colorScheme = ColorScheme.of(context);
  }

  @override
  void dispose() {
    _ugcController.indexNotifier.removeListener(_listener);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initIfNeeded();
    _ugcController.indexNotifier.addListener(_listener);
  }

  bool _initIfNeeded() {
    final ugcSeason = _ugcController.videoDetail.rawValue.ugcSeason;
    if (ugcSeason == null) return true;
    _ugcSeason = ugcSeason;
    return false;
  }

  void _listener() {
    final dispose = _initIfNeeded();
    if (dispose || !mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final int total =
        _ugcSeason.sections![_sectionIndex].episodes!.length;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Material(
        color: glasmio.isDark
            ? const Color(0xFF1F1F24)
            : const Color(0xFFF3F4F8),
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14.0)),
          side: BorderSide(
            color: glasmio.isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.05),
            width: 0.6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.canTap
              ? () => widget.showEpisodes(type: .season)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: ShapeDecoration(
                    color: glasmio.accent.withValues(
                      alpha: glasmio.isDark ? 0.22 : 0.12,
                    ),
                    shape: GlasmioShapes.continuous(7.5),
                  ),
                  child: Center(
                    child: Image.asset(
                      Assets.livingStatic,
                      color: glasmio.accent,
                      height: 11,
                      cacheHeight: 11.cacheSize(context),
                      semanticLabel: "正在播放：",
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '合集 · ${_ugcSeason.title}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: glasmio.content,
                    ),
                    maxLines: 1,
                    overflow: .ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: glasmio.isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.white,
                    shape: GlasmioShapes.continuous(8.0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    child: Text(
                      '${_seasonIndex + 1}/$total',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: glasmio.secondaryContent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: glasmio.tertiaryContent,
                  semanticLabel: '查看',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
