import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/depths.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/puzzle.dart';

import 'puzzle_test.dart' show samePuzzle;

// Traverse moves using the production rules, independently of the JS generator.
List<List<List<Object>>> solutions(Puzzle puzzle, {int limit = 2}) {
  final game = Game(puzzle);
  final edges = puzzle.neighbors.toList();
  final result = <List<List<Object>>>[];
  final remaining = List.filled(puzzle.jellyfish.length, 0);
  for (final e in edges) {
    remaining[e.from] += 2;
    remaining[e.to] += 2;
  }
  void visit(int i) {
    if (result.length >= limit) return;
    if (i == edges.length) {
      if (game.won) result.add(game.savedActions);
      return;
    }
    final (:from, :to) = edges[i];
    remaining[from] -= 2;
    remaining[to] -= 2;
    bool viable(int v) =>
        v == puzzle.hidden ||
        puzzle.seahorses.contains(v) ||
        puzzle.stars.containsKey(v) ||
        game.freeTentacles(v) <= remaining[v];
    int added = 0;
    while (true) {
      if (viable(from) && viable(to)) visit(i + 1);
      if (added == 2 || game.connect(from, to) != BridgeResult.allowed) break;
      added++;
    }
    for (var j = 0; j < added; j++) game.undo();
    remaining[from] += 2;
    remaining[to] += 2;
  }

  visit(0);
  return result;
}

void main() {
  test(
    'скриншоты пробы Сада — одна и две линии к коньку различают решения',
    () {
      final p = Puzzle(
        'Проба',
        [
          for (final (i, n) in [2, 3, 1, 3, 6, 4, 1, 2, 2].indexed)
            Jellyfish(i % 3, i ~/ 3, n),
        ],
        features: const {
          (0, 1): Feature.crab,
          (1, 1): Feature.star,
          (2, 1): Feature.seahorse,
        },
      );
      final answers = solutions(p, limit: 5);
      expect(answers, hasLength(4));
      final line = bridgeBetween(4, 5);
      final variants = answers.map((a) => Game.restore(p, a)!.bridges).toList();
      expect(variants.where((m) => m[line] == 1), hasLength(2));
      expect(variants.where((m) => m[line] == 2), hasLength(2));
      for (final m in variants.where((m) => m[line] == 1)) {
        expect(variants, contains(equals({...m, line: 2})));
      }
    },
  );
  test('в Саду представлены все четыре цели', () {
    expect(depthLevels.skip(100).map((p) => p.stars.values.single).toSet(), {
      1,
      2,
      3,
      4,
    });
  });
  test('обычные поля тоже имеют одну полную расстановку', () {
    for (final p in levels) {
      expect(solutions(p), hasLength(1), reason: p.title);
    }
  });
  test('конёк допускает двойные связи, но только по одной паре на ось', () {
    final g = Game(
      Puzzle(
        'Угол',
        const [
          Jellyfish(1, 1, 4),
          Jellyfish(0, 1, 2),
          Jellyfish(1, 0, 2),
          Jellyfish(2, 1, 2),
        ],
        features: const {(1, 1): Feature.seahorse},
      ),
    );
    expect(g.connect(0, 1), BridgeResult.allowed);
    expect(g.canConnect(3, 0), BridgeResult.sameAxis);
    expect(g.connect(2, 0), BridgeResult.allowed);
    expect(g.emotions[0], JellyEmotion.joyful);
    expect(g.connect(0, 2), BridgeResult.allowed);
    expect(g.connect(1, 0), BridgeResult.allowed);
    expect(g.friendCount(0), 2);
    g.undo();
    expect(g.canConnect(3, 0), BridgeResult.sameAxis);
  });
  test('одинарные связи крабика нельзя дополнить третьим другом', () {
    final game = Game(
      Puzzle(
        'Крабик',
        const [
          Jellyfish(1, 1, 3),
          Jellyfish(0, 1, 2),
          Jellyfish(1, 0, 2),
          Jellyfish(2, 1, 2),
        ],
        features: const {(1, 1): Feature.crab},
      ),
    );
    expect(game.connect(0, 1), BridgeResult.allowed);
    expect(game.connect(2, 0), BridgeResult.allowed);
    expect(game.canConnect(3, 0), BridgeResult.thirdFriend);
    expect(game.connect(1, 0), BridgeResult.allowed);
  });

  test('подсказки сокращают выбор связей у крабика', () {
    int helpful = 0, essential = 0;
    for (final p in depthLevels.skip(50).take(50)) {
      for (final entry in p.paths.entries) {
        final f = p.features[entry.key]!;
        if (f == Feature.whirlpool) continue;
        final marked = entry.value.single;
        final i = p.crabs.firstWhere((v) => v == marked.from || v == marked.to);
        final edges = p.neighbors.where((e) => e.from == i || e.to == i);
        int before = 0, after = 0;
        for (final d in edges) {
          if (p.jellyfish[d.from + d.to - i].tentacles < 2) continue;
          for (final s in edges) {
            if (s == d) continue;
            before++;
            if (switch (f) {
              Feature.pearl => d == marked,
              Feature.algae => d != marked,
              Feature.coral => d != marked && s != marked,
              Feature.bubble => s == marked || d == marked,
              _ => throw StateError(p.title),
            })
              after++;
          }
        }
        expect(after, inInclusiveRange(1, before - 1), reason: p.title);
        helpful++;
        final without = Puzzle(
          p.title,
          p.jellyfish,
          features: Map.of(p.features)..remove(entry.key),
        );
        if (solutions(without).length > 1) essential++;
      }
    }
    expect(helpful, 42);
    expect(essential, 35);
  });

  test('150 уникальных полей и один связный ответ на каждое', () {
    expect(depthLevels, hasLength(150));
    final previous = [...levels];
    expect(
      Feature.values.map(
        (k) => depthLevels.indexWhere((p) => p.features.containsValue(k)) + 1,
      ),
      [1, 7, 14, 21, 29, 37, 51, 51, 101],
    );
    for (final p in depthLevels) {
      for (final other in previous) {
        expect(
          samePuzzle(p, other),
          isFalse,
          reason: '${p.title} / ${other.title}',
        );
      }
      previous.add(p);
      // The board only draws occupied axes.
      for (final (x, y) in p.features.keys) {
        expect(p.jellyfish.any((j) => j.column == x), isTrue);
        expect(p.jellyfish.any((j) => j.row == y), isTrue);
      }
      final answers = solutions(p);
      expect(answers, hasLength(1), reason: p.title);
      final g = Game.restore(p, answers.single)!;
      expect(g.won, isTrue);
      if (depthLevels.indexOf(p) >= 100) {
        expect(depthPack(depthLevels.indexOf(p)), LevelPack.coralGarden);
        final star = p.stars.keys.single;
        expect(g.friendCount(star), p.stars[star], reason: p.title);
      }
      if (depthLevels.indexOf(p) >= 50) {
        expect(p.crabs, hasLength(1));
        expect(p.paths, isNotEmpty);
        final horse = p.seahorses.single;
        expect(g.friendCount(horse), 2);
        expect(
          g.bridges.keys
              .where((e) => e.from == horse || e.to == horse)
              .map(p.horizontal)
              .toSet(),
          {true, false},
        );
        for (final i in p.crabs) {
          expect(g.friendCount(i), 2);
          expect(g.freeTentacles(i), 0);
        }
      }
      for (final entry in p.paths.entries) {
        final values = entry.value.map((e) => g.bridges[e] ?? 0).toList();
        if (p.features[entry.key] == Feature.whirlpool)
          expect(values.where((v) => v > 0), hasLength(2));
        if (p.features[entry.key] == Feature.coral)
          expect(values, everyElement(0));
        if (p.features[entry.key] == Feature.algae)
          expect(values, everyElement(lessThan(2)));
        if (p.features[entry.key] == Feature.pearl) expect(values, contains(2));
        if (p.features[entry.key] == Feature.bubble)
          expect(values.any((v) => v > 0), isTrue);
      }
      g.reset();
      expect(g.won, isFalse);
      expect(g.hasWon, isTrue);
      g.undo();
      expect(g.won, isTrue);
    }
  });
}
