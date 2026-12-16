import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

import '../series.dart';
import '../study/history.dart' show stamp;
import 'balance.dart' show Drawing;
import 'catalog.dart' show approvedPool, approvedPairs;
import 'pairs.dart';

typedef Field = ({String id, int fold, List<double> x});
typedef Design = ({
  List<Field> fields,
  String split,
  String features,
  int families,
});

// Only measurements available from the frozen puzzles, never from play.
List<double> _features(Profile p) => List<double>.unmodifiable([
  for (final key in [
    'jellies',
    'lines',
    'doubles',
    'crossings',
    'density',
    'target',
  ])
    (p.data[key] as num).toDouble(),
  p.reach.toDouble(),
  p.totals[0] / p.lines,
  p.totals[1] / p.lines,
  (p.waves[1].firstOrNull ?? 0) / p.lines,
  p.peak(1) / p.lines,
  log(1 + p.separate),
]);

// Include paths through all unused pairs before restricting to the edition.
Design design(
  List<RecordMap> pool,
  List<RecordMap> pairs,
  List<RecordMap> index,
  bool Function(Puzzle, Puzzle) samePuzzle,
) {
  if (stamp(pool) != approvedPool ||
      stamp(pairs) != approvedPairs ||
      stamp(index) != '9512338') {
    throw StateError('Unexpected inputs');
  }
  final profiles = {for (final row in pool) row['id'] as String: Profile(row)};
  final drawings = <String, Drawing>{
    for (final pair in pairs)
      for (final id in pair['ids']) id: Drawing(profiles[id]!.data['board']),
  };
  final parent = {for (final id in drawings.keys) id: id};
  String root(String id) =>
      parent[id] == id ? id : parent[id] = root(parent[id]!);
  for (final pair in pairs) {
    final ids = pair['ids'] as List;
    parent[ids.last] = ids.first;
  }
  final keys = drawings.keys.toList();
  for (final (i, id) in keys.indexed) {
    for (var j = 0; j < i; j++) {
      final other = keys[j];
      if (root(id) != root(other) &&
          drawings[id]!.closeTo(drawings[other]!, samePuzzle)) {
        parent[root(id)] = root(other);
      }
    }
  }
  final families = <String, List<int>>{};
  for (final (i, row) in index.indexed) {
    if (row['id'] != series[i].id ||
        row['fingerprint'] != stamp(series[i].grid)) {
      throw StateError('Catalog mismatch');
    }
    (families[root(row['candidate'])] ??= []).add(i);
  }
  final groups = families.values.toList();
  final folds = _assign(groups, [for (final r in index) r['axis'] as String]);
  final fields = <Field>[
    for (final (i, r) in index.indexed)
      (
        id: series[i].id,
        fold: folds[i],
        x: _features(profiles[r['candidate']]!),
      ),
  ];
  return (
    fields: List<Field>.unmodifiable(fields),
    split: stamp([
      for (final f in fields) [f.id, f.fold],
    ]),
    features: stamp([
      for (final f in fields) [f.id, f.x],
    ]),
    families: groups.length,
  );
}

// Fill two places in each of the 25 blocks per fold. Search constrained
// families first. The deterministic tie breaker never reads the ratings.
List<int> _assign(List<List<int>> groups, List<String> axes) {
  var seed = 20261214;
  int draw() => seed = seed * 48271 % 2147483647;
  final folds = List.filled(250, -1);
  for (var attempt = 0; attempt < 200; attempt++) {
    final counts = List.generate(5, (_) => List.filled(25, 0));
    final seen = List.generate(5, (_) => <String, int>{});
    final ties = [for (final _ in groups) draw()];
    final order = List.generate(groups.length, (i) => i)
      ..sort((a, b) {
        final diff = groups[b].length.compareTo(groups[a].length);
        return diff == 0 ? ties[a].compareTo(ties[b]) : diff;
      });
    var budget = 3000;
    bool search(int at) {
      if (--budget < 0) return false;
      if (at == order.length)
        return seen.every((s) => s.length == Contrast.values.length);
      var best = at, fewest = 6;
      List<int> choices = [];
      for (var j = at; j < order.length; j++) {
        final g = groups[order[j]];
        final valid = <int>[];
        for (var k = 0; k < 5; k++) {
          var ok = true;
          for (final i in g) {
            if (++counts[k][i ~/ 10] > 2) ok = false;
          }
          for (final i in g) counts[k][i ~/ 10]--;
          if (ok) valid.add(k);
        }
        if (valid.isEmpty) return false;
        if (valid.length < fewest) {
          best = j;
          choices = valid;
          fewest = valid.length;
        }
      }
      final group = groups[order[best]];
      final rank = [
        for (var k = 0; k < 5; k++)
          group.where((i) => seen[k].containsKey(axes[i])).length * 100 +
              draw() % 100,
      ];
      choices.sort((a, b) => rank[a].compareTo(rank[b]));
      final tmp = order[at];
      order[at] = order[best];
      order[best] = tmp;
      for (final k in choices) {
        for (final i in group) {
          folds[i] = k;
          counts[k][i ~/ 10]++;
          seen[k].update(axes[i], (v) => v + 1, ifAbsent: () => 1);
        }
        if (search(at + 1)) return true;
        for (final i in group) {
          counts[k][i ~/ 10]--;
          if (seen[k].update(axes[i], (v) => v - 1) == 0)
            seen[k].remove(axes[i]);
        }
      }
      order[best] = order[at];
      order[at] = tmp;
      return false;
    }

    if (search(0)) return folds;
  }
  throw StateError('No valid split within search budget');
}
