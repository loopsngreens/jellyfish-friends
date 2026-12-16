import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../test/puzzle_test.dart' show samePuzzle;
import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'generator_test.dart' show certify, probes;
import 'logic.dart';
import 'pool.dart' show exclusions;
import 'select.dart' show Draw;

// Islands, lines, weakest sufficient rule set. The order is intentional.
const plan = [
  (6, 5, 1),
  (6, 7, 1),
  (7, 8, 1),
  (7, 8, 2),
  (7, 7, 3),
  (6, 6, 1),
  (8, 9, 1),
  (8, 9, 3),
  (8, 10, 2),
  (9, 11, 1),
  (7, 8, 1),
  (8, 10, 2),
  (9, 12, 1),
  (8, 9, 3),
  (7, 8, 1),
  (10, 13, 1),
  (9, 11, 2),
  (9, 10, 3),
  (7, 8, 1),
  (10, 13, 1),
  (8, 9, 1),
  (10, 12, 2),
  (11, 15, 1),
  (10, 13, 2),
  (7, 8, 1),
  (11, 14, 1),
  (10, 13, 2),
  (11, 14, 3),
  (8, 9, 1),
  (12, 16, 1),
  (8, 9, 2),
  (10, 12, 1),
  (11, 14, 2),
  (13, 18, 1),
  (9, 10, 1),
  (12, 15, 3),
  (7, 8, 1),
  (13, 18, 1),
  (10, 12, 2),
  (11, 14, 1),
  (9, 10, 1),
  (11, 14, 2),
  (13, 17, 3),
  (8, 9, 1),
  (12, 16, 2),
  (10, 13, 1),
  (15, 20, 1),
  (12, 15, 3),
  (8, 9, 1),
  (13, 17, 2),
];

bool fits(int no, BoardAnalysis g, Logic l) {
  final (size, lines, grade) = plan[no - 1];
  if (l.grade != grade || g.lines != lines || g.clues.length != size)
    return false;
  final rules = l.trace.map((s) => s['rule']).toSet();
  final left = lines - (l.report()['openingLines'] as int);
  bool center(int n, bool one) => l.nodes.any(
    (i) =>
        g.clues[i] == n &&
        g.incident[i].length == 2 &&
        g.incident[i].any((k) => g.clues[l.other(k, i)] == 1) == one,
  );
  bool pair(int n) => l.trace.any((s) {
    if (s['rule'] != 7) return false;
    final e = g.edges[s['edge'] as int];
    return g.clues[e.from] == n &&
        g.incident[e.from].length == 2 &&
        g.incident[e.to].length == 2;
  });
  if (no < 7 && g.conflicts.any((c) => c.isNotEmpty)) return false;
  if (no <= 15 && g.clues.any((v) => v > 5)) return false;
  if (rules.contains(9) || rules.contains(8)) return false;
  if (grade == 3 && !rules.contains(7)) return false;
  switch (no) {
    case 1:
      return g.edges.length == size - 1 && g.clues.contains(3);
    case 2:
      return center(4, false);
    case 3:
      return center(3, false) &&
          !g.clues.contains(4) &&
          !g.clues.contains(5) &&
          g.clues.where((n) => n == 3).length <= 3;
    case 4:
      return l.trace.any(
        (s) =>
            s['rule'] == 4 &&
            g.clues[s['because'] as int] == 3 &&
            g.incident[s['because'] as int].any(
              (k) =>
                  g.clues[l.other(k, s['because'] as int)] == 1 &&
                  g.incident[l.other(k, s['because'] as int)].length > 1,
            ),
      );
    case 5:
      return pair(1);
    case 7:
      return rules.contains(6) &&
          g.conflicts.where((c) => c.isNotEmpty).length == 2;
    case 8:
      return pair(2);
    case 12:
    case 24:
    case 39:
      return rules.contains(6);
    case 13:
      return g.clues.contains(5);
    case 16:
      return g.clues.contains(6);
    case 18:
    case 28:
    case 36:
    case 48:
      return left >= 6;
    case 50:
      return left >= 5 && left <= 9 && rules.contains(6);
  }
  return true;
}

void main() {
  test(
    'Sandy 01: 50 distinct boards with one connected solution in both searches',
    () {
      const drawNew = bool.fromEnvironment('DRAW_SANDY');
      final file = File('design-archive/difficulty/sandy-01.json');
      final old = [
        ...exclusions(),
        for (final b in series) parseBoard(b.grid, b.number),
        for (final grid in probes) parseBoard(grid, 0),
      ];
      const previous = String.fromEnvironment('PREVIOUS_GRIDS');
      if (previous.isNotEmpty) {
        for (final grid in previous.split(';')) {
          old.add(parseBoard(grid, 0));
        }
      }
      final grids = drawNew
          ? <String>[]
          : (jsonDecode(file.readAsStringSync())['cases'] as List)
                .map((v) => v['grid'] as String)
                .toList();
      if (!drawNew) expect(grids, hasLength(50));
      final report = <Object>[];
      for (final (idx, (n, lines, grade)) in plan.indexed) {
        final no = idx + 1;
        final draw = Draw(161226 + no * 977);
        for (var t = 0; t < (drawNew ? 24000 : 1); t++) {
          final w = (n < 11 ? 3 : 4) + (t ~/ 5 + (no < 9 ? 0 : idx)) % 2;
          final h = (n / w).ceil() + 1 + (t ~/ 10) % 2;
          if (drawNew && (w > h + 1 || h > 7)) continue;
          final cycles = (t % 5).clamp(0, lines - n + 1).clamp(0, 2);
          final grid = drawNew
              ? draw.generate(w, h, n, lines - n + 1 - cycles, cycles: cycles)
              : grids[idx];
          if (grid == null) continue;
          final p = parseBoard(grid, no), g = BoardAnalysis(p);
          final c = g.count();
          if (c.connected != 1) continue;
          final logic = Logic(g)..run(3);
          if (!fits(no, g, logic)) continue;
          if (old.any((q) => q.jellyfish.length == n && samePuzzle(q, p)))
            continue;
          certify(g, c, logic);
          old.add(p);
          if (drawNew) grids.add(grid);
          report.add({'number': no, 'grid': grid, ...logic.report()});
          print('$no $grid $grade after $t');
          break;
        }
        expect(report.length, no, reason: 'Check field $no');
      }
      expect(report, hasLength(50));
      final out = Directory('build/sandy-check')..createSync(recursive: true);
      File('${out.path}/analysis.json').writeAsStringSync(jsonEncode(report));
      if (drawNew)
        File('${out.path}/sandy-01.json').writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({
            'cases': [
              for (final g in grids) {'grid': g},
            ],
          }),
        );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
