import 'dart:convert';

import 'package:jellyfish_friends/puzzle.dart';

import '../series.dart';
import '../study/history.dart';
import '../study/series_history.dart';
import 'analysis.dart';

// Synthetic routes stay in memory or the browser test's disposable context.
class SeriesScenario {
  SeriesScenario(this.measure, {String? history, HistoryCatalog? source})
    : log = History(
        history: history ?? 'a' * 32,
        source: source ?? seriesHistoryCatalog,
      );
  final Map<String, num> Function(Puzzle puzzle) measure;
  History log;
  var session = 1, elapsed = 0;
  var time = DateTime.utc(2026, 12, 14);
  String get now => time.toIso8601String();

  void add(String kind, [List args = const [], int delay = 1200]) {
    time = time.add(Duration(milliseconds: delay));
    elapsed += delay;
    log.apply(
      session.toRadixString(16).padLeft(32, '0'),
      elapsed,
      now,
      kind,
      args,
    );
  }

  void open(SeriesBoard b, {bool again = false}) {
    add('open', [b.id]);
    if (again) add('again', [b.id]);
    layout();
  }

  void layout() => add('layout', [
    false,
    {'width': 390, 'height': 699, ...measure(log.current.game.puzzle)},
  ]);

  void restart(SeriesBoard b) {
    final before = log.current.snapshot();
    final raw = log.encode();
    log = History.decode(raw, source: log.source);
    check(log.encode() == raw && log.current.id == '${b.id}/1');
    session++;
    elapsed = 0;
    time = time.add(const Duration(hours: 2));
    open(b);
    check(same(log.current.snapshot(), before));
    check(log.events[log.events.length - 2]['unknownTail'] == true);
  }

  void play(SeriesBoard b, {required bool again}) {
    open(b, again: again);
    final graph = BoardAnalysis(log.current.game.puzzle);
    final result = graph.count();
    check(result.connected == 1);
    final route = result.first!;
    final edges = graph.edges;
    void playLines(List<int> counts) {
      for (final (i, e) in edges.indexed) {
        for (var n = 0; n < counts[i]; n++) {
          add('connect', [e.from, e.to]);
        }
      }
    }

    final doubleEdge = route.indexOf(2);
    final edge = edges[doubleEdge < 0 ? route.indexOf(1) : doubleEdge];
    final ends = [edge.from, edge.to];
    add('connect', ends);
    if (doubleEdge >= 0) add('connect', ends);
    add('remove', ends);
    add('undo');
    if (!again && b.number == 125) restart(b);
    if (!again && b.number % 10 == 0) {
      add('overlay', ['results', true]);
      final before = jsonEncode(log.current.snapshot());
      add('skip');
      open(series[b.number - 2]);
      check(log.deferred == 1);
      open(b);
      add('overlay', ['results', false]);
      check(log.deferred == 0 && before == jsonEncode(log.current.snapshot()));
    }
    if (b.number % 5 == 0) {
      add('view', ['pinch', 150]);
      add('view', ['pan', 150]);
      add('view', ['fit', 100]);
    }
    if (b.number % 10 == 0) {
      add('overlay', ['pause', true]);
      final t = log.current.active;
      add('overlay', ['hidden', true]);
      add('overlay', ['pause', false], 60000);
      add('overlay', ['hidden', false]);
      check(log.current.active == t);
    }
    add('reset');
    if (!again && log.source.invitation == null) {
      add('undo');
      final rest = [...route]..[edges.indexOf(edge)] = 0;
      playLines(rest);
    } else {
      if (result.firstSeparate != null && b.number % 5 == 0) {
        playLines(result.firstSeparate!);
        check(log.current.separated);
        add('reset');
      }
      playLines(route);
    }
    check(log.current.game.won);
    add('overlay', ['form', true]);
    if (b.number % 10 == 0) {
      add('skipReview');
    } else {
      add('feedback', [3, 1, 'Искусственная запись']);
      if (b.number % 7 == 0) add('feedback', [null, 2, 'Правка 🪼']);
    }
    add('overlay', ['form', false]);
    if (log.source.invitation != null) {
      final batch = log.pendingQuestions;
      if (batch.isEmpty) return;
      add('overlay', ['question', true]);
      add('ask');
      if (b.number.isEven) {
        add('skipQuestions');
      } else {
        add('answer', [batch.first.code, 0]);
        add('answer', [batch.first.code, 1]);
        add('answer', [batch.first.code, null]);
        if (batch.length > 1) add('answer', [batch.last.code, 1]);
      }
      add('overlay', ['question', false]);
    } else if (again) {
      add('overlay', ['question', true]);
      add('ask');
      add('answer', [0]);
      add('overlay', ['question', false]);
    }
  }
}
