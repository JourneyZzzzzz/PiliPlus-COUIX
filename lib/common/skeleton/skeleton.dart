import 'dart:async' show Timer;

import 'package:material_ui/material_ui.dart';

/// Apple HIG anti-flash placeholder wrapper:
/// - Suppresses skeleton flash completely for fast loads (< 220ms).
/// - If a network fetch genuinely takes longer than 220ms, gently fades in a
///   calm, static, low-contrast placeholder without per-item `ShaderMask`
///   offscreen `saveLayer` beams or ticking `AnimationController`s.
class Skeleton extends StatefulWidget {
  final Widget child;

  const Skeleton({super.key, required this.child});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> {
  static const Duration _kGraceDelay = Duration(milliseconds: 220);
  static const Duration _kFadeDuration = Duration(milliseconds: 180);

  Timer? _delayTimer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _delayTimer = Timer(_kGraceDelay, () {
      if (mounted) {
        setState(() => _visible = true);
      }
    });
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      return Opacity(opacity: _visible ? 0.55 : 0.0, child: widget.child);
    }
    return AnimatedOpacity(
      opacity: _visible ? 0.55 : 0.0,
      duration: _kFadeDuration,
      curve: Curves.easeOut,
      child: widget.child,
    );
  }
}
