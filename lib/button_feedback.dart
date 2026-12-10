import 'dart:async' show Timer;

import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:material_ui/material_ui.dart';

class ButtonFeedback extends StatefulWidget {
  const ButtonFeedback({super.key, required this.builder});

  final Widget Function(WidgetStatesController states) builder;

  @override
  State<ButtonFeedback> createState() => _ButtonFeedbackState();
}

class _ButtonFeedbackState extends State<ButtonFeedback> {
  late final _states = WidgetStatesController()..addListener(_updatePress);
  bool _pressed = false;
  Timer? _release;

  void _updatePress() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed) {
      _release?.cancel();
      _release = null;
    }
    if (pressed == _pressed) return;
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updatePress();
      });
      return;
    }
    if (pressed) {
      setState(() => _pressed = true);
    } else {
      _release ??= Timer(const Duration(milliseconds: 55), () {
        _release = null;
        setState(() => _pressed = false);
      });
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ButtonScale(pressed: _pressed, child: widget.builder(_states));
}

class ButtonScale extends StatelessWidget {
  const ButtonScale({super.key, required this.pressed, required this.child});

  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: pressed ? .96 : 1.0),
      duration: Duration(milliseconds: pressed ? 85 : 150),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, transformHitTests: false, child: child),
    );
  }
}
