import 'dart:convert';
import 'dart:io';

import 'history.dart';
import 'series_history.dart';
import 'verify.dart' show verifyReplays;

// In-memory validation only. Never print event data or identifiers.
History readExport(String path) {
  final file = File(path);
  check(file.lengthSync() <= 10000000);
  final raw = file.readAsStringSync();
  final h = History.decode(raw, source: seriesHistoryCatalog, file: true);
  final Json body = jsonDecode(raw);
  check(
    h.encode(exportId: body['exportId'], exported: body['exported']) == raw,
  );
  return h;
}

void main(List<String> args) {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln(
      'Usage: dart -DSERIES_WEB=true verify_series.dart <current> [previous]',
    );
    exitCode = 64;
    return;
  }
  try {
    final original = readExport(args.first);
    final stored = original.encode();
    final h = History.decode(stored, source: seriesHistoryCatalog);
    final counts = verifyReplays(h);
    check(h.encode() == stored && !h.canReplaceWith(original));
    final first = h.attempts.where((a) => a.number == 1).toList();
    final won = first.where((a) => a.game.won);
    int coverage(int field) => won.where((a) {
      final saved = h
          .eventsFor(a)
          .where((e) => e['kind'] == 'feedback' && e['won'] == true)
          .lastOrNull;
      return saved != null && saved['args'][field] != null;
    }).length;
    final skipped = first.where((a) => a.skipped).length;
    stdout.writeln(
      jsonEncode({
        'events': h.events.length,
        'replaySteps': counts.steps,
        'opened': first.length,
        'unopened': h.source.keys.length - first.length,
        'solved': won.length,
        'deferred': skipped,
        'unfinished': first.length - won.length - skipped,
        'repeats': h.attempts.length - first.length,
        'rated': coverage(0),
        'interest': coverage(1),
        'bays': first
            .map((a) => h.source.metadata(h.source.keys[a.board])['bay'])
            .toSet()
            .length,
        'comparison': args.length == 1
            ? 'none'
            : compare(h, readExport(args.last)),
      }),
    );
  } catch (_) {
    stderr.writeln('Validation failed. Check the profile and file.');
    exitCode = 1;
  }
}

String compare(History current, History previous) {
  if (current.history != previous.history) return 'different histories';
  final n = current.events.length, m = previous.events.length;
  for (var i = 0; i < n && i < m; i++) {
    if (!same(current.events[i], previous.events[i])) return 'diverged';
  }
  return n == m
      ? 'identical'
      : n > m
      ? 'continued'
      : 'older';
}
