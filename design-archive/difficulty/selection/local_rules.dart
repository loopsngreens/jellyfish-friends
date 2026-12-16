// Offline coverage audit. Only the frozen public puzzle grids are inputs.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'continuation.dart' show LocalChains;

class LocalRules {
  LocalRules(this.board) : chain = LocalChains(board);
  final BoardAnalysis board;
  final LocalChains chain;

  List<int> close(List<int> start, {required bool pairs, required bool exact}) {
    final s = [...start];
    while (true) {
      final free = [...board.clues];
      for (final (k, e) in board.edges.indexed) {
        free[e.from] -= s[k];
        free[e.to] -= s[k];
      }
      int capacity(int k) {
        final e = board.edges[k];
        final i = e.from, j = e.to;
        if (free[i] == 0 ||
            free[j] == 0 ||
            board.conflicts[k].any((x) => s[x] > 0))
          return 0;
        final clue = board.clues[i];
        final limit =
            pairs && free.length > 2 && clue == board.clues[j] && clue <= 2
            ? clue - 1
            : 2;
        final space = limit - s[k];
        if (space < 0) throw StateError('Isolation');
        return exact ? min(space, min(free[i], free[j])) : space;
      }

      final caps = List.generate(s.length, capacity);
      int? next;
      for (final (i, incident) in board.incident.indexed) {
        final slack = incident.fold<int>(-free[i], (sum, k) => sum + caps[k]);
        if (slack < 0) throw StateError('Unsolvable position');
        for (final k in incident) {
          if (caps[k] > slack) next ??= k;
        }
      }
      if (next == null) return s;
      s[next]++;
    }
  }

  List<int> distances(List<int> s, List<int> victory) {
    if (s.indexed.every((p) => p.$2 == victory[p.$1])) return [0];
    final lengths = <int>{};
    for (final (k, v) in chain.deductions(s, true).indexed) {
      if (v == 0) continue;
      final copy = [...s];
      copy[k]++;
      final next = close(copy, pairs: true, exact: true);
      for (final n in distances(next, victory)) {
        lengths.add(n + 1);
      }
    }
    if (lengths.isEmpty) throw StateError('No continuation');
    return lengths.toList()..sort();
  }
}

Map<String, Object> audit(SeriesBoard row) {
  final g = BoardAnalysis(parseBoard(row.grid, row.number));
  final rules = LocalRules(g);
  final check = g.count();
  if (check.connected != 1) throw StateError('Ambiguity');
  final zero = List.filled(g.edges.length, 0);
  final layers = [
    for (final exact in [false, true])
      for (final pairs in [false, true])
        rules.close(zero, pairs: pairs, exact: exact),
  ];
  for (final s in layers) {
    if (s.indexed.any((p) => p.$2 > check.first![p.$1]))
      throw StateError('Not a subset of the solution');
  }
  return {
    'n': row.number,
    'grid': row.grid,
    'layers': [
      for (final s in layers)
        [
          for (final (i, e) in g.edges.indexed)
            if (s[i] > 0) [e.from, e.to, s[i]],
        ],
    ],
    'extra': rules.distances(layers.last, check.first!),
  };
}

void main(List<String> args) {
  final rows = series.map(audit).toList();
  final output = File(args.single)..createSync(exclusive: true);
  output.writeAsStringSync(jsonEncode(rows));
  stdout.writeln(
    'Verified ${rows.length} puzzles, ${rows.where((row) => (row["extra"] as List<int>).first > 0).length} with group deductions.',
  );
}
