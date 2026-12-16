import 'dart:math' as math;
import 'dart:ui'
    as ui
    show Image, ImageShader, PathMetric, VertexMode, Vertices;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import 'button_feedback.dart' show ButtonScale;
import 'ceramic_stamp.dart';
import 'grid_spacing.dart';
import 'garden_star.dart';
import 'puzzle.dart';

part 'ocean_motion.dart';
part 'ocean_connections.dart';
part 'ocean_outcomes.dart';

const _boardCornerRadius = 18.0;

const _assetRoot = 'assets/jellyfish/';

typedef _Blink = ({int index, double openness});

enum _JellyFaceStyle {
  ceramic,
  lagoon,
  puppet,
  glass,
  honey,
  paper;

  Size get size => switch (this) {
    ceramic || lagoon => const Size(100, 75),
    honey => const Size(100, 72),
    _ => const Size(64, 37),
  };

  AssetImage image(JellyEmotion emotion) =>
      AssetImage('assets/faces/$name-${emotion.name}.webp');

  bool canBlink(JellyEmotion emotion) =>
      emotion != JellyEmotion.joyful || this == paper;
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
    _JellyFaceStyle.ceramic,
  ),
  seaGlass(
    'sea-glass',
    75,
    .50,
    .61,
    .88,
    Color(0xfff4f7ff),
    Color(0xff788da9),
    _JellyFaceStyle.lagoon,
  ),
  coralGarden(
    'coral-garden',
    72,
    .50,
    .68,
    .53,
    Color(0xffffe7bf),
    Color(0xffaa826c),
    _JellyFaceStyle.honey,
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
  AssetImage get compactTentacle =>
      AssetImage('$_assetRoot$_asset-compact.webp');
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
    this.topClearance,
    this.onVictoryFinished,
  });

  final Game game;
  final OceanBackdrop backdrop;
  final int? selected;
  final ValueChanged<int> onJellyfish;
  final ValueChanged<Bridge> onBridge;
  final VoidCallback onBackground;
  final int? highlighted;
  final bool framed;
  final double? topClearance;
  final ValueChanged<BridgeStrand>? onVictoryFinished;

  static const tutorialRatio = 1.5;

  /// Logical dimensions of the unframed board at rest, before any selection.
  static Map<String, double> measurements(Size size, Puzzle puzzle) {
    final fish = puzzle.jellyfish;
    final grid = _Grid(size, fish, stretch: true);
    var shortest = double.infinity;
    for (final e in puzzle.neighbors) {
      final a = fish[e.from], b = fish[e.to];
      final box = grid.bridgeHitbox(a, b);
      shortest = math.min(shortest, a.row == b.row ? box.width : box.height);
    }
    return {
      'fieldWidth': size.width,
      'fieldHeight': size.height,
      'target': grid.jellySize,
      'digit': grid.jellySize * .25, // 25 on the 100-unit sprite.
      'bridgeWidth': grid._hitThickness,
      'bridgeLength': shortest.isFinite ? shortest : 0,
    };
  }

  @override
  State<OceanBoard> createState() => _OceanBoardState();
}

class _OceanBoardState extends State<OceanBoard>
    with SingleTickerProviderStateMixin {
  static const _blinkDuration = .18;
  static const _blinkGap = 5.0;
  final _seconds = ValueNotifier<double>(0);
  final _blink = ValueNotifier<_Blink?>(null);
  final _random = math.Random();
  double _nextBlinkAt = _blinkGap;
  late double _blinkStartedAt;
  int? _lastBlink;
  late final _ticker = createTicker((elapsed) {
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _seconds.value = seconds;
    _updateBlink(seconds);
  });
  bool _reduceMotion = false;
  ImageStream? _tentacleStream;
  ImageInfo? _tentacleImage;
  _TentacleTexture? _tentacleTexture;
  BridgeStrand? _arrivingStrand;
  ({BridgeStrand strand, int lane, Map<Bridge, int> position})? _retraction;
  final _pendingSmiles = <int, ({BridgeStrand strand, JellyEmotion before})>{};
  late List<JellyEmotion> _emotions;
  late Map<Bridge, int> _outcomePosition;
  List<List<int>> _connectedGroups = const [];
  List<List<int>> _companies = const [];
  bool _waitingForCompanies = false;
  bool _animateCompanies = false;
  BridgeStrand? _victory;
  Set<int> _mergingJellyfish = const {};
  double? _swayStartedAt;

  late final _tentacleListener = ImageStreamListener((info, synchronous) {
    _disposeTexture();
    _tentacleImage = info;
    _tentacleTexture = _TentacleTexture(info.image);
    if (!synchronous) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _emotions = widget.game.emotions;
    _updateOutcome(widget.game, _emotions);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareSprites();
    _reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    if (_reduceMotion) {
      _retraction = null;
      _pendingSmiles.clear();
      _waitingForCompanies = false;
      _animateCompanies = false;
      _victory = null;
    }
    if (_reduceMotion || !TickerMode.valuesOf(context).enabled) {
      if (_ticker.isActive) _ticker.stop();
      _seconds.value = 0;
      _resetBlink(0);
      _swayStartedAt = null;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant OceanBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backdrop != widget.backdrop) _prepareSprites();
    final game = widget.game;
    final emotions = game.emotions;
    final sameGame = identical(oldWidget.game, game);
    final positionChanged = !identical(_outcomePosition, game.bridges);
    final change = sameGame && positionChanged && !_reduceMotion
        ? game.lastBridgeChange
        : null;
    final arriving = change != null && change.added ? change.strand : null;
    if (!sameGame) {
      _pendingSmiles.clear();
      _resetBlink(_seconds.value);
    } else {
      _pendingSmiles.removeWhere((index, pending) {
        final strand = pending.strand;
        return emotions[index] != JellyEmotion.joyful ||
            !game
                .strandsFor(bridgeBetween(strand.first, strand.second))
                .contains(strand);
      });
      if (arriving != null) {
        for (final index in [arriving.first, arriving.second]) {
          if (emotions[index] == JellyEmotion.joyful &&
              _emotions[index] != JellyEmotion.joyful) {
            _pendingSmiles[index] = (
              strand: arriving,
              before: _emotions[index],
            );
          }
        }
      }
    }
    if (!sameGame || positionChanged) {
      _arrivingStrand = arriving;
      _retraction = null;
      if (change != null && !change.added) {
        final strand = change.strand;
        final bridge = bridgeBetween(strand.first, strand.second);
        final remaining = game.bridges[bridge] ?? 0;
        _retraction = (
          strand: strand,
          lane: _bridgeLane(remaining, remaining + 1),
          position: game.bridges,
        );
      }
      _updateOutcome(game, emotions, arriving: arriving);
    }
    _emotions = emotions;
  }

  void _updateOutcome(
    Game game,
    List<JellyEmotion> emotions, {
    BridgeStrand? arriving,
  }) {
    _outcomePosition = game.bridges;
    _mergingJellyfish = arriving == null ? const {} : _groupsJoining(arriving);
    _swayStartedAt = null;
    _connectedGroups = game.companies;
    _companies = emotions.firstOrNull == JellyEmotion.confused
        ? _connectedGroups
        : const [];
    _waitingForCompanies = arriving != null && _companies.isNotEmpty;
    _animateCompanies = false;
    _victory = null;
  }

  Set<int> _groupsJoining(BridgeStrand strand) {
    final first = _connectedGroups
        .where((group) => group.contains(strand.first))
        .firstOrNull;
    final second = _connectedGroups
        .where((group) => group.contains(strand.second))
        .firstOrNull;
    if (first == null ||
        second == null ||
        identical(first, second) ||
        first.length < 2 ||
        second.length < 2)
      return const {};
    return {...first, ...second};
  }

  void _resetBlink(double now) {
    _blink.value = null;
    _lastBlink = null;
    _nextBlinkAt = now + _blinkGap;
  }

  void _updateBlink(double now) {
    final active = _blink.value;
    if (active != null) {
      final phase = (now - _blinkStartedAt) / _blinkDuration;
      if (phase < 1) {
        _blink.value = (
          index: active.index,
          openness: 1 - .88 * math.sin(math.pi * phase),
        );
      } else {
        _blink.value = null;
        _nextBlinkAt = now + _blinkGap;
      }
      return;
    }
    if (now < _nextBlinkAt) return;

    final style = widget.backdrop._faceStyle;
    final candidates = [
      for (final (index, emotion) in _emotions.indexed)
        if (style.canBlink(_pendingSmiles[index]?.before ?? emotion)) index,
    ];
    if (candidates.isEmpty) {
      _nextBlinkAt = now + _blinkGap;
      return;
    }
    if (candidates.length > 1) candidates.remove(_lastBlink);
    final index = candidates[_random.nextInt(candidates.length)];
    _lastBlink = index;
    _blinkStartedAt = now;
    _blink.value = (index: index, openness: 1);
  }

  void _onContact(BridgeStrand strand) {
    final game = widget.game;
    final latest = identical(_arrivingStrand, strand) && !_reduceMotion;
    final showCompanies = latest && _waitingForCompanies;
    final showVictory =
        latest && identical(game.lastConnection, strand) && game.won;
    final sway = latest && _mergingJellyfish.isNotEmpty;
    final smiles = _pendingSmiles.values.any(
      (pending) => pending.strand == strand,
    );
    if (!showCompanies && !showVictory && !smiles && !sway) return;
    setState(() {
      _pendingSmiles.removeWhere((_, pending) => pending.strand == strand);
      if (showCompanies) {
        _waitingForCompanies = false;
        _animateCompanies = true;
      }
      if (showVictory) _victory = strand;
      if (sway) _swayStartedAt = _seconds.value;
    });
  }

  void _finishVictory(BridgeStrand strand) {
    if (!identical(_victory, strand)) return;
    setState(() => _victory = null);
    widget.onVictoryFinished?.call(strand);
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
    _disposeTexture();
    _tentacleStream = stream..addListener(_tentacleListener);
  }

  void _disposeTexture() {
    _tentacleTexture?.shader.dispose();
    _tentacleTexture = null;
    _tentacleImage?.dispose();
    _tentacleImage = null;
  }

  @override
  void dispose() {
    _tentacleStream?.removeListener(_tentacleListener);
    _disposeTexture();
    _ticker.dispose();
    _seconds.dispose();
    _blink.dispose();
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
    final retraction = _retraction;
    final emotions = _emotions;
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
            final grid = _Grid(
              constraints.biggest,
              fish,
              stretch: !framed,
              topClearance: widget.topClearance,
            );
            final showCompanies =
                _companies.isNotEmpty && !_waitingForCompanies;
            final victory = _victory;
            final geometry = showCompanies || victory != null
                ? _OutcomeGeometry(game, grid, backdrop)
                : null;
            final down = List.filled(fish.length, 0);
            for (final entry in game.bridges.entries) {
              final a = entry.key.from;
              final b = entry.key.to;
              if (fish[a].column == fish[b].column) {
                down[fish[a].row < fish[b].row ? a : b] = entry.value;
              }
            }

            Widget drawStrand(
              BridgeStrand strand,
              int lane, {
              bool retracting = false,
            }) {
              // Use the layout before connecting, or after disconnecting.
              _ArmLayout layout(int index, int other) {
                final addingDown =
                    !retracting &&
                    fish[index].column == fish[other].column &&
                    fish[index].row < fish[other].row;
                return (
                  free: game.freeTentacles(index) + (retracting ? 0 : 1),
                  down: down[index] - (addingDown ? 1 : 0),
                );
              }

              final slots = retracting || identical(strand, _arrivingStrand)
                  ? (
                      first: layout(strand.first, strand.second),
                      second: layout(strand.second, strand.first),
                    )
                  : null;
              return _BridgeTransition(
                key: ValueKey(strand),
                backdrop: backdrop,
                grid: grid,
                first: fish[strand.first],
                second: fish[strand.second],
                strand: strand,
                lane: lane,
                play: identical(strand, _arrivingStrand),
                animate: !_reduceMotion,
                texture: _tentacleTexture,
                onContact: () => _onContact(strand),
                formationSlots: identical(strand, _arrivingStrand)
                    ? slots
                    : null,
                retraction: retracting ? slots : null,
                onRetracted: retracting
                    ? () {
                        if (mounted && _retraction == retraction) {
                          setState(() => _retraction = null);
                        }
                      }
                    : null,
              );
            }

            int? retractingSlot(int index) {
              if (retraction == null) return null;
              final strand = retraction.strand;
              final other = index == strand.first
                  ? strand.second
                  : index == strand.second
                  ? strand.first
                  : null;
              if (other == null) return null;
              return _FreeTentacleSlot.toward(
                game.freeTentacles(index),
                Offset(
                  (fish[other].column - fish[index].column).toDouble(),
                  (fish[other].row - fish[index].row).toDouble(),
                ),
              );
            }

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
                if (showCompanies)
                  _CompanyEffect(
                    key: ObjectKey(_outcomePosition),
                    shapes: geometry!.companyShapes(_companies),
                    animate: _animateCompanies,
                  ),
                for (final entry in game.puzzle.paths.entries)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: grid.at(entry.key.$1, entry.key.$2),
                      width: grid.jellySize * .76,
                      height: grid.jellySize * .76,
                    ),
                    child: IgnorePointer(
                      child: Image.asset(
                        game.puzzle.features[entry.key]!.asset,
                        semanticLabel: game.puzzle.features[entry.key]!.title,
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          for (final bridge in game.bridges.keys)
                            for (final (lane, strand)
                                in game.strandsFor(bridge).indexed)
                              drawStrand(
                                strand,
                                _bridgeLane(lane, game.bridges[bridge]!),
                              ),
                          if (retraction != null)
                            drawStrand(
                              retraction.strand,
                              retraction.lane,
                              retracting: true,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (victory != null)
                  _VictoryEffect(
                    key: ObjectKey(victory),
                    wave: geometry!.victoryWave(victory),
                    onEnd: () => _finishVictory(victory),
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
                      label: game.puzzle.stars.containsKey(index)
                          ? 'Звёздочка. Друзей: ${game.friendCount(index)} из ${game.puzzle.stars[index]}.'
                          : game.puzzle.seahorses.contains(index)
                          ? 'Морской конёк ${index + 1}. Друзей: ${game.friendCount(index)} из двух.'
                          : game.puzzle.crabs.contains(index)
                          ? 'Крабик ${index + 1}. Друзей: ${game.friendCount(index)} из двух. Осталось линий: ${game.freeTentacles(index)}.'
                          : game.puzzle.hidden == index
                          ? game.won
                                ? 'Медуза ${index + 1}. Число ${jelly.tentacles - game.freeTentacles(index)}. Свободных щупалец 0'
                                : 'Медуза ${index + 1}. Число скрыто ракушкой'
                          : 'Медуза ${index + 1}. Число ${jelly.tentacles}. Свободных щупалец ${game.freeTentacles(index)}',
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
                                  starGoal: game.puzzle.stars[index],
                                  starFriends:
                                      game.puzzle.stars.containsKey(index)
                                      ? game.friendCount(index)
                                      : 0,
                                  hero: game.puzzle.stars.containsKey(index)
                                      ? Feature.star
                                      : game.puzzle.crabs.contains(index)
                                      ? Feature.crab
                                      : game.puzzle.seahorses.contains(index)
                                      ? Feature.seahorse
                                      : null,
                                  backdrop: backdrop,
                                  number: game.puzzle.hidden == index
                                      ? (game.won
                                            ? jelly.tentacles -
                                                  game.freeTentacles(index)
                                            : 0)
                                      : jelly.tentacles,
                                  free: game.puzzle.hidden == index
                                      ? 0
                                      : game.freeTentacles(index),
                                  down: down[index],
                                  retractingSlot: retractingSlot(index),
                                  index: index,
                                  seconds: _seconds,
                                  sharedSwayAt:
                                      _mergingJellyfish.contains(index)
                                      ? _swayStartedAt
                                      : null,
                                  blink: _blink,
                                  reduceMotion: _reduceMotion,
                                  emotion:
                                      _pendingSmiles[index]?.before ??
                                      emotions[index],
                                  extension: extension,
                                  tentacleTexture: _tentacleTexture,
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
  factory _Grid(
    Size size,
    List<Jellyfish> fish, {
    required bool stretch,
    double? topClearance,
  }) {
    final columns = fish.map((jelly) => jelly.column).toSet().toList()..sort();
    final rows = fish.map((jelly) => jelly.row).toSet().toList()..sort();
    final widthStep = gridStep(size.width, columns.length);
    final heightStep = gridStep(size.height, rows.length);
    final shortStep = math.min(widthStep, heightStep);
    final centered = _Grid._(
      size,
      fish,
      columns,
      rows,
      stretch ? widthStep : shortStep,
      stretch ? heightStep : shortStep,
    );
    if (topClearance == null) return centered;

    // Use the grid's existing margins before reducing the space between rows.
    const jellyHeight = _jellyAboveCenter + _jellyBelowCenter;
    final available = math.max(
      0.0,
      size.height - topClearance - centered._edgeGap,
    );
    final maxJellySize = math.min(centered.jellySize, available / jellyHeight);
    final rowSpan = math.max(0.0, available - maxJellySize * jellyHeight);
    final stepY = rows.length == 1
        ? centered.stepY
        : math.min(centered.stepY, rowSpan / (rows.length - 1));
    final grid = stepY == centered.stepY && maxJellySize == centered.jellySize
        ? centered
        : _Grid._(
            size,
            fish,
            columns,
            rows,
            centered.stepX,
            stepY,
            maxJellySize: maxJellySize,
          );
    final topRow = grid.at(fish.first.column, rows.first).dy;
    grid.verticalOffset =
        topClearance - (topRow - grid.jellySize * _jellyAboveCenter);
    return grid;
  }

  _Grid._(
    this.size,
    List<Jellyfish> fish,
    this._columns,
    this._rows,
    this.stepX,
    this.stepY, {
    double maxJellySize = double.infinity,
  }) {
    final centers = [for (final jelly in fish) at(jelly.column, jelly.row)];
    final edgeGap = _edgeGap;
    var limit = math.min(size.shortestSide, maxJellySize);
    for (final (index, center) in centers.indexed) {
      limit = math.min(
        limit,
        (math.min(center.dx, size.width - center.dx) - edgeGap) / .52,
      );
      limit = math.min(limit, (center.dy - edgeGap) / _jellyAboveCenter);
      limit = math.min(
        limit,
        (size.height - center.dy - edgeGap) / _jellyBelowCenter,
      );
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
  static const _jellyAboveCenter = .5;
  static const _jellyBelowCenter = .69;

  final Size size;
  final List<int> _columns;
  final List<int> _rows;
  final double stepX;
  final double stepY;
  late final double jellySize;
  double verticalOffset = 0;

  double get _step => math.min(stepX, stepY);
  double get _edgeGap =>
      math.max(_step * .045, _boardCornerRadius * (1 - 1 / math.sqrt2));
  double get bridgeWidth => math.max(2.4, math.min(_step * .96, 86) * .068);

  Offset at(int column, int row) => Offset(
    size.width / 2 +
        (_columns.indexOf(column) - (_columns.length - 1) / 2) * stepX,
    size.height / 2 +
        (_rows.indexOf(row) - (_rows.length - 1) / 2) * stepY +
        verticalOffset,
  );

  double get _hitThickness => math.min(_step * .84, 44.0);

  Rect bridgeHitbox(Jellyfish first, Jellyfish second) {
    final a = at(first.column, first.row);
    final b = at(second.column, second.row);
    final length = math.max(0.0, (b - a).distance - jellySize);
    final thickness = _hitThickness;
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
  bool _pressed = false;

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
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          child: ButtonScale(
            pressed: _pressed,
            child: widget.builder(context, _focused),
          ),
        ),
      ),
    );
  }
}
