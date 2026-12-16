import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/levels.dart';

import '../../../test/difficulty_trial_test.dart' show solutions;
import '../../../test/puzzle_test.dart' show samePuzzle;
import '../boards.dart';
import '../series.dart';
import 'analysis.dart';
import 'logic.dart';
import 'pool.dart' show exclusions;
import 'select.dart' show Draw;

const seed = int.fromEnvironment('HASHI_SEED', defaultValue: 16122026);
const quota = int.fromEnvironment('HASHI_COUNT', defaultValue: 2);
const budget = int.fromEnvironment('HASHI_TRIES', defaultValue: 30000);
const wanted = int.fromEnvironment('HASHI_TIER');
const size = int.fromEnvironment('HASHI_SIZE');
const probes = [
  '323./4.2./4..1/2.1.',
  '..13.2/2...../.12.12/..3.../4.54.2/...42./.15.43/..1...',
  '.2.553/..1.../.224../..11../34..31/2...2./.44.../..2..1',
  '...2/332./4..4/2.11',
  '.32./.4.2/1413/...2',
  '4..54./.2.3../.54.41/.2..1./..2232/....2./....11/3....1',
  '32../4.42/32.2/..33',
];

void certify(BoardAnalysis g, Census c, Logic logic) {
  expect(c.connected, 1, reason: g.puzzle.title);
  final wins = solutions(g.puzzle).take(2).toList();
  expect(wins, hasLength(1));
  final vector = [
    for (final edge in g.edges) wins.single.where((x) => x == edge).length,
  ];
  expect(vector, c.first);
  for (final step in logic.trace) {
    final v = vector[step['edge'] as int];
    if (v < (step['min'] as int) || v > (step['max'] as int))
      fail('Invalid inference: $step');
  }
  if (logic.solved) {
    expect(logic.lo, vector);
    if (logic.grade > 1)
      expect((Logic(g)..run(logic.grade - 1)).solved, isFalse);
  }
}

void main() {
  final study = [for (final b in series) parseBoard(b.grid, b.number)];
  final dir = Directory('build/hashi-$seed-$size-$wanted-$quota-$budget');
  test(
    'Connected multiplicity vectors, including ambiguous and impossible cases',
    () {
      for (final entry in {
        '33/33': 2,
        '22/22': 1,
        '12': 0,
        '11': 1,
        '22': 1,
      }.entries) {
        final p = parseBoard(entry.key, 1), g = BoardAnalysis(p);
        expect(g.count().connected, entry.value);
        expect(solutions(p).length, entry.value);
        if (entry.value == 1) certify(g, g.count(), Logic(g)..run());
        if (entry.value == 2) expect((Logic(g)..run()).solved, isFalse);
      }
    },
  );
  test('All 18 deductions occur on independently checked fixtures', () {
    const fixtures = {
      '222/2../21./1.2': [1, 3, 4, 5, 7],
      '222/.13/.22/21./1..': [8, 11],
      '.12/232/2.1/212/2.2': [6, 10],
      '2...1/.2.21/23123/....1': [2],
      '2.3./322./222./1.21': [15],
      '.212/1543/..22/.121': [17],
      '.23/.1./2../442/12./.1.': [9],
      '232/112/222/322/1../1.2': [16],
      '23.32/21131/3.3../..121': [14],
      '3.312/3122./...45/2.1.2/..241': [18],
      '22.2/3213/.2.2/2..3/1.23': [12],
      '222./233./1..2/2123/2232': [13],
    };
    for (final entry in fixtures.entries) {
      final g = BoardAnalysis(parseBoard(entry.key, 1));
      final logic = Logic(g)..run();
      expect(logic.solved, isTrue);
      certify(g, g.count(), logic);
      expect(logic.trace.map((s) => s['rule']), containsAll(entry.value));
    }
  });
  test('Audit both catalogs and generate a certified selection', () {
    expect(study, hasLength(250));
    expect(levels, hasLength(70));
    expect(wanted, inInclusiveRange(0, 6));
    expect(size == 0 || size >= 7 && size <= 16, isTrue);
    expect(seed, inInclusiveRange(1, 2147483646));
    expect(quota, greaterThan(0));
    expect(budget, greaterThan(0));
    final audit = <Object>[];
    for (final (name, list) in [('study', study), ('main', levels)]) {
      final counts = List.filled(7, 0);
      for (final (i, p) in list.indexed) {
        final g = BoardAnalysis(p), c = g.count();
        final logic = Logic(g)..run();
        certify(g, c, logic);
        counts[logic.grade]++;
        audit.add({'catalog': name, 'number': i + 1, ...logic.report()});
      }
      print('$name [unknown, 1..6] $counts');
    }
    final old = [
      ...exclusions(),
      ...study,
      for (final s in probes) parseBoard(s, 0),
    ];
    final draw = Draw(seed);
    final batch = <Map<String, Object>>[];
    final counts = {
      for (int i = 1; i <= 6; i++)
        if (wanted == 0 || wanted == i) i: 0,
    };
    var tried = 0, unknown = 0, ambiguous = 0;
    while (tried < budget && counts.values.any((v) => v < quota)) {
      final t = tried++;
      final n = size == 0 ? 7 + t % 10 : size;
      final w = (n <= 10 ? 3 : 4) + (t ~/ 10) % 2;
      final h = (n / w).ceil() + 1 + (t ~/ 20) % 2;
      final grid = draw.generate(
        w,
        h,
        n,
        (t + t ~/ 40) % 6,
        cycles: (t ~/ 2 + t ~/ 240) % 3,
      );
      if (grid == null) continue;
      final p = parseBoard(grid, 1), g = BoardAnalysis(p), c = g.count();
      if (c.connected != 1) {
        ambiguous++;
        continue;
      }
      final logic = Logic(g)..run();
      final grade = logic.grade;
      if (grade == 0) {
        unknown++;
        continue;
      }
      if ((counts[grade] ?? quota) >= quota) continue;
      if (old.any((x) => x.jellyfish.length == n && samePuzzle(x, p))) continue;
      certify(g, c, logic);
      old.add(p);
      counts[grade] = counts[grade]! + 1;
      batch.add({'grid': grid, 'draw': tried, ...logic.report()});
    }
    dir.createSync(recursive: true);
    File('${dir.path}/audit.json').writeAsStringSync(jsonEncode(audit));
    File('${dir.path}/analysis.json').writeAsStringSync(
      jsonEncode({'seed': seed, 'attempts': tried, 'boards': batch}),
    );
    draw.shuffle(batch);
    File('${dir.path}/blind.json').writeAsStringSync(
      jsonEncode({
        'cases': [
          for (final item in batch) {'grid': item['grid']},
        ],
      }),
    );
    print(
      'Generated $counts in $tried attempts. Nonunique $ambiguous, unresolved $unknown. ${dir.path}',
    );
    expect(
      counts.values,
      everyElement(quota),
      reason: 'Partial selection only. Increase HASHI_TRIES or change seed.',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
