// Offline measurement for series-01. No history or ratings are read.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'continuation.dart' show LocalChains;

const trials = 512;
const shuffleSeed = 20261217;

// One clue alone. Other endpoints matter only when they are already full.
int minimumFromClue(int remaining, int room, int capacity) =>
    max(0, remaining - (room - capacity));

typedef View = ({
  Map<int, List<(int, int)>> centers,
  List<int> add,
  bool multiple,
  List<int> fallback,
});

class Passes {
  Passes(this.board) : exact = LocalChains(board);
  final BoardAnalysis board;
  final LocalChains exact;
  final Map<String, View> cache = {};

  View view(List<int> state) =>
      cache.putIfAbsent(String.fromCharCodes(state), () => _measure(state));

  View _measure(List<int> state) {
    final remaining = [...board.clues];
    for (final (k, e) in board.edges.indexed) {
      remaining[e.from] -= state[k];
      remaining[e.to] -= state[k];
    }
    final caps = List.filled(state.length, 0);
    final room = List.filled(remaining.length, 0);
    for (final (k, e) in board.edges.indexed) {
      if (remaining[e.from] == 0 ||
          remaining[e.to] == 0 ||
          board.conflicts[k].any((j) => state[j] > 0))
        continue;
      caps[k] = 2 - state[k];
      room[e.from] += caps[k];
      room[e.to] += caps[k];
    }
    final add = List.filled(state.length, 0);
    final centers = <int, List<(int, int)>>{};
    for (final (i, incident) in board.incident.indexed) {
      if (remaining[i] < 0 || remaining[i] > room[i])
        throw StateError('Impossible position');
      for (final k in incident) {
        final n = minimumFromClue(remaining[i], room[i], caps[k]);
        if (n == 0) continue;
        (centers[i] ??= []).add((k, n));
        add[k] = max(add[k], n);
      }
    }
    final edges = [
      for (final (k, v) in add.indexed)
        if (v > 0) board.edges[k],
    ];
    final multiple = edges.any(
      (e) => edges.any(
        (f) =>
            e.from != f.from &&
            e.from != f.to &&
            e.to != f.from &&
            e.to != f.to,
      ),
    );
    final fallback = <int>[];
    if (edges.isEmpty && remaining.any((n) => n > 0)) {
      for (final extended in [false, true]) {
        for (final (k, v) in exact.deductions(state, extended).indexed) {
          if (v > 0) fallback.add(k);
        }
        if (fallback.isNotEmpty) break;
      }
      if (fallback.isEmpty) throw StateError('No forced move');
    }
    return (centers: centers, add: add, multiple: multiple, fallback: fallback);
  }

  // Complete all obligations of this pass, merging shared edges by maximum.
  // New deductions are measured immediately but scheduled in the next pass.
  List<int> queue(View batch, Random rng) {
    if (batch.centers.isEmpty) {
      return [batch.fallback[rng.nextInt(batch.fallback.length)]];
    }
    final seen = List.filled(board.edges.length, 0);
    final order = batch.centers.keys.toList()..shuffle(rng);
    final moves = <int>[];
    for (final i in order) {
      final targets = [...batch.centers[i]!]..shuffle(rng);
      for (final (k, n) in targets) {
        while (seen[k] < n) {
          moves.add(k);
          seen[k]++;
        }
      }
    }
    return moves;
  }
}

Map<String, Object> measure(SeriesBoard b) {
  final board = BoardAnalysis(parseBoard(b.grid, b.number));
  final solver = Passes(board);
  final census = board.count();
  if (census.connected != 1) throw StateError('Wrong number of solutions');
  final zero = List.filled(board.edges.length, 0);
  final opening = solver.view(zero);
  final next = solver.view(opening.add);
  final head = opening.add.reduce((x, y) => x + y);
  final rng = Random(shuffleSeed);
  final sparse = <int>[];
  List<int>? closure;
  var dark = 0;
  for (var run = 0; run < trials; run++) {
    final state = [...zero];
    var onlySimple = true;
    var played = 0, thin = 0;
    while (played < board.lines) {
      final batch = solver.view(state);
      if (onlySimple && batch.centers.isEmpty) {
        closure ??= [...state];
        if (!samePosition(closure, state)) {
          throw StateError('Opening depends on order');
        }
        onlySimple = false;
      }
      final moves = solver.queue(batch, rng);
      if (moves.isEmpty) throw StateError('Empty queue');
      for (final k in moves) {
        if (played >= head) {
          final now = solver.view(state);
          if (board.lines - played > 2 && !now.multiple) thin++;
          if (now.centers.isEmpty) dark++;
          if (batch.centers.isNotEmpty && now.add[k] == 0)
            throw StateError('Lost obligation');
        }
        state[k]++;
        played++;
      }
    }
    if (!samePosition(state, census.first!)) {
      throw StateError('Wrong final position');
    }
    if (onlySimple) {
      closure ??= [...state];
      if (!samePosition(closure, state)) {
        throw StateError('Opening depends on order');
      }
    }
    sparse.add(thin);
  }
  double avg(Iterable<int> s) => s.reduce((a, b) => a + b) / s.length;
  return {
    'id': b.id,
    'lines': board.lines,
    'head': head,
    'centers': opening.centers.length,
    'nextCenters': next.centers.length,
    'nextPairs': next.add.where((v) => v > 0).length,
    'nextLines': next.add.reduce((a, b) => a + b),
    'multiple': next.multiple,
    'left': board.lines - head,
    'afterSimple': board.lines - closure!.reduce((x, y) => x + y),
    'thin': avg(sparse),
    'dark': dark / trials,
    'low': sparse.reduce(min),
    'high': sparse.reduce(max),
    'halfA': avg(sparse.take(trials ~/ 2)),
    'halfB': avg(sparse.skip(trials ~/ 2)),
  };
}

bool samePosition(List<int> a, List<int> b) =>
    a.length == b.length && a.indexed.every((p) => p.$2 == b[p.$1]);

void main(List<String> args) {
  if (args.length != 1)
    throw ArgumentError('Provide a new file for field measurements');
  final rows = series.map(measure).toList();
  final raw = jsonEncode({
    'catalog': seriesVersion,
    'seed': shuffleSeed,
    'trials': trials,
    'boards': rows,
  });
  final file = File(args.single)..createSync(exclusive: true);
  file.writeAsStringSync(raw, flush: true);
  if (file.readAsStringSync() != raw) throw StateError('Write failed');
  stdout.writeln(
    'Verified ${rows.length} fields and ${trials * rows.length} passes through the full puzzles.',
  );
}
