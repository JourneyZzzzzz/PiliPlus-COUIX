import 'dart:convert';
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/dialog/export_import.dart';
import 'package:PiliPlus/common/widgets/disabled_icon.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/sliver_wrap.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/search/search_rcmd/data.dart';
import 'package:PiliPlus/pages/search/controller.dart';
import 'package:PiliPlus/pages/search/widgets/hot_keyword.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/utils/em.dart' show Em;
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _tag = Utils.generateRandomString(6);
  late final SSearchController _searchController;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _compactProgress = ValueNotifier<double>(0.0);
  late ThemeData theme;
  late bool isPortrait;

  @override
  void initState() {
    super.initState();
    _searchController = Get.put(SSearchController(_tag), tag: _tag);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _compactProgress.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final double next = (_scrollController.offset / 32.0).clamp(0.0, 1.0);
    if ((next - _compactProgress.value).abs() > 0.005) {
      _compactProgress.value = next;
    }
  }

  void _scrollToTop() {
    if (_scrollController.hasClients && _scrollController.offset > 0.0) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
    isPortrait = MediaQuery.isPortraitOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets viewPadding = MediaQuery.viewPaddingOf(context);
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    final double topInset = viewPadding.top;
    final double bottomInset = math.max(viewInsets.bottom, viewPadding.bottom);
    final bool keyboardVisible = viewInsets.bottom > 40.0;
    final double availW =
        (screenSize.width - viewPadding.left - viewPadding.right).clamp(
          280.0,
          4096.0,
        );
    final bool isPadLayout = availW >= 720.0;
    final double sideMargin = isPadLayout
        ? GlasmioAdaptivePolicy.readableHorizontalMargin(
            availW,
            baseInset: 24.0,
            maxContentWidth: 1040.0,
          )
        : 0.0;

    final trending = _searchController.enableTrending
        ? _buildHotSearch()
        : null;
    final rcmd = _searchController.enableSearchRcmd
        ? _buildHotSearch(isTrending: false)
        : null;

    final Widget scrollBody = ViewSafeArea.horizontal(
      child: CustomScrollView(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(height: topInset + (isPadLayout ? 116.0 : 64.0)),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: sideMargin),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (_searchController.searchSuggestion) _buildSearchSuggest(),
                if (isPortrait && !isPadLayout) ...[
                  ?trending,
                  _buildHistory,
                  ?rcmd,
                ] else if (trending != null && rcmd != null)
                  SliverCrossAxisGroup(
                    slivers: [
                      SliverMainAxisGroup(slivers: [trending, _buildHistory]),
                      rcmd,
                    ],
                  )
                else if (trending != null || rcmd != null)
                  SliverCrossAxisGroup(
                    slivers: [
                      SliverMainAxisGroup(slivers: [?trending, ?rcmd]),
                      _buildHistory,
                    ],
                  )
                else
                  _buildHistory,
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: isPadLayout ? viewPadding.bottom + 32.0 : bottomInset + 92.0,
            ),
          ),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: glasmio.isDark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness:
            glasmio.isDark ? Brightness.light : Brightness.dark,
        systemStatusBarContrastEnforced: false,
      ),
      child: Material(
        color: glasmio.groupedBackground,
        child: GlasmioBackdropHost(
          sampledContent: GlasmioProgressiveTopBlur(
            blurHeight: topInset + (isPadLayout ? 114.0 : 60.0),
            child: scrollBody,
          ),
          overlayContent: Stack(
            fit: StackFit.expand,
            children: [
              // Top iOS 26/27 morphing Large Title header ("搜索" -> compact glass pill on scroll).
              Positioned(
                top: topInset + 6.0,
                left: viewPadding.left + (isPadLayout ? sideMargin : 16.0),
                right: viewPadding.right + (isPadLayout ? sideMargin : 16.0),
                height: 44.0,
                child: ValueListenableBuilder<double>(
                  valueListenable: _compactProgress,
                  builder: (_, compactT, _) => GlasmioLargeTitleHeader(
                    title: '搜索',
                    compactProgress: compactT,
                    onTitleTap: _scrollToTop,
                    hideTrailingWhenCompact: false,
                    trailing: GlasmioGlassButton.icon(
                      size: 40.0,
                      semanticLabel: '完整热搜榜',
                      onTap: () => Get.toNamed('/searchTrending'),
                      child: Icon(
                        Icons.tune_rounded,
                        size: 20.0,
                        color: glasmio.content,
                      ),
                    ),
                  ),
                ),
              ),
              if (isPadLayout)
                // Pad: anchor search capsule cleanly below top header so
                // floating iPad/Android Pad keyboards never occlude the input.
                Positioned(
                  top: topInset + 58.0,
                  left: viewPadding.left + sideMargin,
                  right: viewPadding.right + sideMargin,
                  child: _buildBottomSearchBar(
                    glasmio: glasmio,
                    keyboardVisible: false,
                  ),
                )
              else
                // Phone: bottom-anchored floating Liquid Glass search dock.
                Positioned(
                  left: 16.0 + viewPadding.left,
                  right: 16.0 + viewPadding.right,
                  bottom: bottomInset + 10.0,
                  child: _buildBottomSearchBar(
                    glasmio: glasmio,
                    keyboardVisible: keyboardVisible,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomSearchBar({
    required GlasmioColors glasmio,
    required bool keyboardVisible,
  }) {
    const double barHeight = 48.0;
    return Row(
      spacing: 10.0,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (!keyboardVisible)
          GlasmioGlassButton.icon(
            size: barHeight,
            semanticLabel: '返回首页',
            onTap: Get.back,
            child: Icon(
              Icons.home_rounded,
              size: 22.0,
              color: glasmio.content,
            ),
          ),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(
                Radius.circular(barHeight * 0.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: glasmio.isDark ? 0.30 : 0.06,
                  ),
                  blurRadius: 16.0,
                  spreadRadius: -2.0,
                  offset: const Offset(0.0, 4.0),
                ),
              ],
            ),
            child: SizedBox(
              height: barHeight,
              child: GlasmioSurface(
                cornerRadius: barHeight * 0.5,
                material: GlasmioMaterialPreset.regularSmall,
                child: Row(
                  children: [
                    const SizedBox(width: 14.0),
                    Icon(
                      Icons.search_rounded,
                      size: 20.0,
                      color: glasmio.secondaryContent,
                    ),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        focusNode: _searchController.searchFocusNode,
                        controller: _searchController.controller,
                        textInputAction: TextInputAction.search,
                        onChanged: _searchController.onChange,
                        style: TextStyle(
                          fontSize: 15.5,
                          color: glasmio.content,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10.0,
                          ),
                          hintText: _searchController.hintText ?? '搜索视频',
                          hintStyle: TextStyle(
                            fontSize: 15.5,
                            color: glasmio.secondaryContent,
                          ),
                          border: InputBorder.none,
                        ),
                        onSubmitted: (value) => _searchController.submit(),
                      ),
                    ),
                    Obx(
                      () => _searchController.showUidBtn.value
                          ? IconButton(
                              tooltip: 'UID搜索用户',
                              iconSize: 20.0,
                              padding: const EdgeInsets.all(6.0),
                              constraints: const BoxConstraints(
                                minWidth: 34.0,
                                minHeight: 34.0,
                              ),
                              icon: Icon(
                                Icons.person_outline_rounded,
                                color: glasmio.content,
                              ),
                              onPressed: () => Get.toNamed(
                                '/member?mid=${_searchController.controller.text}',
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 8.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        GlasmioGlassButton.icon(
          size: barHeight,
          semanticLabel: '清空或关闭',
          onTap: _searchController.onClear,
          child: Icon(
            Icons.close_rounded,
            size: 21.0,
            color: glasmio.content,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchSuggest() {
    return Obx(() {
      final list = _searchController.searchSuggestList;
      if (list.isEmpty ||
          list.first.term == null ||
          _searchController.controller.text == '') {
        return const SliverToBoxAdapter();
      }
      return SliverToBoxAdapter(
        child: GlasmioGroupedCard(
          margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 12.0),
          children: list
              .map(
                (item) => InkWell(
                  onTap: () => _searchController.onClickKeyword(
                    item.term!,
                    clearSuggest: false,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 12.0,
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: Em.regTitle(item.textRich)
                            .map(
                              (e) => TextSpan(
                                text: e.text,
                                style: e.isEm
                                    ? TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.primary,
                                      )
                                    : null,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      );
    });
  }

  Widget _buildHotSearch({
    bool isTrending = true,
  }) {
    final glasmio = GlasmioColors.of(context);
    final text = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isTrending) ...[
          Icon(
            Icons.local_fire_department_rounded,
            size: 18.0,
            color: glasmio.content,
          ),
          const SizedBox(width: 4.0),
        ],
        Text(
          isTrending ? '大家都在搜' : '搜索发现',
          strutStyle: const StrutStyle(leading: 0, height: 1),
          style: theme.textTheme.titleMedium!.copyWith(
            height: 1,
            fontWeight: FontWeight.w700,
            color: glasmio.content,
          ),
        ),
      ],
    );
    final outline = glasmio.secondaryContent;
    final secondary = theme.colorScheme.secondary;
    final style = TextStyle(
      height: 1,
      fontSize: 13,
      color: outline,
    );
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        !isTrending && (isPortrait || _searchController.enableTrending)
            ? 8
            : 4,
        16,
        18,
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  isTrending
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            text,
                            const SizedBox(width: 10),
                            TextButton(
                              style: const ButtonStyle(
                                visualDensity: .compact,
                                tapTargetSize: .shrinkWrap,
                                padding: WidgetStatePropertyAll(
                                  .symmetric(horizontal: 8),
                                ),
                              ),
                              onPressed: () => Get.toNamed('/searchTrending'),
                              child: Row(
                                children: [
                                  Text(
                                    '完整榜单',
                                    strutStyle: const StrutStyle(
                                      leading: 0,
                                      height: 1,
                                    ),
                                    style: style,
                                  ),
                                  Icon(
                                    size: 17,
                                    Icons.keyboard_arrow_right,
                                    color: outline,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : text,
                  TextButton.icon(
                    style: const ButtonStyle(
                      visualDensity: .compact,
                      tapTargetSize: .shrinkWrap,
                      padding: WidgetStatePropertyAll(
                        .symmetric(horizontal: 8),
                      ),
                    ),
                    onPressed: isTrending
                        ? _searchController.queryTrendingList
                        : _searchController.queryRecommendList,
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 17,
                      color: secondary,
                    ),
                    label: Text(
                      '刷新',
                      strutStyle: const StrutStyle(leading: 0, height: 1),
                      style: TextStyle(height: 1, color: secondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Obx(
            () => _buildHotKey(
              isTrending
                  ? _searchController.trendingState.value
                  : _searchController.recommendData.value,
              isTrending,
            ),
          ),
        ],
      ),
    );
  }

  late final mainAxisExtent = 16 + MediaQuery.textScalerOf(context).scale(14);
  Widget get _buildHistory {
    return Obx(
      () {
        final list = _searchController.historyList;
        if (list.isEmpty) {
          return const SliverToBoxAdapter();
        }
        final secondary = theme.colorScheme.secondary;
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(
            16,
            !isPortrait
                ? 4
                : _searchController.enableTrending
                ? 0
                : 6,
            16,
            18,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 8),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Text(
                        '搜索历史',
                        strutStyle: const StrutStyle(leading: 0, height: 1),
                        style: theme.textTheme.titleMedium!.copyWith(
                          height: 1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _recordBtn,
                      _exportBtn,
                      const Spacer(),
                      TextButton.icon(
                        style: const ButtonStyle(
                          visualDensity: .compact,
                          tapTargetSize: .shrinkWrap,
                          padding: WidgetStatePropertyAll(
                            .symmetric(horizontal: 8),
                          ),
                        ),
                        onPressed: _searchController.onClearHistory,
                        icon: Icon(
                          Icons.clear_all_rounded,
                          size: 17,
                          color: secondary,
                        ),
                        label: Text(
                          '清空',
                          style: TextStyle(height: 1, color: secondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverFixedWrap(
                mainAxisExtent: mainAxisExtent,
                spacing: 8,
                runSpacing: 8,
                delegate: SliverChildBuilderDelegate(
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: false,
                  childCount: list.length,
                  (context, index) => SearchText(
                    text: list[index],
                    onTap: _searchController.onClickKeyword,
                    onLongPress: _searchController.onLongSelect,
                    height: 1,
                    maxLines: 1,
                    fontSize: 14,
                    overflow: .ellipsis,
                    padding: const .fromLTRB(12, 8, 12, 0),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget get _recordBtn => Obx(
    () {
      bool enable = _searchController.recordSearchHistory.value;
      return IconButton(
        iconSize: 20,
        tooltip: enable ? '记录搜索' : '无痕搜索',
        icon: DisabledIcon(
          disable: !enable,
          child: Icon(
            Icons.history_rounded,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
          ),
        ),
        style: const ButtonStyle(
          visualDensity: .comfortable,
          tapTargetSize: .shrinkWrap,
          padding: WidgetStatePropertyAll(.zero),
        ),
        onPressed: () {
          enable = !enable;
          _searchController.recordSearchHistory.value = enable;
          GStorage.setting.put(
            SettingBoxKey.recordSearchHistory,
            enable,
          );
        },
      );
    },
  );

  Widget get _exportBtn => IconButton(
    iconSize: 20,
    tooltip: '导入/导出历史记录',
    icon: Icon(
      Icons.import_export_rounded,
      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
    ),
    style: const ButtonStyle(
      visualDensity: .comfortable,
      tapTargetSize: .shrinkWrap,
      padding: WidgetStatePropertyAll(.zero),
    ),
    onPressed: () => showImportExportDialog<List>(
      context,
      title: '历史记录',
      localFileName: () => 'search',
      onExport: () => jsonEncode(_searchController.historyList),
      onImport: (json) {
        final list = List<String>.from(json);
        _searchController.historyList.value = list;
        GStorage.historyWord.put('cacheList', list);
      },
    ),
  );

  Widget _buildHotKey(
    LoadingState<SearchRcmdData> loadingState,
    bool isTrending,
  ) {
    return switch (loadingState) {
      Success(:final response) when (response.list?.isNotEmpty ?? false) =>
        SliverHotKeyword(
          hotSearchList: response.list!,
          onClick: _searchController.onClickKeyword,
          showRank: isTrending,
        ),
      Error(:final errMsg) => HttpError(
        safeArea: false,
        errMsg: errMsg,
        onReload: isTrending
            ? _searchController.queryTrendingList
            : _searchController.queryRecommendList,
      ),
      _ => const SliverToBoxAdapter(),
    };
  }
}
