// Standalone browser test. Keep the solver and generated games out of builds.
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../series.dart';
import '../study/history.dart';
import '../study/series_history.dart';
import '../study/series_store.dart';
import 'series_scenario.dart';

@JS('runTest')
external set runTest(JSFunction fn);
@JS('abortNext')
external set abortNext(bool value);

void main() {
  runTest = ((JSString step) => run(step.toDart).toJS).toJS;
}

Future<void> mustFail(Future<dynamic> Function() action) async {
  try {
    await action();
  } catch (_) {
    return;
  }
  throw StateError('Expected rejection');
}

// No Flutter surface in this test. The layout payload is artificial.
SeriesScenario scenario([String? history]) => SeriesScenario(
  (_) => const {
    'fieldWidth': 378,
    'fieldHeight': 563,
    'target': 40,
    'digit': 10,
    'bridgeWidth': 14,
    'bridgeLength': 20,
  },
  history: history,
);

SeriesScenario full(String history) {
  final run = scenario(history);
  for (final b in series) run.play(b, again: false);
  for (final b in series.reversed) run.play(b, again: true);
  check(
    run.log.attempts.any((a) => a.responses.length == 2) &&
        run.log.attempts.length == 500,
  );
  run.open(series.first, again: true);
  run.add(
    'connect',
    run.log.events.firstWhere((e) => e['kind'] == 'connect')['args'],
  );
  return run;
}

Future<void> append(SeriesStore db, Json e) =>
    db.append(e['session'], e['ms'], e['utc'], e['kind'], e['args']);

Future<void> unchanged(String expected) async {
  final copy = await SeriesStore.open();
  check(copy.log.encode() == expected);
  copy.close();
}

Future<JSString> run(String step) async {
  if (step == 'denied') {
    await mustFail(SeriesStore.open);
    return 'denied'.toJS;
  }
  final watch = Stopwatch()..start();
  final db = await SeriesStore.open();
  final loadMs = watch.elapsedMilliseconds;
  final result = <String, Object>{'step': step, 'loadMs': loadMs};
  try {
    switch (step) {
      case 'write':
        check(db.log.events.isEmpty);
        final source = full(db.log.history).log;
        final latencies = <int>[];
        watch.reset();
        for (final event in source.events) {
          final start = watch.elapsedMicroseconds;
          await append(db, event);
          latencies.add(watch.elapsedMicroseconds - start);
        }
        latencies.sort();
        result['writeMs'] = watch.elapsedMilliseconds;
        result['p95Microseconds'] = latencies[latencies.length * 95 ~/ 100];
        check(db.log.encode() == source.encode());
      case 'reload':
        final expected = full(db.log.history).log;
        final original = expected.encode();
        check(db.log.encode() == original && db.log.running);
        check(
          db.log.current.game.canUndo &&
              db.log.attempts.where((a) => a.game.won).length == 500,
        );
        final raw = db.exportJson();
        final blob = web.Blob(
          [raw.toJS].toJS,
          web.BlobPropertyBag(type: 'application/json'),
        );
        result['bytes'] = blob.size;
        final link = web.HTMLAnchorElement()
          ..href = web.URL.createObjectURL(blob)
          ..download = 'synthetic-series.json';
        web.document.body!.append(link);
        link.click();
        link.remove();
        final stale = await SeriesStore.open();
        // Simulate returning to the same attempt after the browser restarts.
        final sid = 'f' * 32;
        const utc = '2026-12-14T23:59:59.000Z';
        await db.append(sid, 0, utc, 'open', [series.first.id]);
        check(
          db.log.events.last['unknownTail'] &&
              db.log.events.last['mode'] == 'resume',
        );
        await mustFail(
          () => stale.append(sid, 1, utc, 'open', [series.first.id]),
        );
        check(stale.failedAt == expected.events.length + 1);
        stale.close();
        await db.append(sid, 2, utc, 'layout', expected.events[1]['args']);
        final saved = db.log.encode();
        abortNext = true;
        await mustFail(() => db.append(sid, 3, utc, 'undo', []));
        check(db.failedAt == expected.events.length + 3);
        await unchanged(saved);
        final backup = History.decode(
          db.exportJson(),
          source: seriesHistoryCatalog,
          file: true,
        );
        check(
          !backup.current.game.canUndo && backup.events.last['kind'] == 'undo',
        );
        await db.retry();
        check(db.failedAt == null && db.log.encode() == backup.encode());
        await unchanged(backup.encode());
        await mustFail(() => db.importJson(raw));
        await unchanged(backup.encode());
      case 'import':
        check(db.log.events.isEmpty);
        final input =
            web.document.querySelector('input') as web.HTMLInputElement;
        final file = input.files!.item(0)!;
        final raw = (await file.text().toDart).toDart;
        final seed = scenario()..open(series.last);
        for (final event in seed.log.events) await append(db, event);
        final before = db.log.encode();
        await mustFail(() => db.importJson(raw.substring(0, raw.length - 1)));
        final pilot = History()..apply('a' * 32, 0, seed.now, 'open', [0]);
        await mustFail(
          () => db.importJson(
            pilot.encode(exportId: 'b' * 32, exported: seed.now),
          ),
        );
        await unchanged(before);
        abortNext = true;
        await mustFail(() => db.importJson(raw));
        check(db.log.encode() == before);
        await unchanged(before);
        watch.reset();
        check(await db.importJson(raw));
        result['importMs'] = watch.elapsedMilliseconds;
        check(!await db.importJson(raw));
        check(db.log.encode() == full(db.log.history).log.encode());
      case 'imported':
        final expected = full(db.log.history).log;
        check(db.log.encode() == expected.encode());
        final next = History.decode(
          db.exportJson(),
          file: true,
          source: seriesHistoryCatalog,
        );
        check(next.encode() == expected.encode());
      default:
        throw ArgumentError(step);
    }
    result['events'] = db.log.events.length;
    result['wins'] = db.log.attempts.where((a) => a.game.won).length;
    return jsonEncode(result).toJS;
  } finally {
    db.close();
  }
}
