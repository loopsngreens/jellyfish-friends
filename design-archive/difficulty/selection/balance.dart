import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

import '../boards.dart';
import '../study/history.dart' show stamp;
import 'pairs.dart';

const draftVersion = 'balance-01';
const draftSeed = 20261219;
const bays = [
  'sandy-cove',
  'sea-glass',
  'coral-garden',
  'silk-fjord',
  'amber-forest',
];

class _Draw {
  int state = draftSeed;
  int next(int n) {
    state = state * 48271 % 2147483647;
    return state % n;
  }

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = next(i + 1);
      final old = list[i];
      list[i] = list[j];
      list[j] = old;
    }
  }
}

// Family tests ignore clue values for the neighbor graph. For near copies of
// the drawing, compare the compact grids under the eight symmetries.
class Drawing {
  Drawing(String encoded)
    : puzzle = parseBoard(encoded, 0),
      plain = parseBoard(encoded.replaceAll(RegExp('[1-8]'), '1'), 0);
  final Puzzle puzzle, plain;
  late final degreeKey = _degrees();
  String _degrees() {
    final degree = List.filled(puzzle.jellyfish.length, 0);
    for (final e in puzzle.neighbors) {
      degree[e.from]++;
      degree[e.to]++;
    }
    return (degree..sort()).join();
  }

  late final variants = _variants();
  List<Map<(int, int), int>> _variants() {
    final fish = puzzle.jellyfish;
    final w = fish.map((j) => j.column).reduce(max),
        h = fish.map((j) => j.row).reduce(max);
    return [
      for (final dx in [false, true])
        for (final dy in [false, true])
          for (final swap in [false, true])
            {
              for (final j in fish)
                switch (swap) {
                  false => (
                    dx ? w - j.column : j.column,
                    dy ? h - j.row : j.row,
                  ),
                  true => (
                    dy ? h - j.row : j.row,
                    dx ? w - j.column : j.column,
                  ),
                }: j.tentacles,
            },
    ];
  }

  bool closeTo(Drawing b, bool Function(Puzzle, Puzzle) same) {
    if (plain.jellyfish.length != b.plain.jellyfish.length) return false;
    if (degreeKey == b.degreeKey && same(plain, b.plain)) return true;
    for (final view in b.variants) {
      var moved = 0, changed = 0;
      for (final entry in variants.first.entries) {
        final clue = view[entry.key];
        if (clue == null) {
          moved++;
        } else if (clue != entry.value) {
          changed++;
        }
        if (moved > 1 || changed > 2) break;
      }
      if (moved <= 1 && changed <= 2) return true;
    }
    return false;
  }
}

class _Pair {
  _Pair(this.record, Map<String, Profile> profiles)
    : axis = Contrast.values.byName(record['axis']),
      fields = [for (final id in record['ids']) profiles[id]!];
  final RecordMap record;
  final Contrast axis;
  final List<Profile> fields;
  late final drawings = [for (final p in fields) Drawing(p.data['board'])];
  late final lower =
      (record['main'] as Map).values.first[0] <
          (record['main'] as Map).values.first[1]
      ? 0
      : 1;
  bool isolated = true;
  late final bins = [
    for (final p in fields) ...[
      volumes.indexOf(p.lines),
      volumes.length + p.method,
      volumes.length + methods.length + grids.indexOf(p.grid),
    ],
  ];
}

// All 171 source pairs are considered, even those left in reserve. Taking
// only isolated pairs for validation also prevents indirect family overlap.
void _families(List<_Pair> pairs, bool Function(Puzzle, Puzzle) same) {
  for (final (i, a) in pairs.indexed) {
    for (final b in pairs.skip(i + 1)) {
      if (a.drawings.any((x) => b.drawings.any((y) => x.closeTo(y, same)))) {
        a.isolated = b.isolated = false;
      }
    }
  }
}

const volumes = [8, 15, 20, 24, 28];
const methods = [0, 1, 2];
const grids = [
  (4, 4),
  (4, 5),
  (5, 5),
  (5, 7),
  (5, 6),
  (5, 8),
  (6, 7),
  (6, 9),
  (7, 10),
];
// Three histograms: volume, first method to finish, grid. The pooled
// validation set is also 50 fields, so it can use the full bay target.
const bayGoal = [10, 12, 10, 10, 8, 18, 10, 22, 5, 5, 5, 7, 4, 6, 4, 10, 4];
const checkGoal = [2, 2, 2, 2, 2, 4, 2, 4];

class _Counts {
  final bins = List.filled(bayGoal.length, 0);
  final check = List.filled(bayGoal.length, 0);
  void add(_Pair pair, bool held, int delta) {
    for (final i in pair.bins) {
      bins[i] += delta;
      if (held) check[i] += delta;
    }
  }

  int cost({bool pooled = false}) {
    var score = 0;
    for (var i = 0; i < bins.length; i++) {
      final d = (bins[i] - bayGoal[i]).abs();
      score += d * d + max(0, d - 1) * 15;
      if (!pooled && i < checkGoal.length) {
        final h = (check[i] - checkGoal[i]).abs();
        score += h * h + max(0, h - 1) * 30;
        if (check[i] == 0) score += 150;
      }
    }
    return score;
  }
}

class _Slot {
  _Slot(this.bay, this.held, this.pair);
  final int bay;
  final bool held;
  _Pair pair;
}

// Fixed margins. Each comparison appears twice or three times per bay and
// in two or three of the five validation subsets. Spare slots have bay -1.
List<List<_Slot>> _slots(List<_Pair> pairs, _Draw draw) {
  final axes = [
    Contrast.volume,
    ...Contrast.values.where((a) => a != Contrast.volume),
  ];
  final groups = <List<_Slot>>[];
  final validationOrder = [...axes];
  draw.shuffle(validationOrder);
  for (final (i, axis) in axes.indexed) {
    final source = pairs.where((p) => p.axis == axis).toList();
    draw.shuffle(source);
    final slots = <_Slot>[];
    for (var bay = 0; bay < 5; bay++) {
      if ((validationOrder.indexOf(axis) - 5 * bay) % 9 < 5) {
        final j = source.indexWhere((p) => p.isolated);
        if (j < 0)
          throw StateError('Insufficient independent pairs for ${axis.name}');
        slots.add(_Slot(bay, true, source.removeAt(j)));
      }
    }
    for (var bay = 0; bay < 5; bay++) {
      final quota = (i - 2 * bay) % 9 < 2 ? 2 : 3;
      while (slots.where((s) => s.bay == bay).length < quota) {
        if (source.isEmpty)
          throw StateError('Insufficient pairs for ${axis.name}');
        slots.add(_Slot(bay, false, source.removeLast()));
      }
    }
    groups.add([...slots, for (final p in source) _Slot(-1, false, p)]);
  }
  return groups;
}

// Swap only within one comparison. Anneal the discrepancies between
// histograms, never the order or a prediction of a player's rating.
({List<_Slot> slots, int loss}) _allocate(List<_Pair> pairs, _Draw draw) {
  final groups = _slots(pairs, draw);
  final slots = groups.expand((g) => g).toList();
  final counts = List.generate(5, (_) => _Counts());
  final validation = _Counts();
  void add(_Slot s, int delta) {
    if (s.bay >= 0) counts[s.bay].add(s.pair, s.held, delta);
    if (s.held) validation.add(s.pair, false, delta);
  }

  void swap(_Slot a, _Slot b) {
    add(a, -1);
    add(b, -1);
    final p = a.pair;
    a.pair = b.pair;
    b.pair = p;
    add(a, 1);
    add(b, 1);
  }

  for (final slot in slots) add(slot, 1);
  int cost() =>
      counts.fold(2 * validation.cost(pooled: true), (v, c) => v + c.cost());
  var score = cost(), best = score;
  var chosen = [for (final s in slots) s.pair];
  const steps = 100000;
  for (var i = 0; i < steps; i++) {
    final group = groups[draw.next(groups.length)];
    final a = group[draw.next(group.length)],
        b = group[draw.next(group.length)];
    if (a.bay == b.bay && a.held == b.held) continue;
    if (a.held && !b.pair.isolated || b.held && !a.pair.isolated) continue;
    swap(a, b);
    final next = cost();
    final heat = 25 * pow(1 - i / steps, 3) + .1;
    if (next > score &&
        draw.next(1000000) >= 1000000 * exp((score - next) / heat)) {
      swap(a, b);
    } else {
      score = next;
      if (score < best) {
        best = score;
        chosen = [for (final s in slots) s.pair];
      }
    }
  }
  for (final (i, s) in slots.indexed) s.pair = chosen[i];
  return (slots: slots.where((s) => s.bay >= 0).toList(), loss: best);
}

// Each primary pair occupies an edge between two different blocks. Two
// copies of all ten edges give eight primary fields per block. A cycle
// through all five blocks supplies the remaining two validation fields.
typedef _Placement = ({_Slot slot, int early, int late, int first});

List<_Placement> _blocks(List<_Slot> slots, _Draw draw, List<int> turns) {
  final main = slots.where((s) => !s.held).toList();
  final held = slots.where((s) => s.held).toList();
  final cycle = [0, 1, 2, 3, 4];
  final edges = [
    for (var a = 0; a < 5; a++)
      for (var b = a + 1; b < 5; b++) (a, b),
  ];
  var best = 1 << 30;
  late List<_Placement> chosen;
  for (var trial = 0; trial < 1500; trial++) {
    draw.shuffle(main);
    draw.shuffle(held);
    draw.shuffle(cycle);
    final paths = <(int, int, _Slot)>[
      for (final (i, s) in main.indexed)
        (edges[i % 10].$1, edges[i % 10].$2, s),
      for (final (i, s) in held.indexed)
        (
          min(cycle[i], cycle[(i + 1) % 5]),
          max(cycle[i], cycle[(i + 1) % 5]),
          s,
        ),
    ];
    // Ties stay in the shuffled order. These are block memberships only.
    final placement = <_Placement>[];
    final order = [...turns];
    final counts = List.generate(5, (_) => List.filled(8, 0));
    for (var block = 0; block < 5; block++) {
      for (final (early, late, slot) in paths) {
        if (early != block) continue;
        final pair = slot.pair;
        final first = (pair.lower + order[pair.axis.index]++) % 2;
        placement.add((slot: slot, early: early, late: late, first: first));
        for (final (i, p) in pair.fields.indexed) {
          final row = counts[i == first ? early : late];
          row[volumes.indexOf(p.lines)]++;
          row[volumes.length + p.method]++;
        }
      }
    }
    var cost = 0;
    for (final row in counts) {
      for (final (i, n) in row.indexed) {
        final d = n * 5 - bayGoal[i];
        cost += d * d;
        if (n == 0) cost += i >= 5 ? 10000 : 300;
      }
      if (row[0] + row[1] < 3 || row[3] + row[4] < 2) cost += 10000;
    }
    if (cost < best) {
      best = cost;
      chosen = placement;
    }
  }
  for (final p in chosen) turns[p.slot.pair.axis.index]++;
  return chosen;
}

({RecordMap summary, List<RecordMap> draft, List<RecordMap> audit}) balance(
  List<RecordMap> pool,
  List<RecordMap> matches,
  bool Function(Puzzle, Puzzle) same,
) {
  final profiles = <String, Profile>{for (final r in pool) r['id']: Profile(r)};
  final pairs = [for (final r in matches) _Pair(r, profiles)];
  _families(pairs, same);
  final draw = _Draw();
  final slots = List.generate(
    8,
    (_) => _allocate(pairs, draw),
  ).reduce((a, b) => a.loss <= b.loss ? a : b).slots;
  final turns = List.generate(Contrast.values.length, (i) => i % 2);
  final draft = <RecordMap>[];
  final audit = <RecordMap>[];
  for (final (i, bay) in bays.indexed) {
    final local = slots.where((s) => s.bay == i).toList();
    final counts = _Counts();
    for (final slot in local) counts.add(slot.pair, slot.held, 1);
    audit.add({'bay': bay, 'bins': counts.bins, 'validation': counts.check});
    for (final p in _blocks(local, draw, turns)) {
      final pair = p.slot.pair;
      draft.add({
        'bay': bay,
        'axis': pair.axis.name,
        'validation': p.slot.held,
        'blocks': [p.early, p.late],
        'candidates': [pair.fields[p.first].id, pair.fields[1 - p.first].id],
      });
    }
  }
  return (
    draft: draft,
    audit: audit,
    summary: {
      'version': draftVersion,
      'seed': draftSeed,
      'sourceStamp': stamp(matches),
      'sourcePairs': pairs.length,
      'isolatedPairs': pairs.where((p) => p.isolated).length,
      'selectedPairs': draft.length,
      'validationPairs': draft.where((p) => p['validation']).length,
      'bays': audit.length,
      'auditStamp': stamp(audit),
      'draftStamp': stamp(draft),
    },
  );
}
