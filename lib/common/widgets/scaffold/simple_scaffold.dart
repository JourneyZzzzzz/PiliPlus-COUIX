// ignore_for_file: library_private_types_in_public_api

/*
 * This file is part of PiliPlus
 *
 * PiliPlus is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PiliPlus is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with PiliPlus.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/slotted_layout_helper.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:flutter/rendering.dart' show ChildLayoutHelper;
import 'package:material_ui/material_ui.dart';

class SimpleScaffold extends StatefulWidget {
  const SimpleScaffold({
    super.key,
    this.backgroundColor,
    this.fab,
    this.appBar,
    this.extendBodyBehindAppBar = false,
    required this.body,
  });

  final Color? backgroundColor;
  final Widget? fab;
  final Widget? appBar;
  final Widget body;
  final bool extendBodyBehindAppBar;

  @override
  State<SimpleScaffold> createState() => _SimpleScaffoldState();
}

class _SimpleScaffoldState extends State<SimpleScaffold> {
  final _backdropController = GlasmioBackdropController();

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    Widget sampledBody = widget.body;
    Widget? resolvedAppBar = widget.appBar;

    if (widget.extendBodyBehindAppBar && resolvedAppBar != null) {
      final double topInset = MediaQuery.viewPaddingOf(context).top;
      final double barHeight = topInset + kToolbarHeight;
      sampledBody = GlasmioProgressiveTopBlur(
        blurHeight: barHeight + 28.0,
        child: GlasmioHeaderInset(
          height: barHeight,
          child: sampledBody,
        ),
      );
    } else if (resolvedAppBar != null) {
      final Color barFill = glasmio.groupedBackground.withValues(
        alpha: reduced ? 1.0 : (glasmio.isDark ? 0.68 : 0.72),
      );
      final Color borderColor = glasmio.isDark
          ? Colors.white.withValues(alpha: 0.12)
          : glasmio.separator.withValues(alpha: 0.34);
      resolvedAppBar = ClipRect(
        child: reduced
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: barFill,
                  border: Border(
                    bottom: BorderSide(color: borderColor, width: 0.5),
                  ),
                ),
                child: resolvedAppBar,
              )
            : BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: 10.0,
                  sigmaY: 10.0,
                  tileMode: ui.TileMode.clamp,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: barFill,
                    border: Border(
                      bottom: BorderSide(color: borderColor, width: 0.5),
                    ),
                  ),
                  child: resolvedAppBar,
                ),
              ),
      );
    }

    return GlasmioBackdropScope(
      controller: _backdropController,
      child: Material(
        color: widget.backgroundColor ?? glasmio.groupedBackground,
        child: ScaffoldLayout(
          fab: widget.fab,
          appBar: resolvedAppBar,
          body: GlasmioBackdropSource(
            controller: _backdropController,
            child: sampledBody,
          ),
          extendBodyBehindAppBar: widget.extendBodyBehindAppBar,
        ),
      ),
    );
  }
}

enum ScaffoldType { fab, appBar, body }

class ScaffoldLayout
    extends SlottedMultiChildRenderObjectWidget<ScaffoldType, RenderBox> {
  const ScaffoldLayout({
    super.key,
    this.fab,
    this.appBar,
    this.extendBodyBehindAppBar = false,
    required this.body,
  });

  final Widget? fab;
  final Widget? appBar;
  final Widget body;
  final bool extendBodyBehindAppBar;

  @override
  Iterable<ScaffoldType> get slots => ScaffoldType.values;

  @override
  Widget? childForSlot(slot) => switch (slot) {
    .fab => fab,
    .appBar => appBar,
    .body => body,
  };

  @override
  _RenderScaffoldLayout createRenderObject(BuildContext context) {
    return _RenderScaffoldLayout(
      extendBodyBehindAppBar: extendBodyBehindAppBar,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScaffoldLayout renderObject,
  ) {
    renderObject.extendBodyBehindAppBar = extendBodyBehindAppBar;
  }
}

class _RenderScaffoldLayout extends RenderBox
    with
        SlottedContainerRenderObjectMixin<ScaffoldType, RenderBox>,
        SlottedLayoutMixin {
  RenderBox? get fab => childForSlot(.fab);
  RenderBox? get appBar => childForSlot(.appBar);
  RenderBox get body => childForSlot(.body)!;

  _RenderScaffoldLayout({
    required this._extendBodyBehindAppBar,
  });

  bool _extendBodyBehindAppBar;
  set extendBodyBehindAppBar(bool value) {
    if (_extendBodyBehindAppBar == value) return;
    _extendBodyBehindAppBar = value;
    markNeedsLayout();
  }

  @override
  Iterable<ScaffoldType> get slots => ScaffoldType.values;

  @override
  void performLayout() {
    final constraints = this.constraints;
    size = constraints.biggest;

    final Offset bodyOffset;
    final BoxConstraints bodyConstraints;

    final appBar = this.appBar;
    if (appBar != null) {
      final appBarHeight = ChildLayoutHelper.layoutChild(
        appBar,
        BoxConstraints.tightFor(width: constraints.maxWidth),
      ).height;
      setOffset(appBar, .zero);

      if (_extendBodyBehindAppBar) {
        bodyOffset = .zero;
        bodyConstraints = constraints;
      } else {
        bodyOffset = Offset(0, appBarHeight);
        bodyConstraints = BoxConstraints.tightFor(
          width: constraints.maxWidth,
          height: math.max(constraints.maxHeight - appBarHeight, 0.0),
        );
      }
    } else {
      bodyOffset = .zero;
      bodyConstraints = constraints;
    }

    final body = this.body..layout(bodyConstraints);
    setOffset(body, bodyOffset);

    final fab = this.fab;
    if (fab != null) {
      final fabSize = ChildLayoutHelper.layoutChild(fab, constraints.loosen());
      setOffset(
        fab,
        Offset(
          constraints.maxWidth - fabSize.width,
          constraints.maxHeight - fabSize.height,
        ),
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void doPaint(RenderBox? child) {
      if (child != null) {
        context.paintChild(child, getOffset(child) + offset);
      }
    }

    doPaint(body);
    doPaint(appBar);
    doPaint(fab);
  }
}
