// Structural probe of the ordinary rules. Run outside the published game.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/puzzle.dart';

import '../../../test/difficulty_trial_test.dart' show solutions;
import '../../../test/puzzle_test.dart' show samePuzzle;
import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'pool.dart' show exclusions;
import 'select.dart' show Draw, total;
import 'visibility.dart' show Passes;

typedef Cost = ({int low, int high});

// Exhaust all single-clue deductions. Branch only when they run out,
// considering each individual line forced by exact neighbor capacities.
class Probe {
  Probe(this.g) : passes = Passes(g);
  final BoardAnalysis g;
  final Passes passes;
  final memo = <String, Cost>{};
  int start = 0, left = 0;
  Cost walk(List<int> position, {bool root = false}) {
    var state = [...position];
    if (root) start = total(passes.view(state).add);
    while (true) {
      final a = passes.view(state).add;
      if (total(a) == 0) break;
      for (final (k, n) in a.indexed) {
        state[k] += n;
      }
    }
    if (root) left = g.lines - total(state);
    if (total(state) == g.lines) return (low: 0, high: 0);
    return memo.putIfAbsent(String.fromCharCodes(state), () {
      final choices = passes.exact.deductions(state, false);
      int low = 100, high = 0;
      for (final (k, n) in choices.indexed) {
        if (n <= 0) continue;
        final next = [...state];
        next[k]++;
        final sub = walk(next);
        low = min(low, sub.low + 1);
        high = max(high, sub.high + 1);
      }
      if (high == 0) throw StateError('This board needs another rule');
      return (low: low, high: high);
    });
  }
}

void main() {
  const directory = String.fromEnvironment('SIX_DIR');
  const explore = bool.fromEnvironment('SIX_EXPLORE');
  if (directory.isEmpty) {
    test(
      'Private research probe',
      () {},
      skip: 'Pass a separate SIX_DIR for the probe',
    );
    return;
  }
  if (explore) {
    test('Prepare blind probe candidates in a private directory', () {
      final draw = Draw(520261216);
      final rows = <Map<String, Object>>[];
      for (final (w, h, n, d) in [(4, 4, 9, 3), (6, 8, 20, 7)]) {
        int count = 0;
        for (int a = 0; a < 200000 && count < (w == 4 ? 1000 : 10000); a++) {
          final s = draw.generate(w, h, n, d);
          if (s == null) continue;
          final g = BoardAnalysis(parseBoard(s, 0));
          if (total(g.waves()) != g.lines) continue;
          final v = Probe(g);
          final cost = v.walk(List.filled(g.edges.length, 0), root: true);
          if (cost.low != cost.high) continue;
          final census = g.count();
          if (census.connected != 1) throw StateError('Solution count');
          rows.add({
            'grid': s,
            'clues': ([...g.clues]..sort()).join(),
            'width': w,
            'head': v.start,
            'left': v.left,
            'steps': cost.low,
            'cross': total(g.conflicts.map((e) => e.length)) ~/ 2,
            'edges': g.edges.length,
          });
          count++;
        }
      }
      final out = File('$directory/six-options.json')
        ..createSync(exclusive: true);
      out.writeAsStringSync(jsonEncode(rows));
    });
    return;
  }
  test(
    'Six fresh fields, unique connected multiplicities and expected deductions',
    () {
      final seen = [
        ...exclusions(),
        for (final b in series) parseBoard(b.grid, b.number),
      ];
      final list =
          jsonDecode(
                File('$directory/six-frozen.json').readAsStringSync(),
              )['cases']
              as List;
      expect(list.length, 6);
      final groups = <int>[];
      final counts = <bool, List<int>>{false: [], true: []};
      final matched = <bool, (String, int, int, int)>{};
      final solutionsForTest = <Object>[];
      for (final (i, r) in list.indexed) {
        final p = parseBoard(r['grid'], i + 1);
        expect(seen.any((old) => samePuzzle(old, p)), isFalse);
        seen.add(p);
        final g = BoardAnalysis(p);
        final census = g.count();
        expect(census.connected, 1);
        final one = solutions(p).take(2).toList();
        expect(one.length, 1);
        final game = Game(p);
        for (final e in one.single) {
          expect(game.connect(e.from, e.to), BridgeResult.allowed);
        }
        expect(game.won, isTrue);
        for (final (k, e) in p.neighbors.indexed) {
          expect(game.bridges[e] ?? 0, census.first![k]);
        }
        expect(total(g.waves()), g.lines);
        final probe = Probe(g);
        final range = probe.walk(List.filled(g.edges.length, 0), root: true);
        expect(range.low, r['steps']);
        expect(range.high, range.low);
        expect(probe.start, r['head']);
        expect(probe.left, r['left']);
        final large = p.jellyfish.length == 20;
        expect(p.jellyfish.length, large ? 20 : 9);
        expect(g.lines, large ? 26 : 11);
        final rows = (r['grid'] as String).split('/');
        expect(rows.length, large ? 8 : 4);
        expect(rows.every((row) => row.length == (large ? 6 : 4)), isTrue);
        final descriptor = (
          ([...g.clues]..sort()).join(),
          probe.start,
          total(g.conflicts.map((e) => e.length)) ~/ 2,
          g.edges.length,
        );
        expect(descriptor, matched.putIfAbsent(large, () => descriptor));
        expect(census.first!.where((x) => x == 2).length, large ? 7 : 3);
        final grade = 1 + (large ? 1 : 0) + (range.low > 0 ? 1 : 0);
        expect(grade, r['group']);
        groups.add(grade);
        counts[large]!.add(range.low);
        solutionsForTest.add([
          for (final e in one.single) [e.from, e.to],
        ]);
      }
      expect(groups..sort(), [1, 1, 2, 2, 3, 3]);
      expect(counts[false]!..sort(), [0, 0, 2]);
      expect(counts[true]!..sort(), [0, 2, 4]);
      if (const bool.fromEnvironment('SIX_CHECK_UI')) {
        final out = File('$directory/six-check-only.json')
          ..createSync(exclusive: true);
        out.writeAsStringSync(jsonEncode(solutionsForTest));
      }
    },
  );
}
