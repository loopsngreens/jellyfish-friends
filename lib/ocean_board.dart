import 'dart:math' as math;
import 'dart:ui' as ui show Image, ImageShader, VertexMode, Vertices;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import 'ceramic_stamp.dart';
import 'puzzle.dart';

part 'ocean_motion.dart';

const _boardCornerRadius = 18.0;

const _assetRoot = 'assets/jellyfish/';

enum _JellyFaceStyle {
  puppet,
  glass,
  paper;

  AssetImage image(JellyEmotion emotion) =>
      AssetImage('assets/faces/$name-${emotion.name}.webp');
}

enum OceanBackdrop {
  sunnyCove(
    'sunny-cove',
    75,
    .54,
    .70,
    .72,
    Color(0xffdafff0),
    Color(0xff4f948a),
    _JellyFaceStyle.puppet,
  ),
  seaGlass(
    'sea-glass',
    75,
    .50,
    .61,
    .88,
    Color(0xfff4f7ff),
    Color(0xff788da9),
    _JellyFaceStyle.glass,
  ),
  coralGarden(
    'coral-garden',
    72,
    .50,
    .68,
    .53,
    Color(0xffffe7bf),
    Color(0xffaa826c),
    _JellyFaceStyle.paper,
  );

  const OceanBackdrop(
    this._asset,
    this._domeHeight,
    this._faceX,
    this._tentacleRoot,
    this._tentacleAspect,
    this._glow,
    this._bubbleEdge,
    this._faceStyle,
  );

  final String _asset;
  final double _domeHeight;
  final double _faceX;
  final double _tentacleRoot;
  final double _tentacleAspect;
  final Color _glow;
  final Color _bubbleEdge;
  final _JellyFaceStyle _faceStyle;

  String get file => '$_asset.webp';
  AssetImage get image => AssetImage('assets/backgrounds/$file');
  AssetImage get dome => AssetImage('$_assetRoot$_asset-dome.webp');
  AssetImage get tentacle => AssetImage('$_assetRoot$_asset-tentacle.webp');
}

class OceanBoard extends StatefulWidget {
  const OceanBoard({
    super.key,
    required this.game,
    required this.backdrop,
    required this.selected,
    required this.onJellyfish,
    required this.onBridge,
    required this.onBackground,
    this.highlighted,
    this.framed = true,
  });

  final Game game;
  final OceanBackdrop backdrop;
  final int? selected;
  final ValueChanged<int> onJellyfish;
  final ValueChanged<Bridge> onBridge;
  final VoidCallback onBackground;
  final int? highlighted;
  final bool framed;

  static const tutorialRatio = 1.5;

  @override
  State<OceanBoard> createState() => _OceanBoardState();
}

class _OceanBoardState extends State<OceanBoard>
    with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(0);
  late final _ticker = createTicker((elapsed) {
    _seconds.value = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
  });
  bool _reduceMotion = false;
  ImageStream? _tentacleStream;
  ImageInfo? _tentacleImage;
  late final _tentacleListener = ImageStreamListener((info, synchronous) {
    _tentacleImage?.dispose();
    _tentacleImage = info;
    if (!synchronous) setState(() {});
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareSprites();
    _reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    if (_reduceMotion || !TickerMode.valuesOf(context).enabled) {
      if (_ticker.isActive) _ticker.stop();
      _seconds.value = 0;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant OceanBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backdrop != widget.backdrop) _prepareSprites();
  }

  void _prepareSprites() {
    for (final emotion in JellyEmotion.values) {
      precacheImage(widget.backdrop._faceStyle.image(emotion), context);
    }
    final stream = widget.backdrop.tentacle.resolve(
      createLocalImageConfiguration(context),
    );
    if (stream.key == _tentacleStream?.key) return;
    _tentacleStream?.removeListener(_tentacleListener);
    _tentacleImage?.dispose();
    _tentacleImage = null;
    _tentacleStream = stream..addListener(_tentacleListener);
  }

  @override
  void dispose() {
    _tentacleStream?.removeListener(_tentacleListener);
    _tentacleImage?.dispose();
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final backdrop = widget.backdrop;
    final selected = widget.selected;
    final framed = widget.framed;
    final highlighted = widget.highlighted;
    final reachDuration = _reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 350);
    final linkDuration = _reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 570);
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
                    onTap: widget.onBackground,
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    child: const SizedBox.expand(),
                  ),
                ),
                for (final MapEntry(key: bridge, value: count)
                    in game.bridges.entries)
                  for (var strand = 0; strand < count; strand++)
                    TweenAnimationBuilder<double>(
                      key: ValueKey((game.puzzle, bridge, strand)),
                      tween: Tween(begin: 0, end: 1),
                      duration: linkDuration,
                      builder: (context, progress, child) => IgnorePointer(
                        child: CustomPaint(
                          painter: _BridgePainter(
                            backdrop: backdrop,
                            grid: grid,
                            first: fish[bridge.from],
                            second: fish[bridge.to],
                            lane: count == 1 ? 0 : (strand == 0 ? -1 : 1),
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
                      onTap: () => widget.onJellyfish(index),
                      builder: (context, focused) =>
                          TweenAnimationBuilder<double>(
                            tween: Tween(
                              begin: 0,
                              end: selected == index ? 1.0 : 0.0,
                            ),
                            duration: reachDuration,
                            curve: Curves.easeInOutCubic,
                            builder: (context, extension, child) =>
                                _JellySprite(
                                  backdrop: backdrop,
                                  number: jelly.tentacles,
                                  free: game.freeTentacles(index),
                                  index: index,
                                  seconds: _seconds,
                                  reduceMotion: _reduceMotion,
                                  emotion: emotions[index],
                                  extension: extension,
                                  tentacleImage: _tentacleImage?.image,
                                  selected: selected == index,
                                  focused: focused,
                                  target: highlighted != null
                                      ? highlighted == index
                                      : selected != null &&
                                            game.canConnect(selected, index) ==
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
                      onTap: () => widget.onBridge(bridge),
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
        ? AspectRatio(aspectRatio: OceanBoard.tutorialRatio, child: board)
        : board;
  }
}

class JellyMark extends StatelessWidget {
  const JellyMark({
    super.key,
    this.size = 54,
    this.backdrop = OceanBackdrop.sunnyCove,
    this.free = 3,
  });

  final double size;
  final OceanBackdrop backdrop;
  final int free;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: _JellySprite(
        backdrop: backdrop,
        number: 3,
        free: free,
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
    required this.backdrop,
    required this.grid,
    required this.first,
    required this.second,
    required this.lane,
    required this.progress,
  });

  final OceanBackdrop backdrop;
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
    final halfLength = (middle - start).distance;
    final reach = Curves.easeInOut.transform((progress / .77).clamp(0.0, 1.0));
    final swing = math.sin(math.pi * reach);
    final settle = ((progress - .77) / .23).clamp(0.0, 1.0);
    final curl = width * (.35 + swing * 1.7);
    final rim = Paint()
      ..color = Color.lerp(backdrop._bubbleEdge, const Color(0xff124b4a), .68)!
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    final body = Paint()
      ..color = backdrop._bubbleEdge
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width * .65;
    final reflection = Paint()
      ..color = backdrop._glow.withValues(alpha: .88)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width * .22;

    void drawTentacle(Offset root, double direction) {
      final startReach = math.min(.88, grid.jellySize * .38 / halfLength);
      final tip = Offset.lerp(
        root,
        middle,
        startReach + (1 - startReach) * reach,
      )!;
      final bend = normal * (curl * direction);
      final near = Offset.lerp(root, tip, .32)! + bend;
      final far = Offset.lerp(root, tip, .76)! - bend * swing * .66;
      final path = Path()
        ..moveTo(root.dx, root.dy)
        ..cubicTo(near.dx, near.dy, far.dx, far.dy, tip.dx, tip.dy);
      canvas.drawPath(path, rim);
      canvas.drawPath(path, body);
      canvas.drawPath(path.shift(-normal * width * .16), reflection);
    }

    drawTentacle(start, 1);
    drawTentacle(end, -1);
    if (settle > 0 && settle < 1) {
      final clasp = math.sin(math.pi * settle);
      canvas.drawCircle(
        middle,
        width * (.44 + .48 * settle),
        Paint()..color = backdrop._glow.withValues(alpha: .84 * clasp),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.backdrop != backdrop ||
      oldDelegate.progress != progress ||
      oldDelegate.lane != lane ||
      oldDelegate.first != first ||
      oldDelegate.second != second ||
      oldDelegate.grid.size != grid.size;
}
