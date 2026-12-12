import 'dart:math' as math;

typedef Bridge = ({int from, int to});
typedef BridgeChange = ({BridgeStrand strand, bool added, bool fromUndo});

Bridge bridgeBetween(int first, int second) =>
    first < second ? (from: first, to: second) : (from: second, to: first);

class Jellyfish {
  const Jellyfish(this.column, this.row, this.tentacles);

  final int column;
  final int row;
  final int tentacles;
}

class Puzzle {
  Puzzle(this.title, List<Jellyfish> jellyfish)
    : jellyfish = List.unmodifiable(jellyfish) {
    final positions = {
      for (final (index, jelly) in jellyfish.indexed)
        (jelly.column, jelly.row): index,
    };
    final edges = <Bridge>{};
    for (final (index, jelly) in jellyfish.indexed) {
      for (var x = jelly.column + 1; x < columns; x++) {
        final other = positions[(x, jelly.row)];
        if (other != null) {
          edges.add(bridgeBetween(index, other));
          break;
        }
      }
      for (var y = jelly.row + 1; y < rows; y++) {
        final other = positions[(jelly.column, y)];
        if (other != null) {
          edges.add(bridgeBetween(index, other));
          break;
        }
      }
    }
    neighbors = Set.unmodifiable(edges);
  }

  static const columns = 7;
  static const rows = 6;
  final String title;
  final List<Jellyfish> jellyfish;
  late final Set<Bridge> neighbors;

  bool crosses(Bridge first, Bridge second) {
    final a = jellyfish[first.from];
    final b = jellyfish[first.to];
    final c = jellyfish[second.from];
    final d = jellyfish[second.to];
    final firstHorizontal = a.row == b.row;
    final secondHorizontal = c.row == d.row;
    if (firstHorizontal == secondHorizontal) return false;
    if (!firstHorizontal) return crosses(second, first);
    return c.column > math.min(a.column, b.column) &&
        c.column < math.max(a.column, b.column) &&
        a.row > math.min(c.row, d.row) &&
        a.row < math.max(c.row, d.row);
  }
}

enum BridgeResult {
  allowed,
  notNeighbors,
  doubleBridge,
  noFreeTentacle,
  crossesBridge,
}

enum JellyEmotion { sad, calm, joyful, confused }

class BridgeStrand {
  const BridgeStrand(this.first, this.second, this.firstFree, this.secondFree);

  final int first;
  final int second;
  final int firstFree;
  final int secondFree;
}

class _Position {
  _Position(this.strands);

  final Map<Bridge, List<BridgeStrand>> strands;
  late final Map<Bridge, int> bridges = Map.unmodifiable({
    for (final entry in strands.entries) entry.key: entry.value.length,
  });
}

class Game {
  Game(this.puzzle);

  final Puzzle puzzle;
  _Position _position = _Position(const {});
  final _history = <({_Position position, BridgeChange? change})>[];
  BridgeChange? _lastBridgeChange;
  final _actions = <List<Object>>[];

  List<List<Object>> get savedActions => [
    for (final action in _actions) List.of(action),
  ];

  /// Replays validated player actions, preserving undo and strand orientation.
  static Game? restore(Puzzle puzzle, Object? data) {
    if (data is! List) return null;
    final game = Game(puzzle);
    for (final action in data) {
      if (action is! List || action.isEmpty) return null;
      if (action.length == 3 &&
          action[0] == 'connect' &&
          action[1] is int &&
          action[2] is int) {
        final a = action[1] as int;
        final b = action[2] as int;
        if (a < 0 ||
            b < 0 ||
            a >= puzzle.jellyfish.length ||
            b >= puzzle.jellyfish.length ||
            game.connect(a, b) != BridgeResult.allowed)
          return null;
      } else if (action.length == 3 &&
          action[0] == 'remove' &&
          action[1] is int &&
          action[2] is int) {
        final bridge = bridgeBetween(action[1] as int, action[2] as int);
        if (!game.bridges.containsKey(bridge)) return null;
        game.remove(bridge);
      } else if (action.length == 1 &&
          action[0] == 'reset' &&
          game.bridges.isNotEmpty) {
        game.reset();
      } else {
        return null;
      }
    }
    game._lastBridgeChange = null;
    return game;
  }

  Map<Bridge, int> get bridges => _position.bridges;
  BridgeChange? get lastBridgeChange => _lastBridgeChange;
  BridgeStrand? get lastConnection => switch (_lastBridgeChange) {
    (added: true, fromUndo: false, :final strand) => strand,
    _ => null,
  };

  List<BridgeStrand> strandsFor(Bridge bridge) =>
      _position.strands[bridge] ?? const [];

  bool get canUndo => _history.isNotEmpty;
  int get bridgeCount =>
      bridges.values.fold(0, (total, count) => total + count);

  int freeTentacles(int index) {
    var free = puzzle.jellyfish[index].tentacles;
    for (final entry in bridges.entries) {
      if (entry.key.from == index || entry.key.to == index) {
        free -= entry.value;
      }
    }
    return free;
  }

  int get completeJellyfish => puzzle.jellyfish.indexed
      .where((entry) => freeTentacles(entry.$1) == 0)
      .length;

  List<JellyEmotion> get emotions {
    final remaining = [
      for (final (index, _) in puzzle.jellyfish.indexed) freeTentacles(index),
    ];
    if (remaining.every((free) => free == 0) && !won) {
      return List.filled(remaining.length, JellyEmotion.confused);
    }
    return [
      for (final (index, free) in remaining.indexed)
        if (free == 0)
          JellyEmotion.joyful
        else if (free == puzzle.jellyfish[index].tentacles)
          JellyEmotion.sad
        else
          JellyEmotion.calm,
    ];
  }

  List<List<int>> get companies {
    final adjacent = List.generate(puzzle.jellyfish.length, (_) => <int>[]);
    for (final bridge in bridges.keys) {
      adjacent[bridge.from].add(bridge.to);
      adjacent[bridge.to].add(bridge.from);
    }
    final reached = <int>{};
    final companies = <List<int>>[];
    for (var index = 0; index < adjacent.length; index++) {
      if (!reached.add(index)) continue;
      final members = [index];
      for (var cursor = 0; cursor < members.length; cursor++) {
        members.addAll(adjacent[members[cursor]].where(reached.add));
      }
      companies.add(members);
    }
    return companies;
  }

  // Replaying saved actions also recovers wins before a restart.
  bool _hasWon = false;
  bool get hasWon => _hasWon;

  bool get won =>
      completeJellyfish == puzzle.jellyfish.length && companies.length == 1;

  BridgeResult canConnect(int first, int second) {
    final bridge = bridgeBetween(first, second);
    if (!puzzle.neighbors.contains(bridge)) return BridgeResult.notNeighbors;
    if (bridges[bridge] == 2) return BridgeResult.doubleBridge;
    if (freeTentacles(first) == 0 || freeTentacles(second) == 0) {
      return BridgeResult.noFreeTentacle;
    }
    if (bridges.keys.any((other) => puzzle.crosses(bridge, other))) {
      return BridgeResult.crossesBridge;
    }
    return BridgeResult.allowed;
  }

  BridgeResult connect(int first, int second) {
    final result = canConnect(first, second);
    if (result == BridgeResult.allowed) {
      final bridge = bridgeBetween(first, second);
      final strand = BridgeStrand(
        first,
        second,
        freeTentacles(first),
        freeTentacles(second),
      );
      _replace(
        {
          ..._position.strands,
          bridge: List.unmodifiable([...strandsFor(bridge), strand]),
        },
        change: (strand: strand, added: true, fromUndo: false),
      );
      _actions.add(['connect', first, second]);
      if (!_hasWon && won) _hasWon = true;
    }
    return result;
  }

  void remove(Bridge bridge) {
    final strands = strandsFor(bridge);
    if (strands.isEmpty) return;
    final next = {..._position.strands};
    if (strands.length == 1) {
      next.remove(bridge);
    } else {
      next[bridge] = List.unmodifiable(strands.take(strands.length - 1));
    }
    _replace(
      next,
      change: (strand: strands.last, added: false, fromUndo: false),
    );
    _actions.add(['remove', bridge.from, bridge.to]);
  }

  void reset() {
    if (bridges.isNotEmpty) {
      _replace(const {});
      _actions.add(['reset']);
    }
  }

  void undo() {
    if (!canUndo) return;
    final (:position, :change) = _history.removeLast();
    _actions.removeLast();
    _position = position;
    _lastBridgeChange = change == null
        ? null
        : (strand: change.strand, added: !change.added, fromUndo: true);
  }

  void _replace(Map<Bridge, List<BridgeStrand>> next, {BridgeChange? change}) {
    _history.add((position: _position, change: change));
    _position = _Position(Map.unmodifiable(next));
    _lastBridgeChange = change;
  }
}
