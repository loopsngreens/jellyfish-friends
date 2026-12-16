import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

import '../boards.dart';
import 'analysis.dart';

const version = 'pilot-01';
const seed = 20261214;

// Park–Miller and Fisher–Yates, stable across Dart SDK versions on the VM.
class Draw {
  Draw(this.state);
  int state;
  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      state = state * 48271 % 2147483647;
      final j = state % (i + 1);
      final temp = items[i];
      items[i] = items[j];
      items[j] = temp;
    }
  }

  // Start with a non-crossing spanning tree and derive clues from the
  // selected strands. A failed greedy construction just consumes a draw.
  String? generate(
    int width,
    int height,
    int count,
    int doubles, {
    int cycles = 0,
  }) {
    final cells = List.generate(width * height, (i) => i);
    shuffle(cells);
    final used = cells.take(count).toList()..sort();
    final fish = [for (final i in used) Jellyfish(i % width, i ~/ width, 1)];
    if (fish.map((j) => j.column).toSet().length != width ||
        fish.map((j) => j.row).toSet().length != height)
      return null;
    final puzzle = Puzzle('', fish, columnCount: width, rowCount: height);
    final options = puzzle.neighbors.toList();
    shuffle(options);
    final tree = <Bridge>[];
    final group = List.generate(count, (i) => i);
    for (final edge in options) {
      final a = group[edge.from], b = group[edge.to];
      if (a == b || tree.any((e) => puzzle.crosses(edge, e))) continue;
      tree.add(edge);
      for (var i = 0; i < count; i++) {
        if (group[i] == b) group[i] = a;
      }
    }
    if (tree.length != count - 1) return null;
    // Keep the original random stream for all four pilot catalogs.
    if (cycles > 0) {
      for (final edge in options) {
        if (tree.contains(edge) || tree.any((e) => puzzle.crosses(edge, e)))
          continue;
        tree.add(edge);
        if (tree.length == count - 1 + cycles) break;
      }
      if (tree.length != count - 1 + cycles) return null;
    }
    shuffle(tree);
    final clues = List.filled(count, 0);
    for (final edge in [...tree, ...tree.take(doubles)]) {
      clues[edge.from]++;
      clues[edge.to]++;
    }
    final grid = List.generate(height, (_) => List.filled(width, '.'));
    for (final (i, j) in fish.indexed) {
      grid[j.row][j.column] = clues[i].toString();
    }
    return grid.map((row) => row.join()).join('/');
  }
}

int total(Iterable<int> values) => values.fold(0, (a, b) => a + b);

class Candidate {
  Candidate(this.board, this.attempt);
  final String board;
  final int attempt;
  late final graph = BoardAnalysis(parseBoard(board, 0));
  late final census = graph.count();
  late final numbers = graph.waves(crossings: false);
  late final basic = graph.waves();
  late final extended = graph.waves(connectivity: true);
  late final distribution = ([...graph.clues]..sort()).join();
  late final width = board.split('/').first.length;
  late final height = board.split('/').length;
  late final crossings = total(graph.conflicts.map((e) => e.length)) ~/ 2;

  late final unitGaps = graph.edges.where((e) {
    final a = graph.puzzle.jellyfish[e.from], b = graph.puzzle.jellyfish[e.to];
    return (a.column - b.column).abs() + (a.row - b.row).abs() == 1;
  }).length;

  Map<String, Object> report(String id, [String? pair]) {
    final fish = graph.puzzle.jellyfish;
    final gaps = [
      for (final (i, a) in fish.indexed)
        for (final b in fish.skip(i + 1))
          sqrt(pow(a.column - b.column, 2) + pow(a.row - b.row, 2)),
    ];
    return {
      'id': id,
      if (pair != null) 'pair': pair,
      'attempt': attempt,
      'clues': distribution,
      'jellies': fish.length,
      'lines': graph.lines,
      'doubles': census.first!.where((n) => n == 2).length,
      'columns': width,
      'rows': height,
      'density': fish.length / (width * height),
      'minGridGap': gaps.reduce(min),
      'unitGaps': unitGaps,
      'neighbors': graph.edges.length,
      'crossings': crossings,
      'connected': census.connected,
      'separate': census.separate,
      'rejectedPrefixes': census.rejected,
      'numbers': numbers,
      'basic': basic,
      'extended': extended,
    };
  }
}

// Use the first exact match, with no manual choice after generation.
List<Candidate> selectPair(Draw draw, {required bool logic}) {
  final pools = [<String, Candidate>{}, <String, Candidate>{}];
  for (var attempt = 1; attempt <= 50000; attempt++) {
    final board = logic
        ? draw.generate(5, 5, 13, 7)
        : draw.generate(attempt.isOdd ? 5 : 7, 5, 13, 0);
    if (board == null) continue;
    final c = Candidate(board, attempt);
    if (c.census.connected != 1) continue;
    final int side;
    final String key;
    if (logic) {
      if (c.census.separate > 1 ||
          total(c.extended) != c.graph.lines ||
          total(c.basic) < 8 ||
          total(c.numbers) != total(c.basic))
        continue;
      side = c.census.separate;
      if ((total(c.basic) == c.graph.lines) != (side == 0)) continue;
      key =
          '${c.distribution}:${c.crossings}:${c.basic.first}:${c.extended}:${c.unitGaps}';
    } else {
      if (c.census.separate != 0 ||
          total(c.numbers) != c.graph.lines ||
          c.crossings != 0)
        continue;
      side = c.width == 5 ? 0 : 1;
      key = '${c.distribution}:${c.basic}:${c.extended}';
    }
    final sibling = pools[1 - side][key];
    if (sibling != null) return side == 0 ? [c, sibling] : [sibling, c];
    pools[side].putIfAbsent(key, () => c);
  }
  throw StateError(
    'No match for logic=$logic ${pools[0].length} ${pools[1].length}',
  );
}

({String catalog, String audit}) selectPilot() {
  final draw = Draw(seed);
  final logic = selectPair(draw, logic: true);
  final spacing = selectPair(draw, logic: false);
  draw.shuffle(logic);
  draw.shuffle(spacing);
  final order = [spacing.first, logic.first, spacing.last, logic.last];
  final catalog = StringBuffer()
    ..writeln(
      "// Generated by selection/select.dart. Keep published IDs stable.",
    )
    ..writeln("const pilotVersion = '$version';")
    ..writeln('const pilotBoards = <String, String>{');
  final reports = <Map<String, Object>>[];
  for (final (index, c) in order.indexed) {
    final id = '$version-${index + 1}';
    catalog.writeln("  '$id': '${c.board}',");
    reports.add(c.report(id, logic.contains(c) ? 'logic' : 'spacing'));
  }
  catalog.writeln('};');
  final audit = const JsonEncoder.withIndent('  ').convert({
    'catalog': version,
    'generator': 1,
    'seed': seed,
    'boards': reports,
  });
  return (catalog: catalog.toString(), audit: '$audit\n');
}

void main() {
  final result = selectPilot();
  final out = Directory('build/$version')..createSync(recursive: true);
  File('${out.path}/pilot.dart').writeAsStringSync(result.catalog);
  File('${out.path}/audit.json').writeAsStringSync(result.audit);
}
