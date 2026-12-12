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
    final game = Game(levels.first);
    game.connect(6, 7);
    game.connect(7, 6);
    game.remove(bridgeBetween(6, 7));
    game.reset();
    final restored = Game.restore(levels.first, game.savedActions)!;
    expect(restored.bridges, isEmpty);
    restored.undo();
    expect(restored.bridges[bridgeBetween(6, 7)], 1);
    restored.undo();
    expect(restored.bridges[bridgeBetween(6, 7)], 2);
    final strands = restored.strandsFor(bridgeBetween(6, 7));
    expect((strands.last.first, strands.last.second), (7, 6));
    restored.undo();
    expect(restored.bridges[bridgeBetween(6, 7)], 1);
  });

  test('повреждённые и недопустимые ходы не восстанавливаются', () {
    expect(
      Game.restore(levels.first, [
        ['connect', 0, 999],
      ]),
      isNull,
    );
    expect(
      Game.restore(levels.first, [
        ['reset'],
      ]),
      isNull,
    );
    expect(
      Game.restore(levels.first, [
        ['remove', 0, 1],
      ]),
      isNull,
    );
  });

  test('соседство исключает диагонали и перепрыгивание через медуз', () {
    final game = Game(levels.first);
    expect(game.connect(0, 4), BridgeResult.notNeighbors);
    expect(game.connect(0, 2), BridgeResult.notNeighbors);
    expect(game.connect(0, 0), BridgeResult.notNeighbors);
    expect(game.bridges, isEmpty);
  });

  test('связь расходует по щупальцу у каждой медузы', () {
    final game = Game(levels.first);
    expect(game.connect(0, 1), BridgeResult.allowed);
    expect(game.freeTentacles(0), 0);
    expect(game.freeTentacles(1), 2);
    expect(game.connect(0, 3), BridgeResult.noFreeTentacle);
  });

  test('пара может держаться за руки дважды', () {
    final game = Game(levels.first);
    expect(game.connect(6, 7), BridgeResult.allowed);
    expect(game.connect(7, 6), BridgeResult.allowed);
    expect(game.connect(6, 7), BridgeResult.doubleBridge);
    final pair = bridgeBetween(6, 7);
    expect(game.bridges[pair], 2);
    final strands = game.strandsFor(pair);
    expect(
      strands.map(
        (strand) =>
            (strand.first, strand.second, strand.firstFree, strand.secondFree),
      ),
      [(6, 7, 3, 5), (7, 6, 4, 2)],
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
    for (final (first, second) in const [((1, 7), (3, 4)), ((3, 4), (1, 7))]) {
      final game = Game(levels[1]);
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

  test('на поле 1 можно собрать одну компанию', () {
    final game = Game(levels[0]);
    for (final (from, to, count) in const [
      (0, 1, 1),
      (1, 2, 1),
      (1, 4, 1),
      (2, 5, 1),
      (3, 6, 1),
      (4, 7, 1),
      (5, 8, 1),
      (6, 7, 2),
      (7, 8, 2),
    ]) {
      for (var lane = 0; lane < count; lane++) {
        expect(game.connect(from, to), BridgeResult.allowed);
      }
    }
    expect(game.won, isTrue);
    game.undo();
    expect(game.won, isFalse);
  });

  test('на поле 2 можно собрать одну компанию', () {
    final game = Game(levels[1]);
    for (final (from, to, count) in const [
      (0, 1, 1),
      (0, 3, 1),
      (1, 2, 2),
      (3, 4, 2),
      (3, 9, 2),
      (4, 5, 1),
      (5, 6, 1),
      (6, 8, 2),
      (7, 8, 1),
      (7, 10, 2),
      (8, 12, 2),
      (9, 10, 1),
      (11, 12, 1),
    ]) {
      for (var lane = 0; lane < count; lane++) {
        expect(game.connect(from, to), BridgeResult.allowed);
      }
    }
    expect(game.won, isTrue);
    game.undo();
    expect(game.won, isFalse);
  });

  test('на поле 3 можно собрать одну компанию', () {
    final game = Game(levels[2]);
    for (final (from, to, count) in const [
      (0, 1, 1),
      (1, 2, 1),
      (1, 4, 2),
      (2, 8, 1),
      (3, 4, 2),
      (3, 9, 2),
      (4, 5, 1),
      (4, 10, 1),
      (5, 7, 2),
      (6, 13, 1),
      (7, 8, 2),
      (8, 15, 1),
      (10, 11, 1),
      (10, 14, 1),
      (12, 13, 1),
      (13, 14, 2),
    ]) {
      for (var lane = 0; lane < count; lane++) {
        expect(game.connect(from, to), BridgeResult.allowed);
      }
    }
    expect(game.won, isTrue);
    game.undo();
    expect(game.won, isFalse);
  });
}
