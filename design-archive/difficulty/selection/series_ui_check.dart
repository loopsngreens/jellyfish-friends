// Browser fixture only. This file and the solver stay outside the Flutter app.
import 'dart:js_interop';

import '../series.dart';
import '../study/history.dart';
import '../study/recorder.dart';
import '../study/series_recorder.dart';
import '../study/series_store.dart';
import '../study/question_codes.dart';
import 'analysis.dart';

@JS('exercise')
external set exercise(JSFunction fn);

class NoLocalStorage implements StudyPort {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected storage');
}

void main() {
  exercise = ((JSNumber step) => run(step.toDartInt).toJS).toJS;
}

Future<JSString> run(int step) async {
  final db = await SeriesStore.open();
  try {
    final rec = SeriesRecorder(db, NoLocalStorage());
    final log = rec.log;
    final b = series[step.abs() * 50];
    if (step == 0) {
      check(log.attempts.length == 1 && log.solved == 0);
      for (final (i, board) in series.indexed) {
        check(
          log.source.keys[i] == board.id &&
              board.number == i + 1 &&
              board.position == i % 50 + 1,
        );
      }
      final id = questionCodes.keys.firstWhere(
        (id) =>
            questionCodes[id] != 'repair-1' && seriesById[id]!.position != 1,
      );
      rec.record('open', [id]);
      layout(rec);
      final graph = BoardAnalysis(rec.current.game.puzzle);
      final lines = graph.count().first!;
      for (final (i, e) in graph.edges.indexed) {
        for (var j = 0; j < lines[i]; j++) {
          rec.record('connect', [e.from, e.to]);
        }
      }
      rec.overlay('form', true);
      rec.record('feedback', [3, 1, '']);
      rec.overlay('form', false);
      rec.overlay('question', true);
      rec.record('ask');
      rec.record('answer', [questionCodes[id], 1]);
      rec.overlay('question', false);
    }
    final rated = log.attempts.singleWhere((a) => a.game.won);
    check(rated.score == 3 && rated.responses.values.single == 1);
    check(log.events.where((e) => e['kind'] == 'ask').length == 1);
    if (step < 0) {
      check(rec.index == b.number - 1 && rec.current.game.canUndo);
      check(log.events[log.events.length - 2]['kind'] == 'layout');
    } else {
      rec.record('open', [b.id]);
      layout(rec);
      final graph = BoardAnalysis(rec.current.game.puzzle);
      final edge = graph.edges.first;
      rec.record('connect', [edge.from, edge.to]);
    }
    await rec.settled;
    check(rec.failedAt == null && db.log.encode() == log.encode());
    return b.bay.toJS;
  } finally {
    db.close();
  }
}

void layout(Recorder rec) => rec.record('layout', [
  false,
  {
    'width': 390,
    'height': 699,
    'fieldWidth': 378,
    'fieldHeight': 563,
    'target': 40,
    'digit': 10,
    'bridgeWidth': 14,
    'bridgeLength': 20,
  },
]);
