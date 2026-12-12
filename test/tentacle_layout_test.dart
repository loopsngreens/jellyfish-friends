import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/ocean_board.dart';
import 'package:jellyfish_friends/puzzle.dart';

void main() {
  for (final backdrop in OceanBackdrop.values) {
    testWidgets('Зазор для связей вниз и отмена, ${backdrop.name}', (
      tester,
    ) async {
      for (var total = 2; total <= 8; total++) {
        var game = Game(
          Puzzle('Тест', [
            Jellyfish(0, 0, total),
            const Jellyfish(0, 1, 2),
            const Jellyfish(1, 0, 2),
          ]),
        );
        final target = find.byKey(ValueKey((game.puzzle, 0)));
        Future<List<Rect>> render() async {
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: OceanBoard(
                  game: game,
                  backdrop: backdrop,
                  selected: null,
                  onJellyfish: (_) {},
                  onBridge: (_) {},
                  onBackground: () {},
                ),
              ),
            ),
          );
          await tester.pump();
          final arms = find.descendant(
            of: target,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Image &&
                  w.image ==
                      (total >= 5
                          ? backdrop.compactTentacle
                          : backdrop.tentacle),
            ),
          );
          return [
            for (var i = 0; i < arms.evaluate().length; i++)
              tester.getRect(arms.at(i)),
          ];
        }

        final initial = await render();
        final center = tester.getCenter(target).dx;
        expect(initial, hasLength(total));
        game.connect(1, 0);
        final single = await render();
        game.connect(0, 1);
        final pair = await render();
        for (final (count, arms) in [(1, single), (2, pair)]) {
          final free = total - count;
          expect(arms, hasLength(free));
          expect(
            arms.where((r) => r.right < center),
            hasLength((free + 1) ~/ 2),
          );
          expect(arms.where((r) => r.left > center), hasLength(free ~/ 2));
          for (var i = 1; i < arms.length; i++) {
            expect(arms[i - 1].right, lessThan(arms[i].left));
          }
        }
        if (total == 5) {
          game.connect(0, 2);
          game.connect(2, 0);
          game = Game.restore(game.puzzle, game.savedActions)!;
          expect(await render(), hasLength(1));
          game.undo();
          game.undo();
          expect(await render(), pair);
        }
        game.undo();
        expect(await render(), single);
        game.remove(bridgeBetween(0, 1));
        expect(await render(), initial);
      }
    });
  }
}
