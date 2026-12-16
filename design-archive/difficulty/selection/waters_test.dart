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
import 'sandy_test.dart' as sandy show fits;
import 'select.dart' show Draw;

// Every row is one wave of ten fields. Each pair specifies lines and tier.
const waves = [
  // Glass
  [
    (9, 1),
    (13, 1),
    (16, 2),
    (10, 1),
    (14, 3),
    (18, 2),
    (11, 1),
    (15, 2),
    (20, 3),
    (12, 2),
  ],
  [
    (10, 1),
    (15, 2),
    (17, 3),
    (11, 1),
    (14, 2),
    (20, 4),
    (16, 1),
    (10, 3),
    (18, 2),
    (14, 1),
  ],
  [
    (11, 2),
    (16, 1),
    (20, 3),
    (12, 2),
    (17, 3),
    (21, 1),
    (10, 3),
    (15, 2),
    (23, 3),
    (12, 1),
  ],
  [
    (13, 1),
    (20, 3),
    (11, 2),
    (21, 3),
    (16, 2),
    (12, 1),
    (19, 3),
    (24, 4),
    (10, 1),
    (15, 2),
  ],
  [
    (9, 1),
    (16, 2),
    (21, 3),
    (13, 2),
    (18, 3),
    (11, 1),
    (25, 1),
    (17, 4),
    (10, 1),
    (16, 2),
  ],
  // Garden
  [
    (10, 1),
    (15, 2),
    (19, 3),
    (12, 2),
    (17, 3),
    (21, 1),
    (13, 2),
    (18, 3),
    (22, 4),
    (11, 1),
  ],
  [
    (12, 3),
    (20, 2),
    (21, 1),
    (25, 3),
    (18, 4),
    (14, 1),
    (10, 2),
    (16, 3),
    (22, 2),
    (14, 2),
  ],
  [
    (26, 1),
    (18, 3),
    (23, 2),
    (21, 3),
    (15, 4),
    (13, 1),
    (12, 3),
    (17, 4),
    (11, 2),
    (10, 1),
  ],
  [
    (14, 2),
    (20, 3),
    (16, 4),
    (12, 1),
    (23, 1),
    (18, 3),
    (14, 2),
    (24, 3),
    (11, 1),
    (17, 2),
  ],
  [
    (10, 1),
    (20, 2),
    (24, 3),
    (15, 4),
    (12, 2),
    (19, 1),
    (27, 3),
    (18, 4),
    (11, 1),
    (17, 3),
  ],
  // Silk
  [
    (10, 1),
    (16, 2),
    (21, 3),
    (25, 2),
    (19, 4),
    (17, 1),
    (12, 3),
    (14, 3),
    (23, 4),
    (13, 2),
  ],
  [
    (14, 3),
    (20, 1),
    (12, 2),
    (18, 3),
    (22, 4),
    (16, 2),
    (26, 1),
    (11, 4),
    (15, 2),
    (21, 3),
  ],
  [
    (12, 1),
    (17, 3),
    (24, 2),
    (27, 3),
    (20, 4),
    (14, 2),
    (13, 3),
    (20, 3),
    (22, 4),
    (11, 2),
  ],
  [
    (15, 2),
    (21, 3),
    (17, 4),
    (12, 1),
    (24, 3),
    (26, 2),
    (19, 3),
    (16, 4),
    (10, 1),
    (17, 2),
  ],
  [
    (11, 1),
    (20, 2),
    (23, 3),
    (14, 4),
    (16, 1),
    (21, 3),
    (28, 3),
    (18, 4),
    (12, 1),
    (19, 3),
  ],
  // Amber
  [
    (9, 1),
    (17, 2),
    (22, 3),
    (11, 3),
    (19, 4),
    (18, 1),
    (14, 2),
    (25, 1),
    (21, 3),
    (10, 2),
  ],
  [
    (12, 3),
    (20, 4),
    (16, 2),
    (23, 1),
    (10, 3),
    (17, 3),
    (26, 2),
    (14, 4),
    (12, 2),
    (19, 3),
  ],
  [
    (11, 2),
    (24, 3),
    (21, 1),
    (27, 3),
    (20, 4),
    (13, 2),
    (10, 1),
    (17, 4),
    (18, 2),
    (12, 3),
  ],
  [
    (14, 3),
    (22, 2),
    (12, 4),
    (18, 2),
    (24, 2),
    (16, 4),
    (18, 1),
    (26, 3),
    (11, 1),
    (17, 3),
  ],
  [
    (24, 3),
    (19, 4),
    (10, 2),
    (15, 4),
    (12, 1),
    (21, 3),
    (23, 3),
    (18, 4),
    (10, 1),
    (18, 3),
  ],
];
const root = 'design-archive/difficulty';
List<String> readGrids(String file) =>
    (jsonDecode(File(file).readAsStringSync())['cases'] as List)
        .map((v) => v['grid'] as String)
        .toList();

void main() {
  test('Waters 01: certify every grid, including frozen sandy-01', () {
    const generate = bool.fromEnvironment('DRAW_WATERS');
    final known = [
      ...exclusions(),
      for (final b in series) parseBoard(b.grid, b.number),
      for (final grid in probes) parseBoard(grid, 0),
    ];
    const previous = String.fromEnvironment('PREVIOUS_GRIDS');
    if (previous.isNotEmpty)
      known.addAll(previous.split(';').map((s) => parseBoard(s, 0)));
    final grids = readGrids('$root/sandy-01.json');
    expect(grids.length, 50);
    if (!generate) grids.addAll(readGrids('$root/waters-01.json'));
    final report = <Object>[];
    for (int i = 0; i < 250; i++) {
      final no = i + 1, frozen = i < 50;
      final (lines, grade) = frozen ? (0, 0) : waves[(i - 50) ~/ 10][i % 10];
      final draw = Draw(16122026 + no * 977);
      final fresh = generate && !frozen;
      for (int t = 0; t < (fresh ? 30000 : 1); t++) {
        String? grid;
        if (fresh) {
          final n = ((lines * 0.73).round() + ((t ~/ 7 + no) % 4) - 1).clamp(
            7,
            20,
          );
          final w =
              (n <= 10
                  ? 3
                  : n <= 15
                  ? 4
                  : 5) +
              (t ~/ 3 + no) % 2;
          final h = (n / w).ceil() + 1 + (t ~/ 12) % 2;
          final cycles = (t % 3).clamp(0, lines - n + 1);
          grid = draw.generate(w, h, n, lines - n + 1 - cycles, cycles: cycles);
        } else {
          grid = grids[i];
        }
        if (grid == null) continue;
        final p = parseBoard(grid, no), g = BoardAnalysis(p);
        if (!frozen && (g.lines != lines || g.clues.any((n) => n > 6)))
          continue;
        final l = Logic(g)..run(4);
        if (frozen ? !sandy.fits(no, g, l) : l.grade != grade) continue;
        final meta = l.report();
        final left = g.lines - (meta['openingLines'] as int);
        if (!frozen) {
          // Keep long puzzles approachable, cap search chains. Open each bay gently.
          if (grade == 4 && ((meta['peakRuns'] as int) > 2 || left > 14))
            continue;
          if (lines >= 25 && left > 10) continue;
          if (grade > 1 && lines >= 14 && left < 3) continue;
          if (i % 10 == 7 && grade == 4 && left < 5) continue;
          if (i % 50 == 49 && left > 10) continue;
        }
        final c = g.count();
        if (c.connected != 1) continue;
        if (known.any(
          (q) => q.jellyfish.length == p.jellyfish.length && samePuzzle(q, p),
        ))
          continue;
        certify(g, c, l);
        known.add(p);
        if (fresh) grids.add(grid);
        report.add({'number': no, 'grid': grid, 'attempt': t + 1, ...meta});
        break;
      }
      expect(report.length, no, reason: 'Missing #$no ($lines, $grade)');
      if (no % 50 == 0) print('Certified $no');
    }
    expect(grids.length, 250);
    final out = Directory('build/waters-check')..createSync(recursive: true);
    File('${out.path}/analysis.json').writeAsStringSync(jsonEncode(report));
    if (generate)
      File('${out.path}/waters-01.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'cases': [
            for (final g in grids.skip(50)) {'grid': g},
          ],
        }),
      );
  }, timeout: const Timeout(Duration(minutes: 8)));
}
