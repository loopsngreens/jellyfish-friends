import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'puzzle.dart';

const _boardCornerRadius = 18.0;

const _assetRoot = 'assets/jellyfish/';

enum OceanBackdrop {
  sunnyCove('sunny-cove', 75, .56, .54, .70, .72),
  seaGlass('sea-glass', 75, .50, .50, .61, .88),
  coralGarden('coral-garden', 72, .50, .50, .68, .53);

  const OceanBackdrop(
    this._asset,
    this._domeHeight,
    this._numberX,
    this._faceX,
    this._tentacleRoot,
    this._tentacleAspect,
  );

  final String _asset;
  final double _domeHeight;
  final double _numberX;
  final double _faceX;
  final double _tentacleRoot;
  final double _tentacleAspect;

  String get file => '$_asset.webp';
  AssetImage get image => AssetImage('assets/backgrounds/$file');
  AssetImage get dome => AssetImage('$_assetRoot$_asset-dome.webp');
  AssetImage get tentacle => AssetImage('$_assetRoot$_asset-tentacle.webp');
}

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

  static const tutorialRatio = 1.5;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final emotions = game.emotions;
    final board = ClipRRect(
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
            final grid = _Grid(constraints.biggest, fish, stretch: !framed);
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
                                  backdrop: backdrop,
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
                                            game.canConnect(selected!, index) ==
                                                BridgeResult.allowed,
                                ),
                          ),
                    ),
                  ),
                for (final bridge in game.bridges.keys)
                  Positioned.fromRect(
                    key: ValueKey(bridge),
                    rect: grid.bridgeHitbox(fish[bridge.from], fish[bridge.to]),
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
    );
    return framed
        ? AspectRatio(aspectRatio: tutorialRatio, child: board)
        : board;
  }
}

class JellyMark extends StatelessWidget {
  const JellyMark({
    super.key,
    this.size = 54,
    this.backdrop = OceanBackdrop.sunnyCove,
    this.free = 3,
    this.face = JellyFace.girl,
  });

  final double size;
  final OceanBackdrop backdrop;
  final int free;
  final JellyFace face;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: _JellySprite(
        backdrop: backdrop,
        number: 3,
        free: free,
        face: face,
        emotion: JellyEmotion.joyful,
        mark: true,
      ),
    );
  }
}

class _Grid {
  factory _Grid(Size size, List<Jellyfish> fish, {required bool stretch}) {
    final columns = fish.map((jelly) => jelly.column).toSet().toList()..sort();
    final rows = fish.map((jelly) => jelly.row).toSet().toList()..sort();
    final widthStep = size.width / (columns.length + .55);
    final heightStep = size.height / (rows.length + .55);
    final shortStep = math.min(widthStep, heightStep);
    return _Grid._(
      size,
      fish,
      columns,
      rows,
      stretch ? widthStep : shortStep,
      stretch ? heightStep : shortStep,
    );
  }

  _Grid._(
    this.size,
    List<Jellyfish> fish,
    this._columns,
    this._rows,
    this.stepX,
    this.stepY,
  ) {
    final centers = [for (final jelly in fish) at(jelly.column, jelly.row)];
    final edgeGap = math.max(
      _step * .045,
      _boardCornerRadius * (1 - 1 / math.sqrt2),
    );
    var limit = size.shortestSide;
    for (final (index, center) in centers.indexed) {
      limit = math.min(
        limit,
        (math.min(center.dx, size.width - center.dx) - edgeGap) / .52,
      );
      limit = math.min(limit, (center.dy - edgeGap) / .5);
      limit = math.min(limit, (size.height - center.dy - edgeGap) / .69);
      for (final other in centers.skip(index + 1)) {
        final delta = other - center;
        // Leave a tappable corridor between neighbors, including extended tips.
        final clearance = switch ((delta.dx == 0, delta.dy == 0)) {
          (true, _) => (delta.dy.abs() - _connectionGap) / 1.13,
          (_, true) => delta.dx.abs() - _connectionGap,
          _ => (delta.distance - edgeGap) / 1.31,
        };
        limit = math.min(limit, clearance);
      }
    }
    jellySize = math.max(0.0, limit);
  }

  static const _connectionGap = 12.0;

  final Size size;
  final List<int> _columns;
  final List<int> _rows;
  final double stepX;
  final double stepY;
  late final double jellySize;

  double get _step => math.min(stepX, stepY);
  double get bridgeWidth => math.max(2.4, math.min(_step * .96, 86) * .068);

  Offset at(int column, int row) => Offset(
    size.width / 2 +
        (_columns.indexOf(column) - (_columns.length - 1) / 2) * stepX,
    size.height / 2 + (_rows.indexOf(row) - (_rows.length - 1) / 2) * stepY,
  );

  Rect bridgeHitbox(Jellyfish first, Jellyfish second) {
    final a = at(first.column, first.row);
    final b = at(second.column, second.row);
    final length = math.max(0.0, (b - a).distance - jellySize);
    final thickness = math.min(_step * .84, 44.0);
    final horizontal = a.dy == b.dy;
    return Rect.fromCenter(
      center: (a + b) / 2,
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
    required this.backdrop,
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

  final OceanBackdrop backdrop;
  final int number;
  final int free;
  final JellyFace face;
  final JellyEmotion emotion;
  final double extension;
  final bool selected;
  final bool focused;
  final bool target;
  final bool mark;

  static const _domeWidth = 96.0;
  static const _domeLeft = 2.0;
  static const _domeTop = 8.0;

  Widget _freeTentacle(int index) {
    final spacing = math.min(.237, .84 / free);
    final position = .5 + (index - (free - 1) / 2) * spacing;
    final mirror = position > .5;
    final baseHeight = (mark ? 43.0 : 37.0) - math.max(0, free - 3) * 1.4;
    final stretch = index == free ~/ 2 ? extension * 10 : 0.0;
    final width = math.min(
      baseHeight * backdrop._tentacleAspect,
      _domeWidth * spacing * .91,
    );
    final root = mirror ? 1 - backdrop._tentacleRoot : backdrop._tentacleRoot;
    return Positioned(
      left: _domeLeft + _domeWidth * position - width * root,
      top:
          _domeTop +
          backdrop._domeHeight * (.865 - (position - .5).abs() * .22),
      width: width,
      height: baseHeight + stretch,
      child: Transform.flip(
        flipX: mirror,
        child: Image(image: backdrop.tentacle, fit: BoxFit.fill),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final faceWidth = mark ? 45.0 : 43.0;
    final warmLight = const Color(0xfffff7cc)
        .withValues(alpha: selected ? .28 : 0);
    return ExcludeSemantics(
      child: FittedBox(
        child: SizedBox.square(
          dimension: 100,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (selected)
                Positioned(
                  top: 8,
                  left: 5,
                  width: 90,
                  height: 78,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(45),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xeafffbc8),
                          blurRadius: 12,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              for (var i = 0; i < free; i++) _freeTentacle(i),
              Positioned(
                top: _domeTop,
                left: _domeLeft,
                width: _domeWidth,
                height: backdrop._domeHeight,
                child: Image(
                  image: backdrop.dome,
                  fit: BoxFit.fill,
                  color: warmLight,
                  colorBlendMode: BlendMode.srcATop,
                ),
              ),
              if (!mark)
                Positioned(
                  top: 13,
                  left: _domeLeft + _domeWidth * backdrop._numberX - 26,
                  width: 52,
                  child: Text(
                    '$number',
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xff183e46),
                      fontFamily: 'Nunito',
                      fontSize: 41,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
              Positioned(
                top: _domeTop + backdrop._domeHeight * (mark ? .41 : .60),
                left: _domeLeft + _domeWidth * backdrop._faceX - faceWidth / 2,
                width: faceWidth,
                height: mark ? 34 : 26,
                child: Image(
                  image: _faces[face]![emotion]!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
              if (target)
                for (final (left, top, diameter) in const [
                  (83.0, 11.0, 10.0),
                  (93.0, 3.0, 6.0),
                ])
                  Positioned(
                    left: left,
                    top: top,
                    width: diameter,
                    height: diameter,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xffecfff9),
                        border: Border.all(
                          color: const Color(0xff437f78),
                          width: 1.8,
                        ),
                      ),
                    ),
                  ),
              if (focused)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xff235e58),
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
