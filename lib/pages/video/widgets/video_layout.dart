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

// ignore_for_file: library_private_types_in_public_api

import 'dart:math' as math;

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/slotted_helper.dart';
import 'package:PiliPlus/glasmio/core/glasmio_adaptive.dart';
import 'package:PiliPlus/pages/video/widgets/video_layout_constraints.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, Color, Paint, RenderObjectVisitor;
import 'package:flutter/widgets.dart';

enum _VideoType { appBar, player, body, intro, divider }

class VideoLayout
    extends SlottedMultiChildRenderObjectWidget<_VideoType, RenderBox> {
  const VideoLayout({
    super.key,
    required this.layoutType,

    required this.appBar,
    required this.player,
    required this.body,
    required this.intro,
    this.divider,

    required this.padding,
    required this.isVertical,
    required this.isPortrait,
    required this.isFullScreen,
    this.hingeBounds,
    this.rightFraction,
  });

  final VideoLayoutType layoutType;

  final Widget? appBar;
  final Widget player;
  final Widget body;
  final Widget? intro;
  final Widget? divider;

  final EdgeInsets padding;
  final bool isVertical;
  final bool isPortrait;
  final bool isFullScreen;
  final Rect? hingeBounds;
  final double? rightFraction;

  @override
  Iterable<_VideoType> get slots => _VideoType.values;

  @override
  Widget? childForSlot(slot) => switch (slot) {
    .appBar => appBar,
    .player => player,
    .body => body,
    .intro => intro,
    .divider => divider,
  };

  @override
  _RenderVideoLayout createRenderObject(BuildContext context) {
    return _RenderVideoLayout(
      layoutType: layoutType,
      padding: padding,
      isVertical: isVertical,
      isPortrait: isPortrait,
      isFullScreen: isFullScreen,
      hingeBounds: hingeBounds,
      rightFraction: rightFraction,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderVideoLayout renderObject,
  ) {
    renderObject
      ..layoutType = layoutType
      ..padding = padding
      ..isVertical = isVertical
      ..isPortrait = isPortrait
      ..isFullScreen = isFullScreen
      ..hingeBounds = hingeBounds
      ..rightFraction = rightFraction;
  }
}

class _RenderVideoLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<_VideoType, RenderBox> {
  RenderBox? get appBar => childForSlot(.appBar);
  RenderBox get player => childForSlot(.player)!;
  RenderBox get body => childForSlot(.body)!;
  RenderBox? get intro => childForSlot(.intro);
  RenderBox? get divider => childForSlot(.divider);

  static final Paint _hingePaint = Paint()..color = const Color(0xFF000000);

  _RenderVideoLayout({
    required this._layoutType,
    required this._padding,
    required this._isVertical,
    required this._isPortrait,
    required this._isFullScreen,
    this._hingeBounds,
    this._rightFraction,
  });

  VideoLayoutType _layoutType;
  set layoutType(VideoLayoutType value) {
    if (_layoutType == value) return;
    _layoutType = value;
    markNeedsLayout();
  }

  EdgeInsets _padding;
  EdgeInsets get padding => _padding;
  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  bool _isVertical;
  bool get isVertical => _isVertical;
  set isVertical(bool value) {
    if (_isVertical == value) return;
    _isVertical = value;
    markNeedsLayout();
  }

  bool _isPortrait;
  bool get isPortrait => _isPortrait;
  set isPortrait(bool value) {
    if (_isPortrait == value) return;
    _isPortrait = value;
    markNeedsLayout();
  }

  bool _isFullScreen;
  bool get isFullScreen => _isFullScreen;
  set isFullScreen(bool value) {
    if (_isFullScreen == value) return;
    _isFullScreen = value;
    markNeedsLayout();
  }

  Rect? _hingeBounds;
  set hingeBounds(Rect? value) {
    if (_hingeBounds == value) return;
    _hingeBounds = value;
    markNeedsLayout();
  }

  double? _rightFraction;
  set rightFraction(double? value) {
    if (_rightFraction == value) return;
    _rightFraction = value;
    markNeedsLayout();
  }

  Rect? _paintedHingeBand;

  bool get _isTabletop => _layoutType == VideoLayoutType.TABLETOP;
  bool get _isBook => _layoutType == VideoLayoutType.BOOK;

  @override
  void performLayout() {
    final constraints = this.constraints;
    final maxWidth = constraints.maxWidth;
    final maxHeight = constraints.maxHeight;
    size = constraints.biggest;
    _paintedHingeBand = null;

    if (_layoutType == VideoLayoutType.V) {
      throw ArgumentError('VideoLayout does not handle VideoLayoutType.V');
    }

    final player = this.player;

    // Half-folded horizontal tabletop hover: upper screen = video player,
    // lower screen = PiliPlus native intro/comments/playlist tabs.
    if (_isTabletop) {
      final hinge = _hingeBounds;
      final double hingeTop = hinge != null
          ? clampDouble(hinge.top, maxHeight * 0.25, maxHeight * 0.75)
          : maxHeight * 0.5;
      final double hingeBottom = hinge != null
          ? clampDouble(hinge.bottom, hingeTop, maxHeight * 0.80)
          : hingeTop;

      final appBar = this.appBar;
      if (appBar != null) {
        appBar.layout(BoxConstraints.tight(Size(maxWidth, 0.0)));
        setOffset(appBar, .zero);
      }

      final playerSize = Size(maxWidth, math.max(0.0, hingeTop));
      player.layout(BoxConstraints.tight(playerSize));
      setOffset(player, .zero);

      if (hingeBottom > hingeTop) {
        _paintedHingeBand = Rect.fromLTRB(0.0, hingeTop, maxWidth, hingeBottom);
      }

      final double lowerWidth = math.max(0.0, maxWidth - padding.horizontal);
      final double lowerHeight = math.max(0.0, maxHeight - hingeBottom);
      final body = this.body;
      body.layout(BoxConstraints.tight(Size(lowerWidth, lowerHeight)));
      setOffset(body, Offset(padding.left, hingeBottom));

      final intro = this.intro;
      if (intro != null) {
        intro.layout(BoxConstraints.tight(Size.zero));
        setOffset(intro, Offset(0.0, hingeBottom));
      }
      final divider = this.divider;
      if (divider != null) {
        divider.layout(BoxConstraints.tight(Size.zero));
        setOffset(divider, Offset(0.0, hingeTop));
      }
      return;
    }

    Size appBarSize = .zero;
    final appBar = this.appBar;
    if (appBar != null) {
      appBarSize = Size(maxWidth, isFullScreen ? 0.0 : padding.top);
      appBar.layout(BoxConstraints.tight(appBarSize));
      setOffset(appBar, .zero);
    }

    double playerWidth, playerHeight, rightWidth, rightStart;
    if (isFullScreen) {
      playerWidth = maxWidth;
      playerHeight = maxHeight;
      rightWidth = 0.0;
      rightStart = maxWidth;
    } else if (_isBook && _hingeBounds != null) {
      final hinge = _hingeBounds!;
      playerWidth = clampDouble(hinge.left, maxWidth * 0.35, maxWidth * 0.65);
      rightStart = clampDouble(
        hinge.right,
        playerWidth,
        math.max(playerWidth, maxWidth - 200.0),
      );
      rightWidth = math.max(0.0, maxWidth - rightStart);
      if (rightStart > playerWidth) {
        _paintedHingeBand = Rect.fromLTRB(
          playerWidth,
          appBarSize.height,
          rightStart,
          maxHeight,
        );
      }
      final double availableHeight =
          (maxHeight - appBarSize.height).clamp(160.0, math.max(160.0, maxHeight));
      final double maxPlayerHeight =
          availableHeight * (maxHeight < 460.0 ? 0.62 : 0.68);
      final double naturalHeight =
          math.max(0.0, playerWidth - padding.left) / Style.aspectRatio16x9;
      playerHeight = naturalHeight.clamp(
        math.min(150.0, maxPlayerHeight),
        maxPlayerHeight,
      );
    } else {
      if (_rightFraction != null) {
        final double clampedFraction = clampDouble(_rightFraction!, 0.24, 0.56);
        rightWidth = clampDouble(
          maxWidth * clampedFraction,
          240.0,
          math.max(240.0, maxWidth - 300.0),
        );
        playerWidth = math.max(0.0, maxWidth - rightWidth);
      } else {
        final split = GlasmioAdaptivePolicy.videoSplitWidths(maxWidth);
        playerWidth = split.playerWidth;
        rightWidth = split.rightWidth;
      }
      rightStart = playerWidth;
      final double availableHeight =
          (maxHeight - appBarSize.height).clamp(160.0, math.max(160.0, maxHeight));
      final double maxPlayerHeight =
          availableHeight * (maxHeight < 460.0 ? 0.62 : 0.68);
      final double naturalHeight =
          math.max(0.0, playerWidth - padding.left) / Style.aspectRatio16x9;
      playerHeight = naturalHeight.clamp(
        math.min(150.0, maxPlayerHeight),
        maxPlayerHeight,
      );
    }

    final playerSize = Size(
      isFullScreen ? playerWidth : math.max(0.0, playerWidth - padding.left),
      math.max(0.0, playerHeight),
    );
    player.layout(BoxConstraints.tight(playerSize));
    setOffset(
      player,
      Offset(isFullScreen ? 0.0 : padding.left, appBarSize.height),
    );

    if (!isFullScreen) {
      final intro = this.intro;
      if (intro != null) {
        final dy = appBarSize.height + playerHeight;
        final introSize = Size(
          math.max(0.0, playerWidth - padding.left),
          math.max(0.0, maxHeight - dy),
        );
        intro.layout(BoxConstraints.tight(introSize));
        setOffset(intro, Offset(padding.left, dy));
      }

      final body = this.body;
      final bodySize = Size(
        math.max(0.0, rightWidth - padding.right),
        math.max(0.0, maxHeight - appBarSize.height),
      );
      body.layout(BoxConstraints.tight(bodySize));
      setOffset(body, Offset(rightStart, appBarSize.height));

      final divider = this.divider;
      if (divider != null) {
        const double dividerHitWidth = 18.0;
        final dividerSize = Size(
          dividerHitWidth,
          math.max(0.0, maxHeight - appBarSize.height),
        );
        divider.layout(BoxConstraints.tight(dividerSize));
        setOffset(
          divider,
          Offset(
            clampDouble(
              playerWidth - dividerHitWidth * 0.5,
              0.0,
              math.max(0.0, maxWidth - dividerHitWidth),
            ),
            appBarSize.height,
          ),
        );
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void doPaint(RenderBox? child) {
      if (child != null) {
        context.paintChild(child, getOffset(child) + offset);
      }
    }

    doPaint(player);
    if (_paintedHingeBand != null) {
      context.canvas.drawRect(_paintedHingeBand!.shift(offset), _hingePaint);
    }
    doPaint(appBar);
    if (_isTabletop) {
      doPaint(body);
    } else if (!_isFullScreen) {
      doPaint(body);
      doPaint(intro);
      doPaint(divider);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_isTabletop) {
      if (onHitTest(body, result, position: position)) return true;
      return onHitTest(player, result, position: position);
    }
    if (_isFullScreen) {
      return onHitTest(player, result, position: position);
    }
    final divider = this.divider;
    if (divider != null && onHitTest(divider, result, position: position)) {
      return true;
    }
    for (final child in children) {
      if (identical(child, divider)) continue;
      if (onHitTest(child, result, position: position)) return true;
    }
    return false;
  }

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    if (_isTabletop) {
      visitor(player);
      visitor(body);
      return;
    }
    if (_isFullScreen) {
      visitor(player);
    } else {
      super.visitChildren(visitor);
    }
  }
}
