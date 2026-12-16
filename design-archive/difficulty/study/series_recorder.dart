import 'history.dart';
import 'recorder.dart';
import 'series_store.dart';

/// The screen reads a live copy. IndexedDB replays each event in order,
/// so a later tap cannot change a snapshot during an earlier transaction.
class SeriesRecorder extends Recorder {
  SeriesRecorder(this.db, StudyPort port)
    : super.resumed(
        port,
        db.log.events.isEmpty
            ? History(history: db.log.history, source: db.log.source)
            : History.decode(db.log.encode(), source: db.log.source),
      ) {
    record('open', [boardArg(index)]);
  }
  final SeriesStore db;
  Future<void>? _writing;
  bool _replacing = false;
  Future<void> get settled async {
    while (_writing != null) {
      await _writing;
    }
  }

  @override
  void persist() {
    if (failedAt == null) retryWrite();
  }

  @override
  void retryWrite() {
    if (_replacing || _writing != null) return;
    _writing = _drain().whenComplete(() {
      _writing = null;
      if (failedAt == null && db.log.events.length < log.events.length)
        persist();
    });
  }

  Future<void> _drain() async {
    final previous = (failedAt, conflict);
    try {
      if (db.failedAt != null) await db.retry();
      while (db.log.events.length < log.events.length) {
        final e = log.events[db.log.events.length];
        await db.append(e['session'], e['ms'], e['utc'], e['kind'], e['args']);
      }
      failedAt = null;
      conflict = false;
    } catch (error) {
      conflict = error is StorageConflict;
      failedAt = db.failedAt ?? db.log.events.length + 1;
    }
    if (previous != (failedAt, conflict)) {
      for (final listener in storageListeners.toList()) {
        listener();
      }
    }
  }

  @override
  Future<void> restore(History candidate) async {
    await settled;
    if (failedAt != null || _replacing) throw StateError('Запись не завершена');
    if (!log.canReplaceWith(candidate)) return;
    _replacing = true;
    try {
      final next = token();
      candidate.apply(next, clock(), utc, 'open', [boardArg(candidate.index)]);
      if (!await db.importJson(
        candidate.encode(exportId: token(), exported: utc),
      ))
        throw StateError('Копия уже открыта');
      log = candidate;
      sid = next;
      lastExport = null;
    } finally {
      _replacing = false;
      persist();
    }
  }
}
