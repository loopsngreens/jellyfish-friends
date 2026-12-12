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
        final game = Game(
          Puzzle('Тест', [Jellyfish(0, 0, total), const Jellyfish(0, 1, 2)]),
        );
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
          final arms = find.byWidgetPredicate(
            (w) => w is Image && w.image == backdrop.tentacle,
          );
          return [
            for (var i = 0; i < arms.evaluate().length; i++)
              if (tester.getCenter(arms.at(i)).dy < 300)
                tester.getRect(arms.at(i)),
          ];
        }

        final initial = await render();
        expect(initial, hasLength(total));
        game.connect(1, 0);
        final single = await render();
        game.connect(0, 1);
        final pair = await render();
        for (final (count, arms) in [(1, single), (2, pair)]) {
          final free = total - count;
          expect(arms, hasLength(free));
          expect(arms.where((r) => r.right < 400), hasLength((free + 1) ~/ 2));
          expect(arms.where((r) => r.left > 400), hasLength(free ~/ 2));
          for (var i = 1; i < arms.length; i++) {
            expect(arms[i - 1].right, lessThan(arms[i].left));
          }
        }
        game.undo();
        expect(await render(), single);
        game.remove(bridgeBetween(0, 1));
        expect(await render(), initial);
      }
    });
  }
}
