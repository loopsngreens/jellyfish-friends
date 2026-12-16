import 'series_01.dart';

export 'series_01.dart' show seriesVersion;

/// Only public fields required by the study game. Both numbers start at 1.
typedef SeriesBoard = ({
  String id,
  String bay,
  int number,
  int position,
  String grid,
});

final series = List<SeriesBoard>.unmodifiable(_boards());

Iterable<SeriesBoard> _boards() sync* {
  var number = 0;
  for (final bay in seriesGrids.entries) {
    for (final (i, entry) in bay.value.entries.indexed) {
      yield (
        id: entry.key,
        bay: bay.key,
        number: ++number,
        position: i + 1,
        grid: entry.value,
      );
    }
  }
}

final seriesById = Map<String, SeriesBoard>.unmodifiable({
  for (final board in series) board.id: board,
});
