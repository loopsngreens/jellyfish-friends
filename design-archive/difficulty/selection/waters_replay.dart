import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfish_friends/levels.dart';
import 'package:jellyfish_friends/puzzle.dart';

void main() {
  test(
    'All five shelves match certified layouts, play through and restore',
    () {
      final rows = jsonDecode(
        File('../waters-check/analysis.json').readAsStringSync(),
      ) as List;
      expect(levels.length, 250);
      expect(rows.length, 250);
      for (final (i, p) in levels.indexed) {
        final b = rows[i], pack = LevelPack.forLevel(i);
        expect(pack.index, i ~/ 50);
        expect(File(pack.backgroundAsset(i)).existsSync(), true);
        for (final wide in [false, true]) {
          expect(File(pack.startAsset(wide: wide)).existsSync(), true);
        }
        for (final state in LevelProgress.values) {
          expect(File(pack.shellAsset(state)).existsSync(), true);
        }
        final lines = (b['grid'] as String).split('/');
        expect(
          [for (final j in p.jellyfish) (j.column, j.row, j.tentacles)],
          [
            for (final (y, line) in lines.indexed)
              for (var x = 0; x < line.length; x++)
                if (line[x] != '.') (x, y, int.parse(line[x])),
          ],
        );
        final game = Game(p);
        final pairs = b['pairs'] as List;
        final vector = List.filled(pairs.length, 0);
        for (final step in b['trace']) {
          vector[step['edge']] = step['min'];
        }
        for (final (k, count) in vector.indexed) {
          for (int n = 0; n < count; n++) {
            expect(
              game.connect(pairs[k][0], pairs[k][1]),
              BridgeResult.allowed,
            );
          }
        }
        expect(game.won, true, reason: p.title);
        expect(Game.restore(p, game.savedActions)?.won, true);
        game.undo();
        expect(game.won, false);
      }
    },
  );
}
