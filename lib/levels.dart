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

  static LevelPack forLevel(int level) => values.firstWhere(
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
  for (final (index, board)
      in LevelPack.values.expand((p) => p._boards).indexed)
    Puzzle('Уровень ${index + 1}', [
      for (final (row, line) in board.indexed)
        for (var column = 0; column < line.length; column++)
          if (line[column] != '.')
            Jellyfish(column, row, int.parse(line[column])),
    ]),
]);

const _sandyCoveBoards = [
  // Only the three introductory boards use singles alone.
  ['12.', '.22', '..1'], // 1
  ['.1.', '141', '.1.'], // 2
  ['.1..', '1331', '..1.'], // 3
  // Every solution from here on requires at least one double.
  ['2..', '32.', '.22', '..1'], // 4
  ['..1', '.14', '1.4', '..1'], // 5
  ['3.2', '2..', '31.', '1..'], // 6
  ['..1', '143', '..1', '.2.'], // 7
  ['..1', '33.', '.22', '1..'], // 8
  ['.1.', '13.', '.33', '..1'], // 9
  ['.1.', '.34', '..3', '1.2'], // 10
  ['..2', '21.', '..4', '2.3'], // 11
  ['..2.', '243.', '.2.1'], // 12
  ['..1.', '..23', '.1..', '13.3'], // 13
  ['.12.', '..33', '...2', '1.2.'], // 14
  ['21..', '3..3', '1...', '..13'], // 15
  // One extra neighboring pair, then two from level 34.
  ['342', '.2.', '.1.', '1.1'], // 16
  ['.11', '244', '1..', '..1'], // 17
  ['31.', '42.', '.21', '1..'], // 18
  ['.1.', '1..', '431', '31.'], // 19
  ['243', '.12', '..1', '1..'], // 20
  ['133', '..2', '..3', '1.3'], // 21
  ['24.1', '.2..', '.331'], // 22
  ['.2.', '.4.', '241', '2.1'], // 23
  ['242', '1..', '24.', '..1'], // 24
  ['..2', '223', '.1.', '3.3'], // 25
  ['.1.2', '2.3.', '..32', '2.1.'], // 26
  ['1..3', '.2.3', '132.', '..1.'], // 27
  ['...1', '3..2', '4..1', '221.'], // 28
  ['.11.', '.34.', '..22', '1..2'], // 29
  ['3..3', '...1', '223.', '2.2.'], // 30
  ['23..', '.4.3', '..1.', '.221'], // 31
  ['131.', '.2.2', '2...', '4..3'], // 32
  ['...1', '.2.3', '2333', '1...'], // 33
  ['143', '.12', '.24', '..1'], // 34
  ['1...', '22.3', '2332'], // 35
  ['2..2', '32.4', '.122'], // 36
  ['142', '14.', '.1.', '2.3'], // 37
  ['332.', '1.23', '..13'], // 38
  ['2.3', '333', '.2.', '1.1'], // 39
  ['3.3', '2..', '3.2', '221'], // 40
  ['132', '44.', '1..', '1.2'], // 41
  // Possible crossings, then three extra pairs from level 46.
  ['..33', '12.2', '.232'], // 42
  ['3423', '1..3', '.1.1'], // 43
  ['21..', '2...', '4.3.', '2231'], // 44
  ['23.2', '..1.', '1.2.', '.342'], // 45
  ['.111', '155.', '.132'], // 46
  ['2231', '2...', '1153'], // 47
  ['2.2.', '3152', '311.'], // 48
  ['431', '..1', '322', '.33'], // 49
  ['1353', '.21.', '14.2'], // 50
];

const _seaGlassBoards = [
  ['..12..1', '...31..', '......3', '.......', '...4..4', '..142..'], // 51
  ['2..2...', '...31..', '...4.4.', '4..4...', '2..2.3.', '1......'], // 52
  ['2...3.1', '.......', '.......', '..1.5.4', '2....3.', '..1.242'], // 53
  ['24.....', '....2.2', '14....2', '.3..3..', '.....2.', '....142'], // 54
  ['..32...', '....1..', '..3.2..', '..32...', '1....1.', '3.44.3.'], // 55
  ['3..22.2', '.3....3', '54..3.3', '.......', '3..2...', '.2..3..'], // 56
  ['.1.....', '.34....', '3.5.1..', '..3221.', '6.5..1.', '4.3....'], // 57
  ['.......', '.23...1', '.......', '14.22.3', '.3.2..2', '.354..3'], // 58
  ['....1..', '2..36.2', '.31...2', '.4.1..1', '.2..3..', '2.21...'], // 59
  ['.2.1...', '.3....4', '22.2...', '2313..3', '.2.....', '14.4..1'], // 60
];

const _coralGardenBoards = [
  ['..12...', '.......', '23.42..', '.......', '2.12.1.', '24..42.'], // 61
  ['..363..', '..3.3..', '1.54...', '.14.5..', '.......', '2..23.1'], // 62
  ['.......', '1.321..', '1..34.1', '.......', '2.1.2..', '2.343.1'], // 63
  ['.3..5.2', '.2366.4', '4..5..2', '33..4.2', '.......', '.1..1..'], // 64
  ['......1', '..11...', '223.1.4', '..23...', '2..3...', '1223..3'], // 65
  ['.1..3.1', '2..3..2', '.......', '34.5652', '1...23.', '3..4.2.'], // 66
  ['2.1....', '.3.41..', '.444..2', '2.3....', '.441..2', '.3321..'], // 67
  ['3.335.4', '3..35..', '4.4.5.5', '2..23.2', '2..11.2', '.......'], // 68
  ['..2.222', '3.6...4', '.22.121', '22.....', '35..2..', '.21.22.'], // 69
  ['.253.11', '.264.33', '.3.3..2', '..1...3', '..42..3', '.13..43'], // 70
];
