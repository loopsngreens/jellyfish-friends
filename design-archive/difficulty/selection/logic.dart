import 'dart:math';

import 'analysis.dart';

// Numbers refer to ../hashi.md. Bounds include both endpoints.
const tier = [0, 1, 1, 1, 2, 1, 1, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 6, 6];

class _Impossible implements Exception {}

class Logic {
  Logic(this.g)
    : lo = List.filled(g.edges.length, 0),
      hi = List.filled(g.edges.length, 2);
  Logic._trial(Logic parent)
    : g = parent.g,
      lo = [...parent.lo],
      hi = [...parent.hi],
      record = false;
  final BoardAnalysis g;
  final List<int> lo, hi;
  bool record = true;
  int peak = 0, simple = 0, sparse = 0, opportunities = 0;
  final trace = <Map<String, Object>>[];
  final visibility = <Map<String, int>>[];
  final stops = <int, Map<String, Object>>{};
  late List<int> free;
  int get n => g.clues.length;
  Iterable<int> get nodes => g.clues.asMap().keys;
  Iterable<int> get edges => lo.asMap().keys;
  int other(int k, int i) => g.edges[k].from + g.edges[k].to - i;
  int sum(Iterable<int> xs) => xs.fold(0, (a, b) => a + b);
  int get grade => solved ? peak : 0;
  bool get solved => sum(lo) == g.lines && groups(lo).toSet().length == 1;
  Map<String, Object> report() {
    final rules = trace.map((s) => s['rule'] as int).toList();
    return {
      'tier': grade,
      'islands': n,
      'lines': g.lines,
      'simpleLines': simple,
      'openingLines': stops.isEmpty
          ? sum(lo)
          : sum(stops.values.first['lo'] as List<int>),
      'simpleShare': simple / g.lines,
      'visibility': visibility,
      'pairs': [
        for (final e in g.edges) [e.from, e.to],
      ],
      'sparse': sparse,
      'observations': opportunities,
      'rules': rules.toSet().toList(),
      'peakSteps': rules.where((r) => tier[r] == peak).length,
      'peakRuns': [
        for (int i = 0; i < rules.length; i++)
          if (tier[rules[i]] == peak && (i == 0 || tier[rules[i - 1]] != peak))
            i,
      ].length,
      'stops': stops.values.toList(),
      'trace': trace,
    };
  }

  bool bound(int rule, int k, {int low = 0, int high = 2, Object? why}) {
    low = max(low, lo[k]);
    high = min(high, hi[k]);
    if (low > high) throw _Impossible();
    if (low == lo[k] && high == hi[k]) return false;
    if (record) {
      if (tier[rule] > peak) {
        peak = tier[rule];
        if (peak > 1)
          stops[peak] = {
            'tier': peak,
            'lo': [...lo],
            'hi': [...hi],
            'step': trace.length,
          };
      }
      trace.add({
        'rule': rule,
        'edge': k,
        'min': low,
        'max': high,
        if (why != null) 'because': why,
      });
    }
    lo[k] = low;
    hi[k] = high;
    return true;
  }

  List<int> groups(List<int> state, [Set<int> omit = const {}]) {
    final ids = List.generate(n, (i) => i);
    for (final k in edges) {
      if (state[k] == 0 || omit.contains(k)) continue;
      final e = g.edges[k], a = ids[e.from], b = ids[e.to];
      if (a != b)
        for (final i in nodes) {
          if (ids[i] == b) ids[i] = a;
        }
    }
    return ids;
  }

  // Resolve structural exclusions before counting visible continuations.
  bool local(int ceiling) {
    free = [
      for (final i in nodes) g.clues[i] - sum(g.incident[i].map((k) => lo[k])),
    ];
    for (final k in edges) {
      if (lo[k] > 0)
        for (final j in g.conflicts[k]) {
          bound(6, j, high: 0, why: k);
        }
    }
    for (final i in nodes) {
      if (free[i] < 0) throw _Impossible();
      if (free[i] == 0)
        for (final k in g.incident[i]) {
          bound(5, k, high: lo[k], why: i);
        }
    }
    for (final exact in [false, true]) {
      if (exact && ceiling < 2) break;
      final choices = <(int, int, int, int)>[];
      for (final i in nodes) {
        if (free[i] == 0) continue;
        final open = g.incident[i].where((k) => hi[k] > lo[k]);
        int room(int k) => min(hi[k] - lo[k], exact ? free[other(k, i)] : 2);
        final slack = sum(open.map(room)) - free[i];
        if (slack < 0) throw _Impossible();
        for (final k in open) {
          if (room(k) > slack)
            choices.add((
              exact
                  ? 4
                  : open.length == 1
                  ? 1
                  : slack == 0
                  ? 2
                  : 3,
              k,
              lo[k] + room(k) - slack,
              i,
            ));
        }
        if (!record && choices.isNotEmpty) break;
      }
      if (choices.isEmpty) continue;
      final (rule, k, v, i) = choices.first;
      if (record) {
        if (!exact) simple += v - lo[k];
        if (g.lines - sum(lo) > 2) {
          opportunities++;
          final sites = choices.map((c) => c.$2).toSet();
          final independent = sites.any(
            (a) => sites.any((b) {
              final e = g.edges[a], f = g.edges[b];
              return f.from != e.from &&
                  f.from != e.to &&
                  f.to != e.from &&
                  f.to != e.to;
            }),
          );
          if (!independent) sparse++;
          visibility.add({
            'step': trace.length,
            'tier': tier[rule],
            'places': sites.length,
            'disjoint': independent ? 1 : 0,
          });
        }
      }
      return bound(rule, k, low: v, why: i);
    }
    return false;
  }

  bool patterns() {
    if (n <= 2) return false;
    final a = g.clues;
    for (final k in edges) {
      final e = g.edges[k];
      if (a[e.from] == a[e.to] && bound(7, k, high: a[e.from] - 1)) return true;
    }
    if (n <= 3) return false;
    for (final i in nodes) {
      final es = g.incident[i].where((k) => hi[k] > 0).toList();
      for (final x in es) {
        for (final y in es) {
          if (y <= x) continue;
          final u = other(x, i), v = other(y, i);
          if (a[u] + a[v] == a[i] && hi[x] >= a[u] && hi[y] >= a[v]) {
            final rest = es.where((k) => k != x && k != y);
            if (rest.isEmpty) throw _Impossible();
            if (rest.length == 1 &&
                bound(8, rest.single, low: 1, why: [u, i, v]))
              return true;
          }
          if (n > 4 && es.length == 2 && a[i] == 3 && a[u] == 2 && a[v] == 2) {
            for (final j in [u, v]) {
              for (final k in g.incident[j]) {
                if (a[other(k, j)] == 1 && bound(9, k, high: 0, why: [u, i, v]))
                  return true;
              }
            }
          }
        }
      }
    }
    return false;
  }

  bool connectivity() {
    final ids = groups(lo);
    for (final k in edges) {
      if (lo[k] == hi[k]) continue;
      final e = g.edges[k], a = ids[e.from], b = ids[e.to];
      final part = nodes.where((i) => ids[i] == a || ids[i] == b).toList();
      if (part.length == n) continue;
      final remaining = sum(part.map((i) => free[i]));
      if (remaining == 0) throw _Impossible();
      if (bound(
        a == b ? 10 : 11,
        k,
        high: lo[k] + (remaining - 1) ~/ 2,
        why: part,
      ))
        return true;
    }
    if (groups(hi).toSet().length > 1) throw _Impossible();
    for (final k in edges) {
      if (lo[k] == 0 && hi[k] > 0 && groups(hi, {k}).toSet().length > 1)
        return bound(12, k, low: 1);
    }
    for (final k in edges) {
      if (lo[k] == 0 &&
          hi[k] > 0 &&
          g.conflicts[k].any((j) => hi[j] > 0) &&
          groups(hi, g.conflicts[k].toSet()).toSet().length > 1)
        return bound(13, k, high: 0, why: g.conflicts[k]);
    }
    return false;
  }

  // Bridges of the graph of undecided pairs give cuts with one unknown.
  bool region() {
    final variable = [for (final k in edges) hi[k] - lo[k]];
    for (final k in edges) {
      if (variable[k] == 0) continue;
      final ids = groups(variable, {k}), e = g.edges[k];
      if (ids[e.from] == ids[e.to]) continue;
      final part = nodes.where((i) => ids[i] == ids[e.from]).toList();
      final parity = sum(part.map((i) => free[i])) % 2;
      final allowed = [
        for (int v = 0; v <= variable[k]; v++)
          if (v % 2 == parity) lo[k] + v,
      ];
      if (allowed.isEmpty) throw _Impossible();
      if (bound(14, k, low: allowed.first, high: allowed.last, why: part))
        return true;
    }
    // Grow connected bipartite patches, up to four islands.
    final seen = <String>{};
    bool grow(Map<int, int> colors) {
      final key = colors.keys.toList()..sort();
      if (!seen.add(key.join(','))) return false;
      final outside = <int, int>{};
      for (final i in key) {
        for (final k in g.incident[i]) {
          if (hi[k] == 0) continue;
          final j = other(k, i);
          if (colors[j] == colors[i]) return false;
          if (!colors.containsKey(j)) outside[k] = colors[i]!;
        }
      }
      if (key.length > 1 && key.length < n) {
        final delta = sum(key.map((i) => colors[i]! * g.clues[i]));
        for (final sign in [1, -1]) {
          final side = outside.keys.where((k) => outside[k] == sign);
          final opposite = outside.keys.where((k) => outside[k] != sign);
          final l = sum(side.map((k) => lo[k])),
              h = sum(side.map((k) => hi[k]));
          final need = max(
            delta == 0 ? 1 : 0,
            sign * delta + sum(opposite.map((k) => lo[k])),
          );
          final limit = sign * delta + sum(opposite.map((k) => hi[k]));
          if (need > h || limit < l) throw _Impossible();
          for (final k in side) {
            if (bound(
              15,
              k,
              low: need - h + hi[k],
              high: limit - l + lo[k],
              why: [for (final i in key) (i + 1) * colors[i]!],
            ))
              return true;
          }
        }
      }
      if (key.length < 4) {
        for (final k in outside.keys) {
          final e = g.edges[k], j = colors.containsKey(e.from) ? e.to : e.from;
          if (j >= key.first && grow({...colors, j: -outside[k]!})) return true;
        }
      }
      return false;
    }

    for (final i in nodes) {
      if (grow({i: 1})) return true;
    }
    final ids = groups(lo),
        required = ids.toSet().length - 1,
        remaining = g.lines - sum(lo);
    if (remaining < required) throw _Impossible();
    if (remaining == required) {
      for (final k in edges) {
        final e = g.edges[k];
        if (bound(
          16,
          k,
          high: ids[e.from] == ids[e.to] ? lo[k] : 1,
          why: required,
        ))
          return true;
      }
    }
    return false;
  }

  bool variants() {
    for (final k in edges) {
      if (lo[k] == hi[k]) continue;
      final live = <Logic>[];
      for (int v = lo[k]; v <= hi[k]; v++) {
        final branch = Logic._trial(this);
        branch.lo[k] = branch.hi[k] = v;
        try {
          branch.run(5);
          live.add(branch); // A stalled branch is still possible.
        } on _Impossible {
          continue;
        }
      }
      if (live.isEmpty) throw _Impossible();
      final values = live.map((b) => b.lo[k]).toList();
      if (bound(17, k, low: values.first, high: values.last, why: values))
        return true;
      for (final j in edges) {
        if (lo[j] == hi[j]) continue;
        if (bound(
          18,
          j,
          low: live.map((b) => b.lo[j]).reduce(min),
          high: live.map((b) => b.hi[j]).reduce(max),
          why: [k, ...values],
        ))
          return true;
      }
    }
    return false;
  }

  void run([int ceiling = 6]) {
    while (true) {
      if (local(ceiling)) continue;
      if (free.every((v) => v == 0)) {
        if (!solved) throw _Impossible();
        return;
      }
      if (ceiling >= 3 && patterns()) continue;
      if (ceiling >= 4 && connectivity()) continue;
      if (ceiling >= 5 && region()) continue;
      if (ceiling >= 6 && variants()) continue;
      return;
    }
  }
}
