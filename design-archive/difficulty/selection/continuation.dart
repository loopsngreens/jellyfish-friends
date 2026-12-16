// Offline study only. The forward simulation receives just a puzzle and a seed.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../boards.dart';
import '../series.dart';
import 'analysis.dart';

const paths = 512;
const seed = 20261216;
typedef Menu = ({List<int> choices, bool extended, double scan});
typedef PathStats = ({
  int first,
  int breaks,
  int jumps,
  double weight,
  double scan,
});

class LocalChains {
  LocalChains(this.graph);
  final BoardAnalysis graph;
  final _cache = <String, Menu>{};
  late final _distance = [
    for (var i = 0; i < graph.edges.length; i++)
      [for (var j = 0; j < graph.edges.length; j++) _gap(i, j)],
  ];

  // Minimum Manhattan distance between endpoints, zero for shared nodes.
  int _gap(int i, int j) {
    final a = graph.edges[i], b = graph.edges[j], fish = graph.puzzle.jellyfish;
    int distance(int u, int v) =>
        (fish[u].column - fish[v].column).abs() +
        (fish[u].row - fish[v].row).abs();
    return min(
      min(distance(a.from, b.from), distance(a.to, b.from)),
      min(distance(a.from, b.to), distance(a.to, b.to)),
    );
  }

  // Recompute one step after every strand. Cross-check parallel waves
  // separately against BoardAnalysis for both deduction methods.
  List<int> deductions(List<int> state, bool extended) {
    final free = [...graph.clues];
    final groups = List.generate(free.length, (i) => i);
    for (final (k, e) in graph.edges.indexed) {
      if (state[k] == 0) continue;
      free[e.from] -= state[k];
      free[e.to] -= state[k];
      if (extended) {
        final a = groups[e.from], b = groups[e.to];
        if (a != b) {
          for (var i = 0; i < groups.length; i++) {
            if (groups[i] == b) groups[i] = a;
          }
        }
      }
    }
    final remaining = List.filled(free.length, 0);
    if (extended) {
      for (var i = 0; i < groups.length; i++) remaining[groups[i]] += free[i];
    }
    final components = extended ? groups.toSet().length : 0;
    final slack = [for (final v in free) -v];
    final capacity = List.filled(state.length, 0);
    for (final (k, e) in graph.edges.indexed) {
      if (graph.conflicts[k].any((j) => state[j] > 0)) continue;
      var limit = min(2 - state[k], min(free[e.from], free[e.to]));
      final a = groups[e.from], b = groups[e.to];
      if (extended && components > (a == b ? 1 : 2)) {
        final ends = remaining[a] + (a == b ? 0 : remaining[b]);
        limit = min(limit, (ends - 1) ~/ 2);
      }
      slack[e.from] += limit;
      slack[e.to] += limit;
      capacity[k] = limit;
    }
    if (slack.any((s) => s < 0)) throw StateError('Impossible position');
    return [
      for (final (k, e) in graph.edges.indexed)
        max(0, capacity[k] - min(slack[e.from], slack[e.to])),
    ];
  }

  void checkWaves() {
    for (final mode in [false, true]) {
      final state = List.filled(graph.edges.length, 0);
      final expected = graph.waves(connectivity: mode);
      for (final step in [...expected, 0]) {
        final add = deductions(state, mode);
        if (add.reduce((a, b) => a + b) != step)
          throw StateError('Wave mismatch');
        for (var i = 0; i < state.length; i++) state[i] += add[i];
      }
    }
  }

  // Expected number of unfinished nodes inspected in random order until
  // one reveals a forced move using its own remaining clue alone.
  double _scan(List<int> state) {
    final free = [...graph.clues];
    for (final (k, e) in graph.edges.indexed) {
      free[e.from] -= state[k];
      free[e.to] -= state[k];
    }
    final room = List.filled(free.length, 0),
        widest = List.filled(free.length, 0);
    for (final (k, e) in graph.edges.indexed) {
      if (free[e.from] == 0 ||
          free[e.to] == 0 ||
          graph.conflicts[k].any((j) => state[j] > 0))
        continue;
      final cap = 2 - state[k];
      for (final v in [e.from, e.to]) {
        room[v] += cap;
        widest[v] = max(widest[v], cap);
      }
    }
    final open = free.where((v) => v > 0).length;
    var hints = 0;
    for (final (i, v) in free.indexed) {
      if (v > room[i] - widest[i]) hints++;
    }
    return hints == 0 ? open.toDouble() : (open + 1) / (hints + 1);
  }

  Menu _options(List<int> state) {
    return _cache.putIfAbsent(String.fromCharCodes(state), () {
      for (final mode in [false, true]) {
        final add = deductions(state, mode);
        final choices = [
          for (var k = 0; k < state.length; k++)
            if (add[k] > 0) k,
        ];
        if (choices.isNotEmpty)
          return (choices: choices, extended: mode, scan: _scan(state));
      }
      throw StateError('No forced move');
    });
  }

  PathStats run(Random random, List<int> state, {required bool nearest}) {
    var previous = -1, first = -1, breaks = 0, jumps = 0;
    var weight = 0.0, scan = 0.0;
    for (var line = 0; line < graph.lines; line++) {
      final menu = _options(state);
      final choices = menu.choices;
      var shortlist = choices;
      if (previous >= 0) {
        final dist = _distance[previous];
        final local = [
          for (final k in choices)
            if (dist[k] == 0) k,
        ];
        if (menu.extended || local.isEmpty) {
          breaks++;
          scan += menu.scan;
          weight += menu.extended ? 1.0 : 1.0 / choices.length;
        }
        if (choices.contains(previous)) {
          shortlist = [previous];
        } else if (local.isNotEmpty) {
          shortlist = local;
        } else {
          jumps++;
          if (nearest) {
            final d = choices.map((k) => dist[k]).reduce(min);
            shortlist = [
              for (final k in choices)
                if (dist[k] == d) k,
            ];
          }
        }
      }
      previous = shortlist[random.nextInt(shortlist.length)];
      if (line == 0) first = previous;
      state[previous]++;
    }
    return (
      first: first,
      breaks: breaks,
      jumps: jumps,
      weight: weight,
      scan: scan,
    );
  }
}

Map<String, Object> measure(SeriesBoard board) {
  final graph = BoardAnalysis(parseBoard(board.grid, board.number));
  final engine = LocalChains(graph)..checkWaves();
  final census = graph.count();
  if (census.connected != 1) throw StateError('Invalid catalog');
  final result = <String, Object>{'id': board.id, 'lines': graph.lines};
  for (final nearest in [false, true]) {
    final random = Random(seed);
    final runs = <PathStats>[];
    for (var i = 0; i < paths; i++) {
      final state = List.filled(graph.edges.length, 0);
      runs.add(engine.run(random, state, nearest: nearest));
      // Only check the final position, never use it to pick a move.
      for (final (k, v) in state.indexed) {
        if (v != census.first![k]) throw StateError('Incorrect final position');
      }
    }
    double average(Iterable<num> values) =>
        values.fold<num>(0, (a, b) => a + b) / values.length;
    if (nearest) {
      result['near'] = average(runs.map((r) => r.breaks));
    } else {
      final starts = <int, List<int>>{};
      for (final r in runs) (starts[r.first] ??= []).add(r.breaks);
      final counts = runs.map((r) => r.breaks).toList();
      result.addAll({
        'ends': average(counts),
        'scan': average(runs.map((r) => r.scan)),
        'weighted': average(runs.map((r) => r.weight)),
        'jumps': average(runs.map((r) => r.jumps)),
        'firstHalf': average(counts.take(paths ~/ 2)),
        'secondHalf': average(counts.skip(paths ~/ 2)),
        'low': counts.reduce(min),
        'high': counts.reduce(max),
        'starts': starts.values.map(average).toList()..sort(),
      });
    }
  }
  return result;
}

void main(List<String> args) {
  if (args.length != 1)
    throw ArgumentError('Expected a new file for board features');
  final rows = series.map(measure).toList();
  final payload = jsonEncode({
    'catalog': seriesVersion,
    'seed': seed,
    'paths': paths,
    'boards': rows,
  });
  final file = File(args.single)..createSync(exclusive: true);
  file.writeAsStringSync(payload, flush: true);
  if (file.readAsStringSync() != payload) throw StateError('Incomplete write');
  stdout.writeln(
    'Verified ${rows.length} boards, ${2 * paths * rows.length} paths.',
  );
}
