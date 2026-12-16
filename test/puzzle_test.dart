import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/puzzle.dart';

void main() {
  test('победа сохраняется при сбросе и восстановлении переигровки', () {
    final puzzle = Puzzle('Пара', [
      const Jellyfish(0, 0, 2),
      const Jellyfish(0, 1, 2),
    ]);
    final game = Game(puzzle);
    expect(LevelProgress.of(game), LevelProgress.closed);
    game.connect(0, 1);
    expect(LevelProgress.of(game), LevelProgress.ajar);
    game.connect(0, 1);
    expect(game.won, isTrue);
    expect(LevelProgress.of(game), LevelProgress.open);

    game.reset();
    final empty = Game.restore(puzzle, game.savedActions)!;
    expect(empty.bridges, isEmpty);
    expect(empty.won, isFalse);
    expect(LevelProgress.of(empty), LevelProgress.open);

    empty.connect(0, 1);
    final replay = Game.restore(puzzle, empty.savedActions)!;
    expect(replay.bridgeCount, 1);
    expect(replay.won, isFalse);
    expect(LevelProgress.of(replay), LevelProgress.open);
    replay.undo();
    expect(replay.bridges, isEmpty);
    expect(LevelProgress.of(replay), LevelProgress.open);
    replay.undo();
    expect(replay.won, isTrue);
  });

  test('восстановление сохраняет историю удаления и сброса', () {
    final game = Game(levels[49]);
    game.connect(1, 2);
    game.connect(2, 1);
    game.remove(bridgeBetween(1, 2));
    game.reset();
    final restored = Game.restore(levels[49], game.savedActions)!;
    expect(restored.bridges, isEmpty);
    restored.undo();
    expect(restored.bridges[bridgeBetween(1, 2)], 1);
    restored.undo();
    expect(restored.bridges[bridgeBetween(1, 2)], 2);
    final strands = restored.strandsFor(bridgeBetween(1, 2));
    expect((strands.last.first, strands.last.second), (2, 1));
    restored.undo();
    expect(restored.bridges[bridgeBetween(1, 2)], 1);
  });

  test('повреждённые и недопустимые ходы не восстанавливаются', () {
    expect(
      Game.restore(levels[49], [
        ['connect', 0, 999],
      ]),
      isNull,
    );
    expect(
      Game.restore(levels[49], [
        ['reset'],
      ]),
      isNull,
    );
    expect(
      Game.restore(levels[49], [
        ['remove', 0, 1],
      ]),
      isNull,
    );
  });

  test('соседство исключает диагонали и перепрыгивание через медуз', () {
    final game = Game(levels[49]);
    expect(game.connect(0, 4), BridgeResult.notNeighbors);
    expect(game.connect(0, 2), BridgeResult.notNeighbors);
    expect(game.connect(0, 0), BridgeResult.notNeighbors);
    expect(game.bridges, isEmpty);
  });

  test('связь расходует по щупальцу у каждой медузы', () {
    final game = Game(levels[49]);
    expect(game.connect(0, 1), BridgeResult.allowed);
    expect(game.freeTentacles(0), 0);
    expect(game.freeTentacles(1), 2);
    expect(game.connect(0, 6), BridgeResult.noFreeTentacle);
  });

  test('пара может держаться за руки дважды', () {
    final game = Game(levels[49]);
    expect(game.connect(1, 2), BridgeResult.allowed);
    expect(game.connect(2, 1), BridgeResult.allowed);
    expect(game.connect(1, 2), BridgeResult.doubleBridge);
    final pair = bridgeBetween(1, 2);
    expect(game.bridges[pair], 2);
    final strands = game.strandsFor(pair);
    expect(
      strands.map(
        (strand) =>
            (strand.first, strand.second, strand.firstFree, strand.secondFree),
      ),
      [(1, 2, 3, 5), (2, 1, 4, 2)],
    );
    expect(game.lastConnection, same(strands.last));
    game.remove(pair);
    expect(game.bridges[pair], 1);
    expect(game.strandsFor(pair).single, same(strands.first));
    expect(game.lastConnection, isNull);
    expect(game.lastBridgeChange, (
      strand: strands.last,
      added: false,
      fromUndo: false,
    ));
    game.undo();
    expect(game.bridges[pair], 2);
    expect(game.strandsFor(pair), same(strands));
    expect(game.lastConnection, isNull);
    expect(game.lastBridgeChange, (
      strand: strands.last,
      added: true,
      fromUndo: true,
    ));
    game.reset();
    expect(game.bridges, isEmpty);
    game.undo();
    expect(game.bridges[pair], 2);
    expect(game.strandsFor(pair), same(strands));
    expect(game.lastBridgeChange, isNull);
    game.undo();
    expect(game.strandsFor(pair), [strands.first]);
    expect(game.lastBridgeChange, (
      strand: strands.last,
      added: false,
      fromUndo: true,
    ));
  });

  test('пересечение блокируется в любом порядке', () {
    for (final (first, second) in const [((0, 6), (3, 4)), ((3, 4), (0, 6))]) {
      final game = Game(levels[41]);
      expect(game.connect(first.$1, first.$2), BridgeResult.allowed);
      expect(game.connect(second.$1, second.$2), BridgeResult.crossesBridge);
      expect(game.bridgeCount, 1);
    }
  });

  test('две замкнутые компании не считаются победой', () {
    final puzzle = Puzzle('Проверка связности', const [
      Jellyfish(0, 0, 1),
      Jellyfish(2, 0, 1),
      Jellyfish(0, 2, 1),
      Jellyfish(2, 2, 1),
    ]);
    final game = Game(puzzle);
    game.connect(0, 1);
    game.connect(2, 3);
    expect(game.completeJellyfish, 4);
    expect(game.won, isFalse);
  });

  test('изгиб цепочки не создаёт новый уровень', () {
    for (final length in [3, 4]) {
      final straight = Puzzle('Прямая', [
        for (var i = 0; i < length; i++)
          Jellyfish(i, 0, i == 0 || i == length - 1 ? 1 : 2),
      ]);
      final bent = Puzzle('С поворотом', [
        const Jellyfish(0, 0, 1),
        for (var i = 1; i < length; i++)
          Jellyfish(1, i - 1, i == length - 1 ? 1 : 2),
      ]);
      expect(samePuzzle(straight, bent), isTrue);
    }
  });

  test('во всех бухтах нет повторов даже при перестановке медуз', () {
    for (final (i, puzzle) in levels.indexed) {
      for (final other in levels.skip(i + 1)) {
        expect(
          samePuzzle(puzzle, other),
          isFalse,
          reason: '${puzzle.title} и ${other.title} совпадают',
        );
      }
    }
  });

  test('первая бухта растёт маленькими шагами без повторов и угадывания', () {
    expect(LevelPack.sandyCove.endLevel, 50);
    expect(LevelPack.seaGlass.endLevel, 60);
    expect(LevelPack.coralGarden.endLevel, 70);

    var size = 5;
    var moves = 4;
    for (final (i, puzzle) in levels.take(50).indexed) {
      final number = i + 1;
      final fish = puzzle.jellyfish;
      if (number <= 3) expect(fish.length, [5, 5, 6][i]);
      expect(
        fish.length,
        inInclusiveRange(size, size + 1),
        reason: puzzle.title,
      );
      size = fish.length;
      final alternatives = puzzle.neighbors.length - (size - 1);
      expect(alternatives, switch (number) {
        <= 15 => 0,
        <= 33 => 1,
        <= 45 => 2,
        _ => 3,
      }, reason: puzzle.title);
      final canCross = puzzle.neighbors.any(
        (a) => puzzle.neighbors.any((b) => puzzle.crosses(a, b)),
      );
      expect(canCross, number >= 42 && number <= 45, reason: puzzle.title);
      final game = solveByCounting(puzzle);
      expect(
        game.bridgeCount,
        inInclusiveRange(moves, moves + 1),
        reason: puzzle.title,
      );
      moves = game.bridgeCount;
      expect(game.bridges.containsValue(2), number >= 4, reason: puzzle.title);
      game.undo();
      expect(game.won, isFalse);
    }
    expect((size, moves), (9, 11));
  });
}

// Find a one-to-one match preserving clues and adjacency, irrespective of
// coordinates, orientation, or the order in which the board was encoded.
bool samePuzzle(Puzzle a, Puzzle b) {
  final n = a.jellyfish.length;
  if (n != b.jellyfish.length || a.neighbors.length != b.neighbors.length) {
    return false;
  }
  List<Set<int>> adjacency(Puzzle puzzle) {
    final result = List.generate(n, (_) => <int>{});
    for (final (:from, :to) in puzzle.neighbors) {
      result[from].add(to);
      result[to].add(from);
    }
    return result;
  }

  final left = adjacency(a);
  final right = adjacency(b);
  final options = [
    for (var i = 0; i < n; i++)
      [
        for (var j = 0; j < n; j++)
          if (a.jellyfish[i].tentacles == b.jellyfish[j].tentacles &&
              left[i].length == right[j].length)
            j,
      ],
  ];
  final order = List.generate(n, (i) => i)
    ..sort((i, j) => options[i].length.compareTo(options[j].length));
  final matched = <int, int>{};
  bool matchNext() {
    if (matched.length == n) return true;
    final i = order[matched.length];
    for (final j in options[i]) {
      if (matched.containsValue(j)) continue;
      if (matched.entries.any(
        (pair) => left[i].contains(pair.key) != right[j].contains(pair.value),
      ))
        continue;
      matched[i] = j;
      if (matchNext()) return true;
      matched.remove(i);
    }
    return false;
  }

  return matchNext();
}

// Add only connections that must be present even if all the other
// neighbors take as many strands as they can. No search or trial moves.
Game solveByCounting(Puzzle puzzle) {
  final game = Game(puzzle);
  while (!game.won) {
    final before = game.bridgeCount;
    for (var i = 0; i < puzzle.jellyfish.length; i++) {
      final capacity = <Bridge, int>{};
      for (final edge in puzzle.neighbors) {
        final (:from, :to) = edge;
        if (i != from && i != to) continue;
        if (game.canConnect(from, to) != BridgeResult.allowed) continue;
        capacity[edge] = min(
          2 - (game.bridges[edge] ?? 0),
          min(game.freeTentacles(from), game.freeTentacles(to)),
        );
      }
      final spare =
          capacity.values.fold(0, (a, b) => a + b) - game.freeTentacles(i);
      expect(spare, greaterThanOrEqualTo(0), reason: puzzle.title);
      for (final entry in capacity.entries) {
        for (var n = spare; n < entry.value; n++) {
          expect(
            game.connect(entry.key.from, entry.key.to),
            BridgeResult.allowed,
            reason: puzzle.title,
          );
        }
      }
    }
    expect(game.bridgeCount, greaterThan(before), reason: puzzle.title);
  }
  return game;
}
