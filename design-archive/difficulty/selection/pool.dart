import 'dart:ui';

import 'package:jellyfish_friends/grid_spacing.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';

import '../boards.dart';
import '../pilot.dart';
import '../portrait_boards.dart';
import '../wide_boards.dart';
import '../zoom_boards.dart';
import 'portrait.dart' show OrientationChoice;
import 'select.dart' show Candidate, Draw;

const poolVersion = 'pool-01';
const poolSeed = 20261218;
const field = Size(378, 563);
const maxColumns = 7, maxRows = 10, minTarget = 36.0;

bool fitsTarget(double side) => side.isFinite && side >= minTarget;

List<Puzzle> exclusions() => [
  ...levels,
  for (final board in [
    ...sampleBoards,
    ...trioBoards,
    ...pilotBoards.values,
    ...wideBoards.values,
    ...portraitBoards.values,
    ...zoomBoards.values,
  ])
    parseBoard(board, 0),
];

enum Rejection { construction, columns, rows, target, solutions, duplicate }

class Screening {
  Screening(this.samePuzzle) : seen = exclusions();
  final bool Function(Puzzle, Puzzle) samePuzzle;
  final List<Puzzle> seen;
  final rejected = {for (final reason in Rejection.values) reason.name: 0};
  int comparisons = 0;

  Map<String, Object>? admit(String? source, int attempt) {
    Null reject(Rejection reason) {
      rejected[reason.name] = rejected[reason.name]! + 1;
      return null;
    }

    if (source == null) return reject(Rejection.construction);
    final choice = OrientationChoice(
      source,
      width: field.width,
      height: field.height,
    );
    final c = Candidate(choice.board, attempt);
    if (c.width > maxColumns) return reject(Rejection.columns);
    if (c.height > maxRows) return reject(Rejection.rows);
    final puzzle = c.graph.puzzle;
    final measured = OceanBoard.measurements(field, puzzle);
    if (!fitsTarget(measured['target']!)) return reject(Rejection.target);
    if (c.census.connected != 1) return reject(Rejection.solutions);
    for (final old in seen) {
      comparisons++;
      if (samePuzzle(old, puzzle)) return reject(Rejection.duplicate);
    }
    seen.add(puzzle);

    final dx = gridStep(field.width, c.width),
        dy = gridStep(field.height, c.height);
    final spans = c.graph.edges.map((e) {
      final a = puzzle.jellyfish[e.from], b = puzzle.jellyfish[e.to];
      return (a.column - b.column).abs() * dx + (a.row - b.row).abs() * dy;
    }).toList()..sort();
    return {
      ...c.report('$poolVersion-$attempt'),
      'source': source,
      'board': c.board,
      'turned': choice.turn,
      'directRatio': choice.direct,
      'rotatedRatio': choice.rotated,
      'stepX': dx,
      'stepY': dy,
      'neighborSpans': spans,
      ...measured,
    };
  }
}

// Each recipe supplies alternatives for later matching, never a play order.
// Columns, rows, jellyfish, double bridges, extra edges beyond a tree.
const recipes = [
  (4, 4, 9, 0, 0),
  (4, 5, 9, 0, 0),
  (5, 5, 13, 3, 0),
  (5, 7, 13, 3, 0),
  (5, 6, 15, 5, 1),
  (5, 8, 15, 5, 1),
  (6, 7, 18, 7, 0),
  (6, 9, 18, 7, 0),
  (6, 9, 21, 6, 2),
  (7, 10, 21, 6, 2),
];
const perRecipe = 100;

List<Map<String, Object>> generatePool(Screening screen) {
  final draw = Draw(poolSeed);
  final accepted = <Map<String, Object>>[];
  var attempt = 0;
  for (final (w, h, count, doubles, cycles) in recipes) {
    var remaining = perRecipe;
    for (var n = 0; n < 100000 && remaining > 0; n++) {
      final (x, y) = n.isEven ? (w, h) : (h, w);
      final source = draw.generate(x, y, count, doubles, cycles: cycles);
      final record = screen.admit(source, ++attempt);
      if (record == null) continue;
      accepted.add(record);
      remaining--;
    }
    if (remaining > 0) throw StateError('Insufficient candidates at $w × $h');
  }
  return accepted;
}
