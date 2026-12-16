import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/puzzle.dart';

import '../../../test/difficulty_trial_test.dart' show solutions;
import '../../../test/puzzle_test.dart' show samePuzzle;
import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'continuation.dart';
import 'select.dart' show Draw, total;
import 'pool.dart' show exclusions;
import 'local_rules.dart';

void main() {
  const dir = String.fromEnvironment('SOLO_DIR');
  test('Find and verify one compact study field', () {
    final six =
        jsonDecode(File('$dir/six-frozen.json').readAsStringSync())['cases']
            as List;
    final old = [
      ...exclusions(),
      for (final b in series) parseBoard(b.grid, 0),
      for (final b in six) parseBoard(b['grid'], 0),
    ];
    final draw = Draw(16122026);
    for (final n in [7, 8, 9, 10, 11]) {
      for (int a = 0; a < 60000; a++) {
        final grid = draw.generate(
          3 + (a ~/ 15) % 2,
          4 + (a ~/ 30) % 3,
          n,
          a % 5,
          cycles: (a ~/ 5) % 3,
        );
        if (grid == null) continue;
        final p = parseBoard(grid, 1);
        final g = BoardAnalysis(p);
        final engine = LocalChains(g);
        final rules = LocalRules(g);
        List<int> next(List<int> s) {
          final v = engine.deductions(s, true);
          final local = rules.close(s, pairs: true, exact: true);
          return [
            for (final (i, x) in v.indexed)
              if (x > 0 || local[i] > s[i]) i,
          ];
        }

        List<int> close(List<int> s) {
          while (true) {
            final opts = next(s);
            if (opts.isEmpty) return s;
            s[opts.first]++;
          }
        }

        final zero = List.filled(g.edges.length, 0);
        final stop = close([...zero]);
        if (total(stop) < 2 || total(stop) > g.lines - 4) continue;
        final free = [...g.clues];
        for (final (k, e) in g.edges.indexed) {
          free[e.from] -= stop[k];
          free[e.to] -= stop[k];
        }
        final candidates = [
          for (final (k, e) in g.edges.indexed)
            if (stop[k] > 0 ||
                free[e.from] > 0 &&
                    free[e.to] > 0 &&
                    !g.conflicts[k].any((j) => stop[j] > 0))
              k,
        ];
        final cuts = <int>[];
        for (final skip in candidates) {
          if (stop[skip] > 0) continue;
          final side = {g.edges[skip].from};
          for (int j = 0; j < n; j++) {
            for (final k in candidates) {
              if (k == skip) continue;
              final e = g.edges[k];
              if (side.contains(e.from) || side.contains(e.to))
                side.addAll([e.from, e.to]);
            }
          }
          if (!side.contains(g.edges[skip].to) &&
              side.length >= 3 &&
              side.length <= n - 3)
            cuts.add(skip);
        }
        if (cuts.isEmpty) continue;
        final after = [...stop];
        after[cuts.first]++;
        if (total(close(after)) != g.lines) continue;
        final census = g.count();
        if (census.connected != 1 || old.any((o) => samePuzzle(o, p))) continue;
        final states = <String>{};
        bool check(List<int> s) {
          if (!states.add(String.fromCharCodes(s))) return true;
          final opts = next(s);
          if (opts.isEmpty) return s.indexed.every((p) => stop[p.$1] == p.$2);
          return opts.every((i) {
            final t = [...s];
            t[i]++;
            return check(t);
          });
        }

        if (!check(zero)) continue;
        final wins = solutions(p).take(2).toList();
        expect(wins, hasLength(1));
        final game = Game(p);
        for (final e in wins.single) {
          expect(game.connect(e.from, e.to), BridgeResult.allowed);
        }
        expect(game.won, isTrue);
        for (final (k, e) in p.neighbors.indexed) {
          expect(game.bridges[e] ?? 0, census.first![k]);
          expect(after[k], census.first![k]);
        }
        final payload = jsonEncode({
          'cases': [
            {'grid': grid},
          ],
          'stop': stop,
          'states': states.length,
          'solution': [
            for (final e in wins.single) [e.from, e.to],
          ],
        });
        final out = File('$dir/solo-small.json');
        if (out.existsSync()) {
          expect(out.readAsStringSync(), payload);
        } else {
          out.createSync(exclusive: true);
          out.writeAsStringSync(payload);
        }
        print(
          'Verified $n jellyfish, ${g.lines} lines, ${states.length} reachable positions, ${old.length} comparisons',
        );
        return;
      }
    }
    fail('No field');
  }, skip: dir.isEmpty ? 'Pass SOLO_DIR' : null);
}
