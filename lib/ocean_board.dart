import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'puzzle.dart';

const _boardCornerRadius = 28.0;

enum OceanBackdrop {
  coralBay('coral-bay.png', Color(0x0010263e)),
  blueLagoon('blue-lagoon.png', Color(0x8c10263e)),
  moonReef('moon-reef.png', Color(0x1910263e));

  const OceanBackdrop(this.file, this.shade);

  final String file;
  final Color shade;

  AssetImage get image => AssetImage('assets/backgrounds/$file');
}

const _assetRoot = 'assets/jellyfish/';
const _domes = [
  (art: AssetImage('${_assetRoot}01_blue.png'), tint: Color(0xff83d3fb)),
  (art: AssetImage('${_assetRoot}02_pink.png'), tint: Color(0xfff1a4e6)),
  (art: AssetImage('${_assetRoot}03_purple.png'), tint: Color(0xffb59afd)),
  (art: AssetImage('${_assetRoot}04_green.png'), tint: Color(0xff68e9ad)),
  (art: AssetImage('${_assetRoot}05_yellow.png'), tint: Color(0xffffda72)),
  (art: AssetImage('${_assetRoot}06_orange.png'), tint: Color(0xffffad80)),
  (art: AssetImage('${_assetRoot}07_red.png'), tint: Color(0xffff9292)),
  (art: AssetImage('${_assetRoot}08_turquoise.png'), tint: Color(0xff46e6dc)),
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
  });

  final Game game;
  final OceanBackdrop backdrop;
  final List<JellyFace> faces;
  final int? selected;
  final ValueChanged<int> onJellyfish;
  final ValueChanged<Bridge> onBridge;
  final VoidCallback onBackground;
  final int? highlighted;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final emotions = game.emotions;
    return AspectRatio(
      aspectRatio: 1.23,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_boardCornerRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff164d60), Color(0xff10364c), Color(0xff10263e)],
            ),
            image: DecorationImage(
              image: backdrop.image,
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(backdrop.shade, BlendMode.srcATop),
            ),
            border: Border.all(color: const Color(0xff316070)),
            borderRadius: BorderRadius.circular(_boardCornerRadius),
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
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _GridPainter(grid)),
                      ),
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
                            color: focused ? const Color(0x18ffffff) : null,
                            borderRadius: BorderRadius.circular(10),
                            border: focused
                                ? Border.all(color: const Color(0xffe7fff9))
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
  double get bridgeWidth => math.max(2.2, math.min(step * .96, 86) * .07125);

  Offset at(int column, int row) => Offset(
    size.width / 2 + (column - (Puzzle.columns - 1) / 2) * step,
    size.height / 2 + (row - (Puzzle.rows - 1) / 2) * step,
  );

  Rect bridgeHitbox(Jellyfish first, Jellyfish second) {
    final a = at(first.column, first.row);
    final b = at(second.column, second.row);
    final middle = Offset.lerp(a, b, .5)!;
    final length = math.max((b - a).distance - jellySize * .90, step * .20);
    final thickness = math.min(jellySize, 34.0);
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

class _GridPainter extends CustomPainter {
  const _GridPainter(this.grid);

  final _Grid grid;

  @override
  void paint(Canvas canvas, Size size) {
    final dots = Paint()..color = const Color(0x4d8bd4dc);
    for (var y = 0; y < Puzzle.rows; y++) {
      for (var x = 0; x < Puzzle.columns; x++) {
        canvas.drawCircle(grid.at(x, y), 1.7, dots);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.grid.size != grid.size;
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
    final horizontal = a.dy == b.dy;
    final normal = horizontal ? const Offset(0, 1) : const Offset(1, 0);
    final offset = normal * (lane * width * .91);
    final start = a + offset;
    final end = b + offset;
    final middle = Offset.lerp(start, end, .5)!;
    final leftTip = Offset.lerp(start, middle, progress)!;
    final rightTip = Offset.lerp(end, middle, progress)!;
    const clasp = Color(0xfff2ffef);
    final brush = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width * 2.35
      ..color = const Color(0x4813253e);
    canvas.drawLine(start, leftTip, brush);
    canvas.drawLine(end, rightTip, brush);
    brush
      ..strokeWidth = width
      ..color = const Color(0xe8ffffff)
      ..shader = LinearGradient(
        begin: horizontal ? Alignment.centerLeft : Alignment.topCenter,
        end: horizontal ? Alignment.centerRight : Alignment.bottomCenter,
        colors: [
          _domes[first.tentacles - 1].tint,
          clasp,
          _domes[second.tentacles - 1].tint,
        ],
      ).createShader(Rect.fromPoints(start, end).inflate(.1));
    canvas.drawLine(start, leftTip, brush);
    canvas.drawLine(end, rightTip, brush);
    if (progress == 1) {
      canvas.drawCircle(middle, width * .77, Paint()..color = clasp);
    }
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
    this.focused = false,
    this.target = false,
    this.mark = false,
  });

  final int number;
  final int free;
  final JellyFace face;
  final JellyEmotion emotion;
  final double extension;
  final bool focused;
  final bool target;
  final bool mark;

  @override
  Widget build(BuildContext context) {
    final dome = _domes[number - 1];
    return ExcludeSemantics(
      child: FittedBox(
        child: SizedBox.square(
          dimension: 100,
          child: CustomPaint(
            painter: _TentaclePainter(
              color: dome.tint,
              free: free,
              extension: extension,
              focused: focused,
              target: target,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  left: 3,
                  top: 3,
                  right: 3,
                  bottom: 3,
                  child: Image(image: dome.art, fit: BoxFit.contain),
                ),
                if (!mark)
                  Positioned(
                    top: 18,
                    left: 17,
                    right: 0,
                    child: Text(
                      '$number',
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xff21334e),
                        fontFamily: 'Nunito',
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
                Positioned(
                  top: mark ? 32 : 53,
                  left: mark ? 28 : 13,
                  width: mark ? 44 : 46,
                  height: mark ? 37 : 30,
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

class _TentaclePainter extends CustomPainter {
  const _TentaclePainter({
    required this.color,
    required this.free,
    this.extension = 0,
    this.focused = false,
    this.target = false,
  });

  final Color color;
  final int free;
  final double extension;
  final bool focused;
  final bool target;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);
    final dark = Color.lerp(color, const Color(0xff426791), .44)!;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 4), width: 86, height: 83),
      Paint()..color = const Color(0x4e152743),
    );
    if (focused || target || extension > 0) {
      canvas.drawCircle(
        Offset.zero,
        49,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = focused || extension > 0 ? 2.4 : 1.7
          ..color = (focused || extension > 0 ? const Color(0xffa6fff4) : color)
              .withValues(
                alpha: focused
                    ? 1
                    : target
                    ? .43
                    : extension * .86,
              ),
      );
    }

    final outline = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.4
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < free; i++) {
      canvas.save();
      canvas.rotate(math.pi / 4 + i * math.pi * 2 / free);
      final stretch = i == 0 ? extension * 17 : 0.0;
      final arm = Path()
        ..moveTo(28, 0)
        ..quadraticBezierTo(40 + stretch * .38, 3, 44 + stretch * .60, -4)
        ..quadraticBezierTo(48 + stretch * .83, -10, 52 + stretch, -4);
      canvas.drawPath(arm, outline);
      canvas.drawPath(arm, fill);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TentaclePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.free != free ||
      oldDelegate.extension != extension ||
      oldDelegate.focused != focused ||
      oldDelegate.target != target;
}
