import 'ocean_board.dart';
import 'puzzle.dart';

enum LevelPack {
  sandyCove(
    'Песчаная бухта',
    OceanBackdrop.sunnyCove,
    'pearl-bubble',
    _sandyCoveBoards,
    'sandy-cove',
    [2, 3, 1, 4, 5],
  ),
  seaGlass(
    'Стеклянное мелководье',
    OceanBackdrop.seaGlass,
    'moon-pearl',
    _seaGlassBoards,
    'sea-glass',
    [5, 3, 2, 1, 4],
  ),
  coralGarden(
    'Коралловый сад',
    OceanBackdrop.coralGarden,
    'first-bud',
    _coralGardenBoards,
    'coral-garden',
    [1, 2, 4, 3, 5],
  );

  const LevelPack(
    this.title,
    this.backdrop,
    this._startArtwork,
    this._boards,
    this._backgroundPrefix,
    this._backgroundOrder,
  );

  final String title;
  final OceanBackdrop backdrop;
  final String _startArtwork;
  final List<List<String>> _boards;
  final String _backgroundPrefix;
  final List<int> _backgroundOrder;

  int get firstLevel =>
      values.take(index).fold(0, (sum, pack) => sum + pack._boards.length);
  int get endLevel => firstLevel + _boards.length;

  String backgroundAsset(int level) {
    final offset = level - firstLevel;
    final number = _backgroundOrder[offset % _backgroundOrder.length];
    return 'assets/design/pack-backgrounds/$_backgroundPrefix-0$number.webp';
  }

  String startAsset({required bool wide}) =>
      'assets/backgrounds/start-$_startArtwork${wide ? '-wide' : ''}.webp';

  String shellAsset(LevelProgress progress) =>
      'assets/level_picker/$name-${progress.name}.webp';

  static LevelPack forLevel(int level) =>
      values.firstWhere(
        (pack) => level >= pack.firstLevel && level < pack.endLevel,
      );
}

enum LevelProgress {
  closed('Не начат'),
  ajar('Начат'),
  open('Пройден');

  const LevelProgress(this.label);

  final String label;

  static LevelProgress of(Game game) {
    if (game.hasWon) return open;
    return game.canUndo ? ajar : closed;
  }
}

final levels = List<Puzzle>.unmodifiable([
  for (final (index, board) in LevelPack.values.expand((p) => p._boards).indexed)
    Puzzle('Уровень ${index + 1}', [
      for (final (row, line) in board.indexed)
        for (var column = 0; column < line.length; column++)
          if (line[column] != '.')
            Jellyfish(column, row, int.parse(line[column])),
    ]),
]);

const _sandyCoveBoards = [
  ['1..3..2', '.......', '1..2..2', '.......', '.......', '3..5..3'], // 1
  ['2.3..2.', '.......', '5..3.23', '..3...5', '.......', '3.3..13'], // 2
  ['.1.4..2', '4..6.3.', '.1...44', '2..3.1.', '.......', '14.3..1'], // 3
  ['3.3.51.', '....3..', '.......', '.......', '.1..4.3', '3.....2'], // 4
  ['.2...3.', '.......', '33.124.', '.......', '.......', '3..2..1'], // 5
  ['.......', '.24.52.', '.4.14..', '.44....', '.......', '1...3..'], // 6
  ['.....2.', '.341.4.', '1......', '..23.4.', '2......', '22.....'], // 7
  ['243.42.', '.....31', '..2....', '.......', '353.3..', '.....1.'], // 8
  ['3.4....', '.1324.3', '.......', '2.....3', '.12.2.2', '.......'], // 9
  ['...3.53', '.....2.', '.2.43..', '...2.1.', '.1..3..', '...24.3'], // 10
];

const _seaGlassBoards = [
  ['..12..1', '...31..', '......3', '.......', '...4..4', '..142..'], // 11
  ['2..2...', '...31..', '...4.4.', '4..4...', '2..2.3.', '1......'], // 12
  ['2...3.1', '.......', '.......', '..1.5.4', '2....3.', '..1.242'], // 13
  ['24.....', '....2.2', '14....2', '.3..3..', '.....2.', '....142'], // 14
  ['..32...', '....1..', '..3.2..', '..32...', '1....1.', '3.44.3.'], // 15
  ['3..22.2', '.3....3', '54..3.3', '.......', '3..2...', '.2..3..'], // 16
  ['.1.....', '.34....', '3.5.1..', '..3221.', '6.5..1.', '4.3....'], // 17
  ['.......', '.23...1', '.......', '14.22.3', '.3.2..2', '.354..3'], // 18
  ['....1..', '2..36.2', '.31...2', '.4.1..1', '.2..3..', '2.21...'], // 19
  ['.2.1...', '.3....4', '22.2...', '2313..3', '.2.....', '14.4..1'], // 20
];

const _coralGardenBoards = [
  ['..12...', '.......', '23.42..', '.......', '2.12.1.', '24..42.'], // 21
  ['..363..', '..3.3..', '1.54...', '.14.5..', '.......', '2..23.1'], // 22
  ['.......', '1.321..', '1..34.1', '.......', '2.1.2..', '2.343.1'], // 23
  ['.3..5.2', '.2366.4', '4..5..2', '33..4.2', '.......', '.1..1..'], // 24
  ['......1', '..11...', '223.1.4', '..23...', '2..3...', '1223..3'], // 25
  ['.1..3.1', '2..3..2', '.......', '34.5652', '1...23.', '3..4.2.'], // 26
  ['2.1....', '.3.41..', '.444..2', '2.3....', '.441..2', '.3321..'], // 27
  ['3.335.4', '3..35..', '4.4.5.5', '2..23.2', '2..11.2', '.......'], // 28
  ['..2.222', '3.6...4', '.22.121', '22.....', '35..2..', '.21.22.'], // 29
  ['.253.11', '.264.33', '.3.3..2', '..1...3', '..42..3', '.13..43'], // 30
];
