import 'package:material_ui/material_ui.dart';

import 'depth_boards.dart';
import 'crab_boards.dart';
import 'garden_boards.dart';
import 'garden_star.dart';
import 'levels.dart';
import 'path_marker.dart';
import 'puzzle.dart';

final depthLevels = List<Puzzle>.unmodifiable([
  for (final (index, rows) in depthBoards.indexed) _parse(index, rows),
  for (final (index, rows) in crabBoards.indexed)
    _parse(depthBoards.length + index, rows),
  for (final (index, rows) in gardenBoards.indexed)
    _parse(gardenStart + index, rows),
]);

final gardenStart = depthBoards.length + crabBoards.length;
LevelPack depthPack(int index) => index < depthBoards.length
    ? LevelPack.sandyCove
    : index < gardenStart
    ? LevelPack.seaGlass
    : LevelPack.coralGarden;

Puzzle _parse(int index, List<String> rows) {
  final fish = <Jellyfish>[];
  final features = <Cell, Feature>{};
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      final code = row[x];
      if (code == '.') continue;
      final star = 'STUV'.indexOf(code);
      if (star >= 0) {
        features[(x, y)] = Feature.star;
        fish.add(Jellyfish(x, y, 2 * (star + 1)));
        continue;
      }
      final value = int.tryParse(code);
      if (value == null) {
        features[(x, y)] = Feature.values.singleWhere((f) => f.code == code);
      }
      // A shell has no fixed clue. Four neighbours allow at most eight lines.
      if (code == 'H') {
        fish.add(Jellyfish(x, y, 4));
      } else if (code == 'C') {
        fish.add(Jellyfish(x, y, 3));
      } else if (value != null || code == '?') {
        fish.add(Jellyfish(x, y, value ?? 8));
      }
    }
  }
  return Puzzle(
    'Уровень ${index + 1}',
    fish,
    features: Map.unmodifiable(features),
    columnCount: rows.first.length,
    rowCount: rows.length,
  );
}

Future<void> showDepthRules(BuildContext context, {Puzzle? puzzle}) async {
  final items = puzzle == null
      ? Feature.values
      : {
          if (puzzle.stars.isNotEmpty) Feature.star,
          if (puzzle.seahorses.isNotEmpty) Feature.seahorse,
          if (puzzle.crabs.isNotEmpty) Feature.crab,
          ...puzzle.features.values,
        };
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(puzzle?.title ?? 'Неизведанные глубины'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item == Feature.star)
                        SizedBox.square(
                          dimension: 46,
                          child: GardenStar(
                            goal: puzzle?.stars.values.firstOrNull ?? 3,
                            friends: 0,
                          ),
                        )
                      else if (pathFeatures.contains(item))
                        SizedBox.square(dimension: 46, child: PathMarker(item))
                      else
                        Image.asset(
                          puzzle?.stars.isNotEmpty == true &&
                                  (item == Feature.crab ||
                                      item == Feature.seahorse)
                              ? item.gardenAsset
                              : item.asset,
                          width: 46,
                          height: 46,
                        ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(item.rule),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const Text(
                'Собери всех в одну компанию. Число показывает, сколько линий нужно медузе. Нажми на двух ближайших соседей в одном ряду или столбце. Повтори для двойной связи. Нажми на связь, чтобы снять линию. Пересечения возможны только в водовороте.',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Понятно'),
        ),
      ],
    ),
  );
}
