import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'history.dart';
import 'series_history.dart';

const _stores = ['events', 'attempts', 'resume'];
const _head = 'current';
final _catalogStamp = stamp([
  for (final id in seriesHistoryCatalog.keys)
    [id, seriesHistoryCatalog.metadata(id), seriesHistoryCatalog.grids[id]],
]);

// A new revision also protects against an intervening import of equal length.
String _resume(History log, String digest) => jsonEncode({
  ...log.source.header,
  'catalogStamp': _catalogStamp,
  'history': log.history,
  'seq': log.events.length,
  'current': log.current.id,
  'digest': digest,
});

String _extend(String digest, Json event) => stamp([digest, event]);

List<String> _strings(web.IDBRequest request) =>
    (request.result as JSArray<JSString>).toDart.map((v) => v.toDart).toList();

// Resolve only on transaction completion, including for reads.
Future<void> _finished(web.IDBTransaction tx) {
  final done = Completer<void>();
  tx.oncomplete = ((web.Event _) => done.complete()).toJS;
  tx.onabort = ((web.Event _) {
    done.completeError(StateError(tx.error?.name ?? 'Запись отменена'));
  }).toJS;
  return done.future;
}

class StorageConflict implements Exception {
  const StorageConflict();
}

/// One writer per open game. Await each operation before accepting another.
/// A failed write keeps the pending move available for export or retry.
class SeriesStore {
  SeriesStore._(this._db);
  final web.IDBDatabase _db;
  History _log = History(source: seriesHistoryCatalog);
  History get log => _log;
  String? _saved;
  String _digest = '';
  bool _busy = false;
  bool _invalid = false;
  List<Attempt>? _pending;
  int? get failedAt => _pending == null || _busy ? null : log.events.length;

  static Future<SeriesStore> open() async {
    final ready = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(seriesHistoryCatalog.key, 1);
    request.onupgradeneeded = ((web.Event _) {
      final db = request.result as web.IDBDatabase;
      for (final name in _stores) {
        db.createObjectStore(name);
      }
    }).toJS;
    request.onblocked = ((web.Event _) {
      if (!ready.isCompleted) ready.completeError(StateError('База занята'));
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!ready.isCompleted) {
        ready.completeError(
          StateError(request.error?.name ?? 'Ошибка открытия'),
        );
      }
    }).toJS;
    request.onsuccess = ((web.Event _) {
      final db = request.result as web.IDBDatabase;
      db.onversionchange = ((web.Event _) => db.close()).toJS;
      if (ready.isCompleted) {
        db.close();
      } else {
        ready.complete(db);
      }
    }).toJS;
    final store = SeriesStore._(await ready.future);
    try {
      await store._load();
      return store;
    } catch (_) {
      store.close();
      rethrow;
    }
  }

  void close() => _db.close();

  web.IDBTransaction _transaction(String mode) =>
      _db.transaction(_stores.map((s) => s.toJS).toList().toJS, mode);

  Future<void> _load() async {
    final tx = _transaction('readonly');
    final head = tx.objectStore('resume').get(_head.toJS);
    final journal = tx.objectStore('events');
    final events = journal.getAll();
    final numbers = journal.getAllKeys();
    final attempts = tx.objectStore('attempts');
    final keys = attempts.getAllKeys();
    final snapshots = attempts.getAll();
    await _finished(tx);
    final rows = _strings(events);
    final seq = (numbers.result as JSArray<JSNumber>).toDart;
    check(seq.length == rows.length);
    for (var i = 0; i < seq.length; i++) {
      check(seq[i].toDartDouble == i + 1);
    }
    final ids = _strings(keys);
    final states = _strings(snapshots);
    if (head.result == null) {
      check(rows.isEmpty && ids.isEmpty && states.isEmpty);
      return;
    }
    _saved = (head.result as JSString).toDart;
    final Json meta = jsonDecode(_saved!);
    final String history = meta['history'];
    check(RegExp(r'^[0-9a-f]{32}$').hasMatch(history) && rows.isNotEmpty);
    _log = History(history: history, source: seriesHistoryCatalog);
    for (final row in rows) {
      final Json e = jsonDecode(row);
      log.apply(e['session'], e['ms'], e['utc'], e['kind'], e['args']);
      check(jsonEncode(log.events.last) == row);
      _digest = _extend(_digest, e);
    }
    check(_saved == _resume(log, _digest));
    final saved = Map.fromIterables(ids, states);
    check(saved.length == log.attempts.length);
    for (final attempt in log.attempts) {
      check(saved[attempt.id] == jsonEncode(attempt.snapshot()));
    }
  }

  Future<void> _commit(History next, {required bool replace}) async {
    final updates = replace ? next.events : [next.events.last];
    final digest = updates.fold(replace ? '' : _digest, _extend);
    final head = _resume(next, digest);
    final tx = _transaction('readwrite');
    final done = _finished(tx);
    final resume = tx.objectStore('resume');
    final read = resume.get(_head.toJS);
    Object? failure;
    // Issue all writes synchronously from the request callback. An await
    // inside this callback could let the browser auto-commit the transaction.
    read.onsuccess = ((web.Event _) {
      try {
        if ((read.result as JSString?)?.toDart != _saved) {
          throw const StorageConflict();
        }
        final events = tx.objectStore('events');
        final attempts = tx.objectStore('attempts');
        if (replace) {
          events.clear();
          attempts.clear();
        }
        for (final event in updates) {
          events.add(jsonEncode(event).toJS, (event['seq'] as int).toJS);
        }
        for (final a in replace ? next.attempts : _pending!) {
          attempts.put(jsonEncode(a.snapshot()).toJS, a.id.toJS);
        }
        resume.put(head.toJS, _head.toJS);
      } catch (error) {
        failure = error;
        tx.abort();
      }
    }).toJS;
    try {
      await done;
    } catch (error) {
      throw failure ?? error;
    }
    _saved = head;
    _digest = digest;
    _log = next;
    _pending = null;
  }

  void _available({bool retry = false}) {
    if (_busy || _invalid || (_pending != null) != retry) {
      throw StateError('Нельзя начать запись');
    }
  }

  Future<void> append(String sid, int ms, String utc, String kind, List args) {
    _available();
    final previous = log.events.isEmpty ? null : log.current;
    try {
      log.apply(sid, ms, utc, kind, args);
    } catch (_) {
      // An invalid transition can partially mutate the running game.
      _invalid = true;
      rethrow;
    }
    _pending = [
      if (previous != null && previous != log.current) previous,
      log.current,
    ];
    return retry();
  }

  Future<void> retry() async {
    _available(retry: true);
    _busy = true;
    try {
      await _commit(log, replace: false);
    } finally {
      _busy = false;
    }
  }

  String exportJson() {
    if (_invalid || log.events.isEmpty) throw StateError('Нет целой истории');
    return log.encode(
      exportId: token(),
      exported: DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Call after user confirmation. Validate the entire file before writing.
  Future<bool> importJson(String raw) async {
    _available();
    final candidate = History.decode(
      raw,
      file: true,
      source: seriesHistoryCatalog,
    );
    if (!log.canReplaceWith(candidate)) return false;
    _busy = true;
    try {
      await _commit(candidate, replace: true);
      return true;
    } finally {
      _busy = false;
    }
  }
}
