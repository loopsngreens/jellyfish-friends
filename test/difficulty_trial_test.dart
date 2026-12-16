import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';

import '../design-archive/difficulty/boards.dart';
import '../design-archive/difficulty/trial.dart';
import 'puzzle_test.dart' show samePuzzle;

void main() {
  test('Подборка и тройка содержат 27 новых задач с единственным решением', () {
    expect(sampleBoards, hasLength(24));
    expect(trioBoards, hasLength(3));
    final seen = [...levels];
    for (final encoded in [...sampleBoards, ...trioBoards]) {
      final puzzle = parseBoard(encoded, seen.length + 1);
      expect(seen.any((old) => samePuzzle(old, puzzle)), isFalse);
      seen.add(puzzle);
      expect(solutions(puzzle).take(2), hasLength(1), reason: puzzle.title);
    }
  });

  for (final trio in [true, false]) {
    testWidgets('Узкий экран, оценка и возврат к партии · $trio', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      String? state;
      Future<void> start() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          JellyfishFriends(
            home: Trial(trio: trio, saved: state, save: (s) => state = s),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      Game game() => tester.widget<OceanBoard>(find.byType(OceanBoard)).game;
      await start();
      final route = solutions(game().puzzle).first;
      for (final edge in route) {
        for (final i in [edge.from, edge.to]) {
          await tap(find.bySemanticsLabel(RegExp('^Медуза ${i + 1}\\.')));
        }
      }
      expect(game().won, isTrue);
      await tap(find.text('Оценить'));
      final beforeGuide = state;
      await tap(find.text('Как выбрать оценку?'));
      expect(find.text('1 · Сразу всё ясно'), findsOneWidget);
      await tester.ensureVisible(find.text('5 · Пришлось поломать голову'));
      await tester.pumpAndSettle();
      await tap(find.text('К оценке'));
      expect(state, beforeGuide);
      await tap(find.text('4').last);
      final afterRating = state;
      await tap(find.text('Как выбрать оценку?'));
      await tap(find.text('К оценке'));
      expect(state, afterRating);
      await tap(find.text('Дальше').last);
      expect(game().puzzle.title, 'Задача 2');
      await start();
      expect(game().puzzle.title, 'Задача 2');
      await tap(find.bySemanticsLabel('Все задачи'));
      await tap(find.text('1 ✓'));
      expect(game().won, isTrue);
      expect(find.text('Оценка 4'), findsOneWidget);
      await tap(find.bySemanticsLabel('Отменить ход'));
      expect(game().won, isFalse);
      await tap(find.text('Пропуск'));
      await tap(find.bySemanticsLabel('Все задачи'));
      await tap(find.text('Мои оценки'));
      expect(find.text('Скопировать'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

// Enumerate legal multiplicities independently of the puzzle generator.
Iterable<List<Bridge>> solutions(Puzzle p, {bool separate = false}) sync* {
  final game = Game(p);
  final edges = p.neighbors.toList();
  final path = <Bridge>[];
  Iterable<List<Bridge>> search(int k) sync* {
    if (k == edges.length) {
      if (separate
          ? !game.won && game.completeJellyfish == p.jellyfish.length
          : game.won) {
        yield [...path];
      }
      return;
    }
    final edge = edges[k];
    final start = path.length;
    for (var n = 0; n <= 2; n++) {
      if (n > 0) {
        if (game.connect(edge.from, edge.to) != BridgeResult.allowed) break;
        path.add(edge);
      }
      bool possible(int i) =>
          game.freeTentacles(i) <=
          2 * edges.skip(k + 1).where((b) => b.from == i || b.to == i).length;
      if (possible(edge.from) && possible(edge.to)) yield* search(k + 1);
    }
    while (path.length > start) {
      path.removeLast();
      game.undo();
    }
  }

  yield* search(0);
}
