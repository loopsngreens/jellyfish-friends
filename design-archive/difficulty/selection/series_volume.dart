import 'dart:convert';
import 'dart:ui';

import 'package:jellyfish_friends/ocean_board.dart';

import '../series.dart';
import '../study/history.dart';
import '../study/series_history.dart';
import '../study/verify.dart' show verifyReplays;
import 'series_scenario.dart';

int _bytes(Object value) => utf8.encode(jsonEncode(value)).length;

Json measureSeries() {
  final run = SeriesScenario(
    (puzzle) => OceanBoard.measurements(const Size(378, 563), puzzle),
    source: legacySeriesHistoryCatalog,
  );
  for (final b in series) run.play(b, again: false);
  final first = run.log.encode(exportId: 'b' * 32, exported: run.now);
  for (final b in series.reversed) run.play(b, again: true);
  final log = run.log;
  final file = log.encode(exportId: 'c' * 32, exported: run.now);
  final bytes = utf8.encode(file);
  final restored = History.decode(
    utf8.decode(bytes),
    source: legacySeriesHistoryCatalog,
    file: true,
  );
  check(
    restored.solved == 250 &&
        restored.attempts.length == 500 &&
        restored.deferred == 0,
  );
  check(!log.canReplaceWith(restored));
  final raw = restored.encode();
  final stored = jsonEncode({'log': raw, 'lastExport': run.now});
  final copy = History.decode(
    jsonDecode(stored)['log'],
    source: legacySeriesHistoryCatalog,
  );
  check(copy.encode() == log.encode());
  check(copy.encode(exportId: 'c' * 32, exported: run.now) == file);
  for (final a in copy.attempts) {
    final b = series[a.board];
    check(a.game.won && a.id == '${b.id}/${a.number}' && a.reviewed);
    check(a.asked == (a.number == 2) && a.answer == (a.asked ? 0 : null));
    check(a.number == 1 || a.number == 2);
    check(a.number == 1 ? a.resetSeq == null : a.resetSeq != null);
    check(copy.latest(a.board)!.number == 2);
    if (b.number % 10 == 0) {
      check(a.score == null && a.interest == null && a.note.isEmpty);
    } else if (b.number % 7 == 0) {
      check(a.score == null && a.interest == 2 && a.note == 'Правка 🪼');
    } else {
      check(
        a.score == 3 && a.interest == 1 && a.note == 'Искусственная запись',
      );
    }
  }
  final replay = verifyReplays(copy);
  check(copy.encode() == raw);
  int count(String kind) => copy.events.where((e) => e['kind'] == kind).length;
  return {
    'catalog': seriesVersion,
    'build': legacySeriesHistoryCatalog.header['build'],
    'solved': copy.solved,
    'attempts': copy.attempts.length,
    'sessions': copy.sessions.length,
    'events': copy.events.length,
    'replaySteps': replay.steps,
    'stackUndosChecked': replay.undos,
    'recordedUndos': count('undo'),
    'resets': count('reset'),
    'skips': count('skip'),
    'viewChanges': count('view'),
    'feedbackEvents': count('feedback'),
    'skippedReviews': count('skipReview'),
    'questions': count('ask'),
    'separate': copy.events.where((e) => e['outcome'] == 'separate').length,
    'eventArrayBytes': _bytes(copy.events),
    'firstPassExportBytes': utf8.encode(first).length,
    'exportBytes': bytes.length,
    'storageChars': stored.length,
    'storageBytesUtf8': utf8.encode(stored).length,
  };
}
