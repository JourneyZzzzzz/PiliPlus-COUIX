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

// ignore_for_file: constant_identifier_names

import 'dart:ui' show Rect;

import 'package:PiliPlus/glasmio/core/glasmio_adaptive.dart';
import 'package:PiliPlus/utils/extension/size_ext.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/rendering.dart' show BoxConstraints;

enum VideoLayoutType { V, HLV, HLH, HSV, HSH, SV, SH, TABLETOP, BOOK }

VideoLayoutType defineVideoLayoutType(
  BoxConstraints constraints, {
  required bool horizontalScreen,
  required bool isVertical,
  Rect? hingeBounds,
  bool enableHoverMode = false,
}) {
  if (enableHoverMode && hingeBounds != null) {
    return hingeBounds.width > hingeBounds.height
        ? VideoLayoutType.TABLETOP
        : VideoLayoutType.BOOK;
  }
  if (GlasmioAdaptivePolicy.shouldUseVideoSplit(constraints.biggest)) {
    return .HLH;
  }
  if (!horizontalScreen) return .V;
  return constraints.isPortrait ? .V : .HLH;
}

class VideoLayoutConstraints extends BoxConstraints {
  const VideoLayoutConstraints({
    super.minWidth,
    super.maxWidth,
    super.minHeight,
    super.maxHeight,
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  });

  VideoLayoutConstraints.tight(
    super.size, {
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.tight();

  const VideoLayoutConstraints.tightFor({
    super.width,
    super.height,
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.tightFor();

  const VideoLayoutConstraints.tightForFinite({
    super.width,
    super.height,
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.tightForFinite();

  VideoLayoutConstraints.loose(
    super.size, {
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.loose();

  const VideoLayoutConstraints.expand({
    super.width,
    super.height,
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.expand();

  VideoLayoutConstraints.fromViewConstraints(
    super.constraints, {
    required this.theme,
    required this.isVertical,
    required this.padding,
    required this.layoutType,
    this.hingeBounds,
    this.rightFraction,
  }) : super.fromViewConstraints();

  final int theme;
  final bool isVertical;
  final EdgeInsets padding;
  final VideoLayoutType layoutType;
  final Rect? hingeBounds;
  final double? rightFraction;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is VideoLayoutConstraints &&
        other.theme == theme &&
        other.layoutType == layoutType &&
        other.isVertical == isVertical &&
        other.padding == padding &&
        other.hingeBounds == hingeBounds &&
        other.rightFraction == rightFraction &&
        other.minWidth == minWidth &&
        other.maxWidth == maxWidth &&
        other.minHeight == minHeight &&
        other.maxHeight == maxHeight;
  }

  @override
  int get hashCode => Object.hash(
    theme,
    layoutType,
    isVertical,
    padding,
    hingeBounds,
    rightFraction,
    minWidth,
    maxWidth,
    minHeight,
    maxHeight,
  );

  @override
  String toString() {
    return 'VideoLayoutConstraints(theme=$theme, layoutType=$layoutType, isVertical=$isVertical, padding=$padding, hingeBounds=$hingeBounds, rightFraction=$rightFraction), ${super.toString()}';
  }
}
