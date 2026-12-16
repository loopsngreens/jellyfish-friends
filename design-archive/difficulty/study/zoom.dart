import 'dart:async';

import 'package:flutter/widgets.dart';

/// Board coordinates are unchanged. The visual transform and hit testing
/// share one matrix. Pointer locations live only for the current gesture.
class BoardView extends ChangeNotifier {
  BoardView(this.onChange);
  final void Function(String action, int percent) onChange;
  final _points = <int, Offset>{};
  Size _size = Size.zero;
  double _scale = 1;
  Offset _offset = Offset.zero;
  bool get enlarged => _scale > 1;
  int get percent => (_scale * 100).round();
  bool _blocked = false;
  bool get allowTap => !_blocked;
  bool _pinching = false;
  bool _moved = false;
  Offset _origin = Offset.zero;
  Offset _anchor = Offset.zero;
  double _startDistance = 0;
  double _startScale = 1;

  void reset() {
    _points.clear();
    _blocked = _pinching = _moved = false;
    _scale = 1;
    _offset = Offset.zero;
    notifyListeners();
  }

  void fit() {
    if (_points.isNotEmpty || !enlarged) return;
    reset();
    onChange('fit', 100);
  }

  Offset get _center => _points.length == 1
      ? _points.values.first
      : (_points.values.first + _points.values.elementAt(1)) / 2;
  double get _distance =>
      (_points.values.first - _points.values.elementAt(1)).distance;

  void _begin() {
    _origin = _center;
    _anchor = (_origin - _offset) / _scale;
    _startScale = _scale;
    if (_points.length >= 2) {
      _blocked = _pinching = true;
      _startDistance = _distance.clamp(1.0, double.infinity);
    }
  }

  void _down(PointerDownEvent e) {
    if (_points.isEmpty) _blocked = _pinching = _moved = false;
    _points[e.pointer] = e.localPosition;
    _begin();
  }

  Offset _bound(Offset value) => Offset(
    value.dx.clamp(_size.width * (1 - _scale), 0.0),
    value.dy.clamp(_size.height * (1 - _scale), 0.0),
  );

  void _move(PointerMoveEvent e) {
    if (!_points.containsKey(e.pointer)) return;
    _points[e.pointer] = e.localPosition;
    if (!_blocked && (_center - _origin).distance < 9) return;
    _blocked = true;
    final previous = _scale;
    if (_points.length >= 2) {
      _scale = (_startScale * _distance / _startDistance).clamp(1.0, 2.0);
      if (_scale < 1.005) _scale = 1;
    }
    final next = _bound(_center - _anchor * _scale);
    if (_offset == next && previous == _scale) return;
    _moved = true;
    _offset = next;
    notifyListeners();
  }

  void _end(PointerEvent e) {
    if (_points.remove(e.pointer) == null) return;
    if (_points.isNotEmpty) {
      _begin();
      return;
    }
    if (_moved) onChange(_pinching ? 'pinch' : 'pan', percent);
    // The tap recognizer can run later in this same pointer-up dispatch.
    scheduleMicrotask(() {
      if (_points.isEmpty) _blocked = false;
    });
  }

  Widget viewport(Size size, Widget child) {
    if (_size != size) {
      _size = size;
      _offset = _bound(_offset);
      if (_points.isNotEmpty) _begin();
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: ClipRect(
        child: ListenableBuilder(
          listenable: this,
          child: child,
          builder: (_, board) => Transform(
            key: const ValueKey('study-zoom'),
            transform: Matrix4.identity()
              ..translateByDouble(_offset.dx, _offset.dy, 0, 1)
              ..scaleByDouble(_scale, _scale, 1, 1),
            child: board,
          ),
        ),
      ),
    );
  }
}
