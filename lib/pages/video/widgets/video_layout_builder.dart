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

// ignore_for_file: library_private_types_in_public_api, invalid_use_of_protected_member

import 'dart:ui' show Rect;

import 'package:PiliPlus/pages/video/widgets/video_layout_constraints.dart';
import 'package:flutter/rendering.dart'
    show
        RenderObjectWithChildMixin,
        RenderObjectWithLayoutCallbackMixin,
        BoxHitTestResult,
        Constraints;
import 'package:flutter/widgets.dart';

class VideoLayoutBuilder extends AbstractLayoutBuilder<VideoLayoutConstraints> {
  const VideoLayoutBuilder({
    super.key,
    required this.theme,
    required this.isVertical,
    required this.horizontalScreen,
    required this.padding,
    this.hingeBounds,
    this.enableHoverMode = false,
    this.rightFraction,
    required this.builder,
  });

  final int theme;
  final bool isVertical;
  final bool horizontalScreen;
  final EdgeInsets padding;
  final Rect? hingeBounds;
  final bool enableHoverMode;
  final double? rightFraction;

  @override
  final Widget Function(BuildContext context, VideoLayoutConstraints layoutInfo)
  builder;

  @override
  RenderObjectElement createElement() => _LayoutBuilderElement(this);

  @override
  _RenderVideoLayoutBuilder createRenderObject(BuildContext context) =>
      _RenderVideoLayoutBuilder(
        theme: theme,
        padding: padding,
        isVertical: isVertical,
        horizontalScreen: horizontalScreen,
        hingeBounds: hingeBounds,
        enableHoverMode: enableHoverMode,
        rightFraction: rightFraction,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderVideoLayoutBuilder renderObject,
  ) {
    renderObject
      ..theme = theme
      ..padding = padding
      ..isVertical = isVertical
      ..horizontalScreen = horizontalScreen
      ..hingeBounds = hingeBounds
      ..enableHoverMode = enableHoverMode
      ..rightFraction = rightFraction;
  }
}

class _LayoutBuilderElement
    extends LayoutBuilderElement<VideoLayoutConstraints> {
  _LayoutBuilderElement(super.widget);

  static bool _isSameLayout(
    VideoLayoutConstraints? lastLayoutInfo,
    VideoLayoutConstraints layoutInfo,
  ) {
    return lastLayoutInfo != null &&
        lastLayoutInfo.theme == layoutInfo.theme &&
        lastLayoutInfo.padding == layoutInfo.padding &&
        lastLayoutInfo.layoutType == layoutInfo.layoutType &&
        lastLayoutInfo.isVertical == layoutInfo.isVertical &&
        lastLayoutInfo.hingeBounds == layoutInfo.hingeBounds &&
        lastLayoutInfo.rightFraction == layoutInfo.rightFraction;
  }

  VideoLayoutConstraints? _lastLayoutInfo;

  @override
  void rebuildWithConstraints(Constraints c) {
    final layoutInfo = renderObject.layoutInfo;
    if (_isSameLayout(_lastLayoutInfo, layoutInfo)) {
      return;
    }
    _lastLayoutInfo = layoutInfo;
    super.rebuildWithConstraints(c);
  }
}

class _RenderVideoLayoutBuilder extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<VideoLayoutConstraints, RenderBox> {
  _RenderVideoLayoutBuilder({
    required this._theme,
    required this._isVertical,
    required this._horizontalScreen,
    required this._padding,
    this._hingeBounds,
    this._enableHoverMode = false,
    this._rightFraction,
  });

  int _theme;
  set theme(int value) {
    if (_theme == value) return;
    _theme = value;
    markNeedsLayout();
  }

  bool _isVertical;
  set isVertical(bool value) {
    if (_isVertical == value) return;
    _isVertical = value;
    markNeedsLayout();
  }

  bool _horizontalScreen;
  set horizontalScreen(bool value) {
    if (_horizontalScreen == value) return;
    _horizontalScreen = value;
    markNeedsLayout();
  }

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  Rect? _hingeBounds;
  set hingeBounds(Rect? value) {
    if (_hingeBounds == value) return;
    _hingeBounds = value;
    markNeedsLayout();
  }

  bool _enableHoverMode;
  set enableHoverMode(bool value) {
    if (_enableHoverMode == value) return;
    _enableHoverMode = value;
    markNeedsLayout();
  }

  double? _rightFraction;
  set rightFraction(double? value) {
    if (_rightFraction == value) return;
    _rightFraction = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    layoutInfo = VideoLayoutConstraints.tightFor(
      theme: _theme,
      padding: _padding,
      isVertical: _isVertical,
      hingeBounds: _hingeBounds,
      rightFraction: _rightFraction,
      layoutType: defineVideoLayoutType(
        constraints,
        horizontalScreen: _horizontalScreen,
        isVertical: _isVertical,
        hingeBounds: _hingeBounds,
        enableHoverMode: _enableHoverMode,
      ),
      width: constraints.maxWidth,
      height: constraints.maxHeight,
    );
    runLayoutCallback();
    child!.layout(constraints);
    size = constraints.biggest;
  }

  @override
  late VideoLayoutConstraints layoutInfo;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return child!.hitTest(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(child!, offset);
  }
}
