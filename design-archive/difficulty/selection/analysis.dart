import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

// Edges are in Puzzle order. Each value is the number of strands (0, 1, 2).
class Census {
  int connected = 0;
  int separate = 0;
  int rejected = 0;
  List<int>? first;
  List<int>? firstSeparate;
}

class BoardAnalysis {
  BoardAnalysis(this.puzzle) {
    for (final (i, edge) in edges.indexed) {
      incident[edge.from].add(i);
      incident[edge.to].add(i);
      for (var j = 0; j < i; j++) {
        if (puzzle.crosses(edge, edges[j])) {
          conflicts[i].add(j);
          conflicts[j].add(i);
        }
      }
    }
  }

  final Puzzle puzzle;
  late final edges = puzzle.neighbors.toList();
  late final clues = [for (final j in puzzle.jellyfish) j.tentacles];
  late final incident = List.generate(clues.length, (_) => <int>[]);
  late final conflicts = List.generate(edges.length, (_) => <int>[]);
  late final lines = clues.reduce((a, b) => a + b) ~/ 2;

  List<int> _groups(List<int> state) {
    final group = List.generate(clues.length, (i) => i);
    for (final (i, edge) in edges.indexed) {
      if (state[i] == 0) continue;
      final a = group[edge.from], b = group[edge.to];
      if (a == b) continue;
      for (var j = 0; j < group.length; j++) {
        if (group[j] == b) group[j] = a;
      }
    }
    return group;
  }

  // Partition by the first undecided edge. Never prune on connectivity:
  // complete disconnected assignments are a separate observation.
  Census count() {
    final result = Census();
    final state = List.filled(edges.length, 0);
    final free = [...clues];
    void search(int k) {
      if (k == edges.length) {
        if (free.any((v) => v != 0)) {
          result.rejected++;
        } else if (_groups(state).toSet().length == 1) {
          result.connected++;
          result.first ??= [...state];
        } else {
          result.separate++;
          result.firstSeparate ??= [...state];
        }
        return;
      }
      final (:from, :to) = edges[k];
      final blocked = conflicts[k].any((j) => state[j] != 0);
      final upper = blocked ? 0 : min(2, min(free[from], free[to]));
      int required(int i) =>
          free[i] - 2 * incident[i].where((j) => j > k).length;
      final lower = max(0, max(required(from), required(to)));
      // Count rejected prefixes, not all their possible descendants.
      result.rejected += 3 - max(0, upper - lower + 1);
      for (var n = lower; n <= upper; n++) {
        state[k] = n;
        free[from] -= n;
        free[to] -= n;
        search(k + 1);
        free[from] += n;
        free[to] += n;
      }
      state[k] = 0;
    }

    search(0);
    return result;
  }

  // Synchronous deductions. Each pass uses only the previous position.
  // Negative deductions are reflected in capacity, never counted as moves.
  List<int> waves({bool crossings = true, bool connectivity = false}) {
    final state = List.filled(edges.length, 0);
    final free = [...clues];
    final progress = <int>[];
    while (free.any((v) => v > 0)) {
      final group = _groups(state);
      final budget = List.filled(free.length, 0);
      for (var i = 0; i < free.length; i++) {
        budget[group[i]] += free[i];
      }
      final groups = group.toSet().length;
      int capacity(int k) {
        if (crossings && conflicts[k].any((j) => state[j] != 0)) return 0;
        final (:from, :to) = edges[k];
        var limit = min(2 - state[k], min(free[from], free[to]));
        final a = group[from], b = group[to];
        if (connectivity && groups > (a == b ? 1 : 2)) {
          final available = a == b ? budget[a] : budget[a] + budget[b];
          // Leave at least one free end to reach the rest of the board.
          limit = min(limit, (available - 1) ~/ 2);
        }
        return limit;
      }

      final caps = List.generate(edges.length, capacity);
      final add = List.filled(edges.length, 0);
      for (final (i, around) in incident.indexed) {
        final spare = around.fold<int>(0, (s, k) => s + caps[k]) - free[i];
        if (spare < 0) throw StateError('No completion possible');
        for (final k in around) {
          add[k] = max(add[k], caps[k] - spare);
        }
      }
      final step = add.fold<int>(0, (a, b) => a + b);
      if (step == 0) break;
      for (final (i, edge) in edges.indexed) {
        state[i] += add[i];
        free[edge.from] -= add[i];
        free[edge.to] -= add[i];
      }
      progress.add(step);
    }
    return progress;
  }
}
