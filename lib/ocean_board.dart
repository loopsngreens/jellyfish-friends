import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'puzzle.dart';

const _boardCornerRadius = 18.0;

enum OceanBackdrop {
  sunnyCove('sunny-cove.webp'),
  seaGlass('sea-glass.webp'),
  coralGarden('coral-garden.webp');

  const OceanBackdrop(this.file);

  final String file;

  AssetImage get image => AssetImage('assets/backgrounds/$file');
}

const _assetRoot = 'assets/jellyfish/';
const _domes = [
  Color(0xffa9ddeb),
  Color(0xffedb3c1),
  Color(0xffc7b4ea),
  Color(0xffabd8b7),
  Color(0xfff2d88d),
  Color(0xffefc28d),
  Color(0xffecada7),
  Color(0xff8dd5cc),
];

enum JellyFace { boy, girl }

const _faces = {
  JellyFace.boy: {
    JellyEmotion.sad: AssetImage('${_assetRoot}m_01_sad.png'),
    JellyEmotion.calm: AssetImage('${_assetRoot}m_02_calm.png'),
    JellyEmotion.joyful: AssetImage('${_assetRoot}m_03_joyful.png'),
    JellyEmotion.confused: AssetImage('${_assetRoot}m_04_confused.png'),
  },
  JellyFace.girl: {
    JellyEmotion.sad: AssetImage('${_assetRoot}f_05_sad.png'),
    JellyEmotion.calm: AssetImage('${_assetRoot}f_06_calm.png'),
    JellyEmotion.joyful: AssetImage('${_assetRoot}f_07_joyful.png'),
    JellyEmotion.confused: AssetImage('${_assetRoot}f_08_confused.png'),
  },
};

void precacheJellyFaces(BuildContext context) {
  for (final variants in _faces.values) {
    for (final face in variants.values) {
      precacheImage(face, context);
    }
  }
}

class OceanBoard extends StatelessWidget {
  const OceanBoard({
    super.key,
    required this.game,
    required this.backdrop,
    required this.faces,
    required this.selected,
    required this.onJellyfish,
    required this.onBridge,
    required this.onBackground,
    this.highlighted,
    this.framed = true,
  });

  final Game game;
  final OceanBackdrop backdrop;
  final List<JellyFace> faces;
  final int? selected;
  final ValueChanged<int> onJellyfish;
  final ValueChanged<Bridge> onBridge;
  final VoidCallback onBackground;
  final int? highlighted;
  final bool framed;

  static const ratio = 7.55 / 6.55;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final emotions = game.emotions;
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_boardCornerRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: framed
                ? DecorationImage(image: backdrop.image, fit: BoxFit.fill)
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fish = game.puzzle.jellyfish;
              final grid = _Grid(constraints.biggest, fish);
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: onBackground,
                      excludeFromSemantics: true,
                      behavior: HitTestBehavior.opaque,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  for (final MapEntry(key: bridge, value: count)
                      in game.bridges.entries)
                    for (var lane = 0; lane < count; lane++)
                      TweenAnimationBuilder<double>(
                        key: ValueKey((bridge, lane)),
                        tween: Tween(begin: 0, end: 1),
                        duration: motion,
                        curve: Curves.easeOutCubic,
                        builder: (context, progress, child) => IgnorePointer(
                          child: CustomPaint(
                            painter: _BridgePainter(
                              grid: grid,
                              first: fish[bridge.from],
                              second: fish[bridge.to],
                              lane: count == 1 ? 0 : (lane == 0 ? -1 : 1),
                              progress: progress,
                            ),
                          ),
                        ),
                      ),
                  for (final (index, jelly) in fish.indexed)
                    Positioned.fromRect(
                      key: ValueKey((game.puzzle, index)),
                      rect: Rect.fromCenter(
                        center: grid.at(jelly.column, jelly.row),
                        width: grid.jellySize,
                        height: grid.jellySize,
                      ),
                      child: _BoardButton(
                        label:
                            'Медуза ${index + 1}. Число ${jelly.tentacles}. Свободных щупалец ${game.freeTentacles(index)}',
                        value: switch (emotions[index]) {
                          JellyEmotion.sad => 'Грустит',
                          JellyEmotion.calm => 'Спокойна',
                          JellyEmotion.joyful => 'Радуется',
                          JellyEmotion.confused => 'В замешательстве',
                        },
                        selected: selected == index,
                        onTap: () => onJellyfish(index),
                        builder: (context, focused) =>
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: selected == index ? 1.0 : 0.0,
                              ),
                              duration: motion,
                              curve: Curves.easeOutCubic,
                              builder: (context, extension, child) =>
                                  _JellySprite(
                                    number: jelly.tentacles,
                                    free: game.freeTentacles(index),
                                    face: faces[index],
                                    emotion: emotions[index],
                                    extension: extension,
                                    selected: selected == index,
                                    focused: focused,
                                    target: highlighted != null
                                        ? highlighted == index
                                        : selected != null &&
                                              game.canConnect(
                                                    selected!,
                                                    index,
                                                  ) ==
                                                  BridgeResult.allowed,
                                  ),
                            ),
                      ),
                    ),
                  for (final bridge in game.bridges.keys)
                    Positioned.fromRect(
                      key: ValueKey(bridge),
                      rect: grid.bridgeHitbox(
                        fish[bridge.from],
                        fish[bridge.to],
                      ),
                      child: _BoardButton(
                        label:
                            'Связь между медузами ${bridge.from + 1} и ${bridge.to + 1}. Убрать одно соединение',
                        onTap: () => onBridge(bridge),
                        builder: (context, focused) => DecoratedBox(
                          decoration: BoxDecoration(
                            color: focused ? const Color(0x334c9584) : null,
                            borderRadius: BorderRadius.circular(10),
                            border: focused
                                ? Border.all(color: const Color(0xff235e58))
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class JellyMark extends StatelessWidget {
  const JellyMark({
    super.key,
    this.size = 54,
    this.number = 3,
    this.free = 7,
    this.face = JellyFace.girl,
  });

  final double size;
  final int number;
  final int free;
  final JellyFace face;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: _JellySprite(
        number: number,
        free: free,
        face: face,
        emotion: JellyEmotion.joyful,
        mark: true,
      ),
    );
  }
}

class _Grid {
  _Grid(this.size, List<Jellyfish> fish)
    : step = math.min(size.width / 7.55, size.height / 6.55) {
    final centers = [for (final jelly in fish) at(jelly.column, jelly.row)];
    final gap = step * .045;
    final edgeGap = math.max(gap, _boardCornerRadius * (1 - 1 / math.sqrt2));
    var limit = size.shortestSide;
    for (final (i, center) in centers.indexed) {
      final edge = [
        center.dx,
        center.dy,
        size.width - center.dx,
        size.height - center.dy,
      ].reduce(math.min);
      limit = math.min(limit, (edge - edgeGap) / .61);
      for (final other in centers.skip(i + 1)) {
        final delta = other - center;
        // The preview extends at 45°, leaving the corridors to aligned neighbors clear.
        final reach = delta.dx == 0 || delta.dy == 0 ? 1.14 : 1.31;
        limit = math.min(limit, (delta.distance - gap) / reach);
      }
    }
    jellySize = math.max(0.0, limit);
  }

  final Size size;
  final double step;
  late final double jellySize;
  double get bridgeWidth => math.max(2.4, math.min(step * .96, 86) * .068);

  Offset at(int column, int row) => Offset(
    size.width / 2 + (column - (Puzzle.columns - 1) / 2) * step,
    size.height / 2 + (row - (Puzzle.rows - 1) / 2) * step,
  );

  Rect bridgeHitbox(Jellyfish first, Jellyfish second) {
    final a = at(first.column, first.row);
    final b = at(second.column, second.row);
    final middle = Offset.lerp(a, b, .5)!;
    final length = math.max((b - a).distance - jellySize, step * .16);
    final thickness = math.min(step * .84, 44.0);
    final horizontal = a.dy == b.dy;
    return Rect.fromCenter(
      center: middle,
      width: horizontal ? length : thickness,
      height: horizontal ? thickness : length,
    );
  }
}

class _BoardButton extends StatefulWidget {
  const _BoardButton({
    required this.label,
    required this.onTap,
    required this.builder,
    this.selected,
    this.value,
  });

  final String label;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, bool focused) builder;
  final bool? selected;
  final String? value;

  @override
  State<_BoardButton> createState() => _BoardButtonState();
}

class _BoardButtonState extends State<_BoardButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      selected: widget.selected,
      value: widget.value,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          child: widget.builder(context, _focused),
        ),
      ),
    );
  }
}

class _BridgePainter extends CustomPainter {
  const _BridgePainter({
    required this.grid,
    required this.first,
    required this.second,
    required this.lane,
    required this.progress,
  });

  final _Grid grid;
  final Jellyfish first;
  final Jellyfish second;
  final int lane;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0) return;
    final width = grid.bridgeWidth;
    final a = grid.at(first.column, first.row);
    final b = grid.at(second.column, second.row);
    final normal = a.dy == b.dy ? const Offset(0, 1) : const Offset(1, 0);
    final offset = normal * (lane * width * 1.1);
    final start = a + offset;
    final end = b + offset;
    final middle = (start + end) / 2;
    final bend = normal * (width * .65);
    final brush = Paint()
      ..color = const Color(0xff246b64)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;

    void drawTentacle(Offset root, Offset curl) {
      final tip = Offset.lerp(root, middle, progress)!;
      final near = Offset.lerp(root, tip, .25)! + curl;
      final far = Offset.lerp(root, tip, .6)!;
      canvas.drawPath(
        Path()
          ..moveTo(root.dx, root.dy)
          ..cubicTo(near.dx, near.dy, far.dx, far.dy, tip.dx, tip.dy),
        brush,
      );
    }

    drawTentacle(start, bend);
    drawTentacle(end, -bend);
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.lane != lane ||
      oldDelegate.first != first ||
      oldDelegate.second != second ||
      oldDelegate.grid.size != grid.size;
}

class _JellySprite extends StatelessWidget {
  const _JellySprite({
    required this.number,
    required this.free,
    required this.face,
    required this.emotion,
    this.extension = 0,
    this.selected = false,
    this.focused = false,
    this.target = false,
    this.mark = false,
  });

  final int number;
  final int free;
  final JellyFace face;
  final JellyEmotion emotion;
  final double extension;
  final bool selected;
  final bool focused;
  final bool target;
  final bool mark;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        child: SizedBox.square(
          dimension: 100,
          child: CustomPaint(
            painter: _JellyPainter(
              color: _domes[number - 1],
              free: free,
              extension: extension,
              selected: selected,
              focused: focused,
              target: target,
            ),
            child: Stack(
              children: [
                if (!mark)
                  Positioned(
                    top: 14,
                    left: 0,
                    right: 0,
                    child: Text(
                      '$number',
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xff183e46),
                        fontFamily: 'Nunito',
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
                Positioned(
                  top: mark ? 38 : 55,
                  left: mark ? 25 : 26,
                  width: mark ? 50 : 48,
                  height: mark ? 38 : 28,
                  child: Image(
                    image: _faces[face]![emotion]!,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JellyPainter extends CustomPainter {
  const _JellyPainter({
    required this.color,
    required this.free,
    required this.extension,
    required this.selected,
    required this.focused,
    required this.target,
  });

  final Color color;
  final int free;
  final double extension;
  final bool selected;
  final bool focused;
  final bool target;

  @override
  void paint(Canvas canvas, Size size) {
    final rim = Color.lerp(color, const Color(0xff254b58), .62)!;
    final body = Path()
      ..moveTo(5, 66)
      ..cubicTo(10, 30, 23, 8, 47, 8)
      ..cubicTo(70, 5, 86, 27, 95, 64)
      ..cubicTo(100, 83, 83, 91, 72, 83)
      ..cubicTo(62, 94, 51, 88, 46, 85)
      ..cubicTo(35, 93, 23, 87, 20, 83)
      ..cubicTo(8, 86, 1, 78, 5, 66)
      ..close();
    final stroke = Paint()
      ..color = rim
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = color;
    for (var i = 0; i < free; i++) {
      final x = 50 + (i - (free - 1) / 2) * math.min(16, 64 / free);
      final rootY = 80 - (x - 50).abs() * .1;
      final curl = x < 50 ? -4.0 : 4.0;
      final stretch = i == free ~/ 2 ? extension * 11 : 0.0;
      final tip = Path()
        ..moveTo(x - 3, rootY)
        ..quadraticBezierTo(x - 3, 99 + stretch, x + curl, 102 + stretch)
        ..quadraticBezierTo(
          x + curl + 4,
          101 + stretch,
          x + curl + 3,
          97 + stretch,
        )
        ..quadraticBezierTo(x + 2, 94 + stretch, x + 3, rootY)
        ..close();
      canvas.drawPath(tip, fill);
      canvas.drawPath(tip, stroke);
    }
    if (selected) {
      canvas.drawPath(
        body,
        Paint()
          ..color = const Color(0xfffff7b9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    final highlight = Color.lerp(
      color,
      const Color(0xfffffbe8),
      selected ? .82 : .57,
    )!;
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [highlight, color],
        ).createShader(const Rect.fromLTWH(6, 8, 88, 79)),
    );
    canvas.drawPath(body, stroke);
    canvas.drawPath(
      Path()
        ..moveTo(18, 43)
        ..quadraticBezierTo(24, 27, 34, 25),
      Paint()
        ..color = const Color(0xaafffff5)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.8,
    );
    if (target) {
      final water = Paint()..color = const Color(0xffe9fffa);
      for (final (center, radius) in const [
        (Offset(84, 20), 5.0),
        (Offset(92, 10), 3.0),
      ]) {
        canvas.drawCircle(center, radius, water);
        canvas.drawCircle(center, radius, stroke);
      }
    }
    if (focused) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 1, 100, 100),
          const Radius.circular(17),
        ),
        Paint()
          ..color = const Color(0xff235e58)
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _JellyPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.free != free ||
      oldDelegate.extension != extension ||
      oldDelegate.selected != selected ||
      oldDelegate.focused != focused ||
      oldDelegate.target != target;
}
