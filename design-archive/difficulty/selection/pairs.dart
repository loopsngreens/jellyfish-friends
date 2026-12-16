import 'dart:math';

import '../boards.dart';
import '../study/history.dart' show stamp;
import 'analysis.dart';

const pairVersion = 'pairs-01';
const perContrast = 20; // Feasibility benchmark, not a catalog quota.

enum Contrast {
  crossings,
  connectivity,
  target,
  density,
  reach,
  stop,
  cascade,
  repair,
  volume,
}

typedef RecordMap = Map<String, dynamic>;

class Profile {
  Profile(this.data);
  final RecordMap data;
  String get id => data['id'];
  int get lines => data['lines'];
  int get separate => data['separate'];
  int get doubles => data['doubles'];
  int get count => data['jellies'];
  String get clues => data['clues'];
  late final grid = (data['columns'] as int, data['rows'] as int);
  late final waves = [
    for (final key in ['numbers', 'basic', 'extended'])
      (data[key] as List).cast<int>(),
  ];
  late final totals = [
    for (final steps in waves) steps.fold<int>(0, (s, n) => s + n),
  ];
  late final method = totals.indexOf(lines);
  int get stop => totals[1];
  int start(int rule) => waves[rule].first;
  int peak(int rule) => waves[rule].skip(1).fold(0, max);

  late final graph = BoardAnalysis(parseBoard(data['board'], 0));
  late final reach = graph.edges
      .map((e) {
        final a = graph.puzzle.jellyfish[e.from],
            b = graph.puzzle.jellyfish[e.to];
        return (a.column - b.column).abs() + (a.row - b.row).abs();
      })
      .reduce(max);

  // With exactly one separate filling, no choice of error position is needed.
  // Retain the strands shared with the solution and replace the excess.
  late final int? removals = _removals();
  int? _removals() {
    if (separate != 1) return null;
    final census = graph.count();
    if (census.separate != 1 || census.connected != 1)
      throw StateError('Invalid census');
    var excess = 0;
    for (final (i, n) in census.firstSeparate!.indexed) {
      excess += max(0, n - census.first![i]);
    }
    return excess;
  }

  RecordMap metrics() => {
    for (final key in [
      'jellies',
      'lines',
      'doubles',
      'clues',
      'columns',
      'rows',
      'density',
      'stepX',
      'stepY',
      'target',
      'digit',
      'bridgeWidth',
      'bridgeLength',
      'minGridGap',
      'unitGaps',
      'neighbors',
      'crossings',
      'neighborSpans',
      'separate',
      'numbers',
      'basic',
      'extended',
      'rejectedPrefixes',
    ])
      key: data[key],
    'method': method,
    'stop': stop,
    'reach': reach,
    'removals': removals,
  };
}

class Comparison {
  Comparison(this.a, this.b);
  final Profile a, b;
  num gap(String k) => ((a.data[k] as num) - (b.data[k] as num)).abs();
  late final clueGap = [
    for (var i = 0; i < a.clues.length; i++)
      if (a.clues[i] != b.clues[i]) i,
  ].length;
  late final rule = max(a.method, b.method);
  late final depth = (a.waves[rule].length - b.waves[rule].length).abs();
  late final start = (a.start(rule) - b.start(rule)).abs();
  late final peak = (a.peak(rule) - b.peak(rule)).abs();
  late final stop = (a.stop - b.stop).abs();
  late final sameGrid = a.grid == b.grid;
  late final sameVolume =
      a.count == b.count && a.lines == b.lines && a.doubles == b.doubles;

  // Alternatives are evaluated against fixed controls before any matching.
  Iterable<Contrast> eligible() sync* {
    if (a.method < 0 || b.method < 0 || gap('crossings') > 1) return;
    final sameMethod = a.method == b.method;
    final common = a.separate == b.separate && depth <= 1 && start <= 2;
    final flow = stop <= 2 && peak <= 2;
    if (!sameVolume) {
      if (sameGrid &&
          sameMethod &&
          common &&
          gap('lines') >= 4 &&
          gap('doubles') <= 1 &&
          gap('jellies') >= 3 &&
          (a.start(rule) / a.lines - b.start(rule) / b.lines).abs() <= .10 &&
          (a.stop / a.lines - b.stop / b.lines).abs() <= .10) {
        yield Contrast.volume;
      }
      return;
    }
    if (clueGap > 4) return;
    if (!sameGrid) {
      if (sameMethod && common && flow) {
        if (gap('target') >= 4) yield Contrast.target;
        if (gap('target') <= 1 && gap('density') >= .06) yield Contrast.density;
      }
      return;
    }
    if (gap('unitGaps') > 2) return;
    if (!sameMethod) {
      if (min(a.method, b.method) != 0 || depth > 1 || start > 2 || peak > 2)
        return;
      if (rule == 1 && gap('crossings') == 0) yield Contrast.crossings;
      if (rule == 2 &&
          stop >= 3 &&
          max(a.separate, b.separate) == 1 &&
          a.totals[0] == a.stop &&
          b.totals[0] == b.stop)
        yield Contrast.connectivity;
      return;
    }
    if (a.separate == b.separate &&
        start <= 1 &&
        depth <= 2 &&
        stop <= 2 &&
        min(a.waves[rule].length, b.waves[rule].length) >= 2 &&
        peak >= max(2, .15 * a.lines))
      yield Contrast.cascade;
    if (!common) return;
    if (flow && (a.reach - b.reach).abs() >= 2) yield Contrast.reach;
    if (rule == 2 && stop >= .30 * a.lines) yield Contrast.stop;
    if (flow && a.separate == 1 && (a.removals! - b.removals!).abs() >= 2) {
      yield Contrast.repair;
    }
  }

  List<num> rank(Contrast axis) => [
    if (sameVolume) clueGap,
    if (axis != Contrast.cascade) depth,
    start,
    if (axis != Contrast.stop && axis != Contrast.connectivity) stop,
    if (axis != Contrast.cascade) peak,
    gap('crossings'),
    if (axis != Contrast.reach) (a.reach - b.reach).abs(),
    gap('unitGaps'),
    (a.data['attempt'] as int),
    (b.data['attempt'] as int),
  ];

  RecordMap report(Contrast axis) {
    final x = a.metrics(), y = b.metrics();
    final main = switch (axis) {
      Contrast.crossings || Contrast.connectivity => ['method'],
      Contrast.target => ['target'],
      Contrast.density => ['density'],
      Contrast.reach => ['reach'],
      Contrast.stop => ['stop'],
      Contrast.cascade => ['peak'],
      Contrast.repair => ['removals'],
      Contrast.volume => ['jellies', 'lines'],
    };
    x['peak'] = a.peak(rule);
    y['peak'] = b.peak(rule);
    return {
      'axis': axis.name,
      'ids': [a.id, b.id],
      'comparisonRule': rule,
      'main': {
        for (final k in main) k: [x[k], y[k]],
      },
      'otherDifferences': {
        for (final k in x.keys)
          if (!main.contains(k) && x[k].toString() != y[k].toString())
            k: [x[k], y[k]],
      },
      'layoutDiffers': a.data['board'] != b.data['board'],
    };
  }
}

int _compare(List<num> a, List<num> b) {
  for (var i = 0; i < a.length; i++) {
    final order = a[i].compareTo(b[i]);
    if (order != 0) return order;
  }
  return 0;
}

Map<Profile, int> _degrees(List<Comparison> edges) {
  final counts = <Profile, int>{};
  for (final edge in edges) {
    counts[edge.a] = (counts[edge.a] ?? 0) + 1;
    counts[edge.b] = (counts[edge.b] ?? 0) + 1;
  }
  return counts;
}

// Each disjoint pair consumes at least one distinct member of a vertex cover.
// A small cover bounds capacity even if every other contrast is dropped.
Set<Profile>? smallCover(List<Comparison> edges) {
  final remaining = [...edges];
  final cover = <Profile>{};
  while (remaining.isNotEmpty) {
    final counts = _degrees(remaining);
    final top = counts.keys.reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
    cover.add(top);
    if (cover.length >= perContrast) return null;
    remaining.removeWhere((e) => e.a == top || e.b == top);
  }
  return cover;
}

({RecordMap summary, List<RecordMap> pairs}) matchPool(List<RecordMap> pool) {
  final profiles = pool.map(Profile.new).toList()
    ..sort((a, b) => (a.data['attempt'] as int).compareTo(b.data['attempt']));
  if (profiles.map((p) => p.id).toSet().length != profiles.length) {
    throw StateError('Duplicate candidate ID');
  }
  final options = {for (final axis in Contrast.values) axis: <Comparison>[]};
  var ambiguous = 0;
  for (final (i, a) in profiles.indexed) {
    for (final b in profiles.skip(i + 1)) {
      if (a.lines != b.lines && a.grid != b.grid) continue;
      final edge = Comparison(a, b);
      final axes = edge.eligible().toList();
      if (axes.length > 1) ambiguous++;
      if (axes.length == 1) options[axes.single]!.add(edge);
    }
  }
  // Protect scarce comparisons before drawing from larger groups.
  final covers = options.map((key, edges) => MapEntry(key, smallCover(edges)));
  final order = [...Contrast.values]
    ..sort((a, b) {
      final bound = (covers[a]?.length ?? perContrast).compareTo(
        covers[b]?.length ?? perContrast,
      );
      if (bound != 0) return bound;
      final byCount = options[a]!.length.compareTo(options[b]!.length);
      return byCount != 0 ? byCount : a.index.compareTo(b.index);
    });
  final used = <String>{};
  final pairs = <RecordMap>[];
  final coverage = <String, RecordMap>{};
  for (final axis in order) {
    final edges = options[axis]!;
    final cover = covers[axis];
    final available = edges
        .where((e) => !used.contains(e.a.id) && !used.contains(e.b.id))
        .toList();
    final byVolume = <int, int>{};
    final ranks = {for (final edge in edges) edge: edge.rank(axis)};
    var taken = 0;
    while (taken < perContrast && available.isNotEmpty) {
      final degrees = cover == null ? null : _degrees(available);
      List<num> priority(Comparison e) => [
        if (degrees != null) ...[
          min(degrees[e.a]!, degrees[e.b]!),
          max(degrees[e.a]!, degrees[e.b]!),
        ],
        byVolume[e.a.lines] ?? 0,
        ...ranks[e]!,
      ];
      final best = available.reduce(
        (x, y) => _compare(priority(x), priority(y)) <= 0 ? x : y,
      );
      used.addAll([best.a.id, best.b.id]);
      available.removeWhere(
        (e) => used.contains(e.a.id) || used.contains(e.b.id),
      );
      byVolume.update(best.a.lines, (n) => n + 1, ifAbsent: () => 1);
      pairs.add(best.report(axis));
      taken++;
    }
    coverage[axis.name] = {
      'eligible': edges.length,
      'selected': taken,
      if (cover != null) 'upperBound': cover.length,
    };
  }
  return (
    summary: {
      'version': pairVersion,
      'poolStamp': stamp(profiles.map((p) => p.data).toList()),
      'candidates': profiles.length,
      'multipleContrastsExcluded': ambiguous,
      'unresolvedByMethods': profiles.where((p) => p.method < 0).length,
      'perContrast': perContrast,
      'coverage': coverage,
      'pairs': pairs.length,
      'distinct': used.length,
      'pairsStamp': stamp(pairs),
    },
    pairs: pairs,
  );
}
