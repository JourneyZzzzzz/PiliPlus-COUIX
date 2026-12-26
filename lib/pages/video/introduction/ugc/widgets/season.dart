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
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(18.0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: glasmio.isDark ? 0.24 : 0.045,
              ),
              blurRadius: 12.0,
              spreadRadius: -3.0,
              offset: const Offset(0.0, 4.0),
            ),
          ],
        ),
        child: Material(
          color: glasmio.isDark
              ? const Color(0xFF1F1F24)
              : const Color(0xFFF5F6FA),
          shape: RoundedSuperellipseBorder(
            borderRadius: const BorderRadius.all(Radius.circular(18.0)),
            side: BorderSide(
              color: glasmio.isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.06),
              width: 0.7,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.canTap
                ? () => widget.showEpisodes(type: .season)
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: ShapeDecoration(
                      color: glasmio.accent.withValues(
                        alpha: glasmio.isDark ? 0.22 : 0.12,
                      ),
                      shape: GlasmioShapes.continuous(9.0),
                    ),
                    child: Center(
                      child: Image.asset(
                        Assets.livingStatic,
                        color: glasmio.accent,
                        height: 12,
                        cacheHeight: 12.cacheSize(context),
                        semanticLabel: "正在播放：",
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                  const SizedBox(width: 10),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: glasmio.isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.white,
                      shape: GlasmioShapes.continuous(10.0),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        '${_seasonIndex + 1}/$total',
                        style: TextStyle(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: glasmio.secondaryContent,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: glasmio.tertiaryContent,
                    semanticLabel: '查看',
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
