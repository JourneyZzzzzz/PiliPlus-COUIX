// Structural pass-through replacement for pull-to-refresh.
//
// Pull-to-refresh spinners are intentionally disabled across the app to
// eliminate top-bar occlusion and ticker/layout overhead; feeds refresh
// continuously via downward infinite scrolling (`onLoadMore`) and programmatic
// `show()` triggers (e.g., tapping the active navigation tab).

import 'package:PiliPlus/common/widgets/scroll_behavior.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show BouncingScrollPhysicsExt;
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart' hide RefreshIndicator;
import 'package:piliplus_share/refresh_scroll_physics_mixin.dart';

const kIndicatorSize = 49.0;

double _displacement = Pref.refreshDisplacement;
double get displacement => _displacement;
set displacement(double value) {
  if (_displacement == value) return;
  _displacement = value;
}

double get refreshDragExtent => (_displacement + kIndicatorSize) * 1.5;

enum RefreshIndicatorStatus {
  drag,
  snap,
  refresh,
  done,
  canceled,
}

class RefreshIndicator extends StatefulWidget {
  const RefreshIndicator({
    super.key,
    required this.onRefresh,
    this.color,
    this.backgroundColor,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.strokeWidth = RefreshProgressIndicator.defaultStrokeWidth,
    this.elevation = 2.0,
    this.isClampingScrollPhysics = false,
    required this.child,
  }) : assert(elevation >= 0.0);

  final Widget child;
  final RefreshCallback onRefresh;
  final Color? color;
  final Color? backgroundColor;
  final ScrollNotificationPredicate notificationPredicate;
  final double strokeWidth;
  final double elevation;
  final bool isClampingScrollPhysics;

  @override
  RefreshIndicatorState createState() => RefreshIndicatorState();
}

class RefreshIndicatorState extends State<RefreshIndicator> {
  Future<void> show({bool atTop = true}) => widget.onRefresh();

  @override
  Widget build(BuildContext context) => widget.child;
}

// ignore: camel_case_types
typedef refreshIndicator = RefreshIndicator;

class RefreshScrollBehavior extends CustomScrollBehavior {
  const RefreshScrollBehavior({
    required this.scrollPhysics,
  });

  final RefreshScrollPhysicsMixin scrollPhysics;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return scrollPhysics;
  }
}

class RefreshScrollPhysics extends ClampingScrollPhysics
    with RefreshScrollPhysicsMixin {
  const RefreshScrollPhysics({
    super.parent,
    required this.onDrag,
  });

  @override
  final OnDrag onDrag;

  @override
  RefreshScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return RefreshScrollPhysics(parent: buildParent(ancestor), onDrag: onDrag);
  }
}

class RefreshScrollPhysicsIOS extends BouncingScrollPhysicsExt
    with RefreshScrollPhysicsMixin {
  const RefreshScrollPhysicsIOS({super.parent, required this.onDrag});

  @override
  final OnDrag onDrag;

  @override
  RefreshScrollPhysicsIOS applyTo(ScrollPhysics? ancestor) {
    return RefreshScrollPhysicsIOS(
      parent: buildParent(ancestor),
      onDrag: onDrag,
    );
  }
}
