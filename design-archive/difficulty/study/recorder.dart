import 'dart:convert';

import 'history.dart';

abstract interface class StudyPort {
  String? read();
  void write(String? expected, String value);
  void download(String name, String text);
  Future<String?> pick();
}

class Recorder {
  Recorder(this.port, {int Function()? now, HistoryCatalog? source})
    : log = History(source: source) {
    final watch = Stopwatch()..start();
    clock = now ?? () => watch.elapsedMilliseconds;
    try {
      final raw = port.read();
      if (raw != null) {
        final Json stored = jsonDecode(raw);
        final restored = History.decode(stored['log'], source: log.source);
        lastExport = stored['lastExport'];
        log = restored;
        saved = raw;
      }
    } catch (_) {
      // Never replace an unreadable browser record by an empty session.
      failedAt = 1;
    }
    record('open', [boardArg(log.index)]);
  }

  Recorder.resumed(this.port, this.log) {
    final watch = Stopwatch()..start();
    clock = () => watch.elapsedMilliseconds;
  }
  final storageListeners = <void Function()>{};
  bool conflict = false;
  void retryWrite() => persist();
  final StudyPort port;
  late final int Function() clock;
  History log;
  Object boardArg(int index) =>
      log.source.byId ? log.source.keys[index] : index;
  String sid = token();
  String? saved;
  int? failedAt;
  String? lastExport;
  int get index => log.index;
  Attempt get current => log.current;
  String get utc => DateTime.now().toUtc().toIso8601String();

  void record(String kind, [List args = const []]) {
    log.apply(sid, clock(), utc, kind, args);
    persist();
  }

  void overlay(String name, bool visible) {
    if (log.paused.contains(name) != visible)
      record('overlay', [name, visible]);
  }

  String _store(History history, String? date) {
    final next = jsonEncode({'log': history.encode(), 'lastExport': date});
    port.write(saved, next);
    return next;
  }

  void persist() {
    try {
      saved = _store(log, lastExport);
      failedAt = null;
    } catch (_) {
      failedAt ??= log.events.length;
    }
  }

  void export() {
    final id = token(), date = utc;
    final time = date.substring(0, 19).replaceAll(':', '').replaceAll('T', '-');
    port.download(
      'jellyfish-study-v${log.source.header['format']}-$time-${id.substring(0, 8)}.json',
      log.encode(exportId: id, exported: date),
    );
    lastExport = date;
    persist();
  }

  Future<void> restore(History candidate) {
    if (!log.canReplaceWith(candidate)) return Future.value();
    final session = token();
    candidate.apply(session, clock(), utc, 'open', [boardArg(candidate.index)]);
    // Commit the verified replacement before swapping the running game.
    saved = _store(candidate, null);
    log = candidate;
    sid = session;
    lastExport = null;
    failedAt = null;
    return Future.value();
  }
}
