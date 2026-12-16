// Offline stress sample, not a playable catalog or a user export.
import 'dart:convert';

import '../study/history.dart';
import 'analysis.dart';

void main() {
  final history = History();
  final sid = token();
  var ms = 0;
  void record(String kind, [List args = const []]) {
    ms += 1200;
    history.apply(
      sid,
      ms,
      DateTime.utc(
        2026,
        12,
        14,
      ).add(Duration(milliseconds: ms)).toIso8601String(),
      kind,
      args,
    );
  }

  for (var i = 0; i < 500; i++) {
    final board = i % ids.length;
    if (i >= ids.length) record('open', [board]);
    record(i < ids.length ? 'open' : 'again', [board]);
    record('layout', [
      false,
      {
        'width': 390,
        'height': 844,
        'fieldWidth': 378,
        'fieldHeight': 680,
        'target': 41,
        'digit': 10.25,
        'bridgeWidth': 40,
        'bridgeLength': 12,
      },
    ]);
    final graph = BoardAnalysis(history.current.game.puzzle);
    final route = graph.count().first!;
    for (final (k, e) in graph.edges.indexed) {
      for (var n = 0; n < route[k]; n++) {
        record('connect', [e.from, e.to]);
        if (history.current.frames.length == 2) {
          record('reset');
          record('undo');
        }
      }
    }
    record('overlay', ['form', true]);
    record('feedback', [3, 1, 'Искусственная запись']);
    record('overlay', ['form', false]);
    record('overlay', ['question', true]);
    record('ask');
    record('answer', [0]);
    record('overlay', ['question', false]);
  }
  final raw = history.encode();
  final file = history.encode(
    exportId: token(),
    exported: DateTime.utc(2026, 12, 15).toIso8601String(),
  );
  final restored = History.decode(file, file: true);
  check(
    restored.attempts.length == 500 &&
        restored.attempts.every((a) => a.game.won),
  );
  print(
    'events=${history.events.length}, storageChars=${jsonEncode({'log': raw, 'lastExport': null}).length}, exportBytes=${utf8.encode(file).length}',
  );
}
