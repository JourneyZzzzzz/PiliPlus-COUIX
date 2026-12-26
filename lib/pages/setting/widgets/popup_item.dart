import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

typedef PopupMenuItemSelected<T> = void Function(
  T value,
  VoidCallback setState,
);

List<PopupMenuEntry<T>> enumItemBuilder<T extends EnumWithLabel>(
  Iterable<T> items,
) => items.map((e) => PopupMenuItem(value: e, child: Text(e.label))).toList();

enum DescPosType { subtitle, title, trailing }

class PopupListTile<T> extends StatefulWidget {
  const PopupListTile({
    super.key,
    this.dense,
    this.safeArea = true,
    this.enabled = true,
    this.leading,
    required this.title,
    this.descPosType = .subtitle,
    required this.value,
    required this.itemBuilder,
    required this.onSelected,
    this.titleStyle,
    this.descStyle,
  });

  final bool? dense;
  final bool safeArea;
  final bool enabled;
  final Widget? leading;
  final Widget title;

  final DescPosType descPosType;
  final ValueGetter<(T, String)> value;
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T> onSelected;
  final TextStyle? titleStyle;
  final TextStyle? descStyle;

  @override
  State<PopupListTile<T>> createState() => _PopupListTileState<T>();
}

class _PopupListTileState<T> extends State<PopupListTile<T>> {
  final _key = PlatformUtils.isDesktop ? null : GlobalKey();

  void _showButtonMenu(TapUpDetails details, T value) {
    final thisOffset = details.globalPosition - details.localPosition;
    final double dx;
    if (PlatformUtils.isDesktop) {
      dx = details.globalPosition.dx + 1;
    } else {
      final thisBox = context.findRenderObject();
      final titleBox = _key!.currentContext!.findRenderObject() as RenderBox;
      final titleOffset = titleBox.localToGlobal(.zero, ancestor: thisBox);
      dx = thisOffset.dx + titleOffset.dx;
    }
    final glasmio = GlasmioColors.of(context);
    showMenu<T>(
      context: context,
      color: glasmio.elevatedBackground,
      elevation: 10.0,
      shape: RoundedSuperellipseBorder(
        borderRadius: const BorderRadius.all(
          Radius.circular(GlasmioShapes.mediumRadius),
        ),
        side: BorderSide(
          color: glasmio.separator.withValues(alpha: 0.45),
          width: 0.6,
        ),
      ),
      position: RelativeRect.fromLTRB(dx, thisOffset.dy + 5, dx, 0),
      items: widget.itemBuilder(context),
      initialValue: value,
      requestFocus: false,
    ).then<void>((newValue) {
      if (!mounted) return;
      if (newValue == null || newValue == value) return;
      widget.onSelected(newValue, _refresh);
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glasmio = GlasmioColors.of(context);
    final (value, descStr) = widget.value();
    Widget title = KeyedSubtree(key: _key, child: widget.title);
    Widget? subtitle;
    Widget? trailing;
    final desc = Text(
      descStr,
      style: (widget.descStyle ?? theme.textTheme.labelMedium!).copyWith(
        color: widget.enabled ? glasmio.accent : glasmio.tertiaryContent,
        fontWeight: FontWeight.w500,
      ),
    );
    switch (widget.descPosType) {
      case DescPosType.subtitle:
        subtitle = desc;
        trailing = Icon(
          Icons.unfold_more_rounded,
          size: 18,
          color: widget.enabled
              ? glasmio.tertiaryContent
              : glasmio.tertiaryContent.withValues(alpha: 0.5),
        );
      case DescPosType.title:
        title = Row(
          spacing: 12,
          mainAxisSize: .min,
          children: [title, desc],
        );
        trailing = Icon(
          Icons.unfold_more_rounded,
          size: 18,
          color: glasmio.tertiaryContent,
        );
      case DescPosType.trailing:
        trailing = Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            desc,
            Icon(
              Icons.unfold_more_rounded,
              size: 17,
              color: glasmio.tertiaryContent,
            ),
          ],
        );
    }
    return ListTile(
      dense: widget.dense,
      safeArea: widget.safeArea,
      enabled: widget.enabled,
      onTapUp: (details) => _showButtonMenu(details, value),
      leading: widget.leading,
      title: title,
      titleTextStyle:
          widget.titleStyle ??
          theme.textTheme.titleMedium!.copyWith(color: glasmio.content),
      subtitle: subtitle,
      trailing: trailing,
    );
  }
}
