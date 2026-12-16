import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../study/history.dart' show History, Json, same, stamp;
import '../study/series_history.dart' show seriesHistoryCatalog;
import 'folds.dart';

const method = 'protocol-01';
const splitStamp = '658c3b05', featureStamp = '5c308746';
const _penalty = 10.0;

// A saved blank removes a rating. A skip alone is not an edit.
Map<String, int> firstWinScores(History history) {
  if (!same(history.source.header, seriesHistoryCatalog.header)) {
    throw ArgumentError('Wrong catalog or form');
  }
  final result = <String, int>{};
  for (final a in history.attempts) {
    if (a.number != 1 || !a.game.won) continue;
    final saved = history
        .eventsFor(a)
        .where((e) => e['kind'] == 'feedback' && e['won'] == true)
        .lastOrNull;
    final int? score = saved?['args'][0];
    if (score != null) result[history.source.keys[a.board]] = score;
  }
  return result;
}

typedef _Row = ({List<double> x, int y});
typedef _Guess = ({int model, int median, int mode});

// Center both X and y. The intercept is unpenalized. Solve the positive
// definite normal equations by Cholesky factorization.
_Guess Function(List<double>) _fit(List<_Row> train) {
  final n = train.length;
  if (n == 0) throw StateError('No scored training rows');
  final p = train.first.x.length;
  final y = train.map((r) => r.y).toList()..sort();
  final median = y[(n - 1) ~/ 2];
  final freq = List.filled(6, 0);
  for (final v in y) freq[v]++;
  final mode = freq.indexOf(freq.reduce(max));
  final center = y.reduce((a, b) => a + b) / n;
  final means = List.filled(p, 0.0), sd = List.filled(p, 0.0);
  for (var j = 0; j < p; j++) {
    for (final r in train) means[j] += r.x[j];
    means[j] /= n;
    for (final r in train) {
      final d = r.x[j] - means[j];
      sd[j] += d * d;
    }
    sd[j] = sqrt(sd[j] / n);
  }
  List<double> z(List<double> x) => [
    for (var j = 0; j < p; j++) sd[j] < 1e-12 ? 0.0 : (x[j] - means[j]) / sd[j],
  ];
  final a = List.generate(p, (_) => List.filled(p, 0.0));
  final b = List.filled(p, 0.0);
  for (final r in train) {
    final v = z(r.x);
    for (var i = 0; i < p; i++) {
      b[i] += v[i] * (r.y - center);
      for (var j = 0; j <= i; j++) a[i][j] += v[i] * v[j];
    }
  }
  for (var i = 0; i < p; i++) {
    a[i][i] += _penalty;
    for (var j = 0; j <= i; j++) {
      for (var k = 0; k < j; k++) a[i][j] -= a[i][k] * a[j][k];
      a[i][j] = i == j ? sqrt(a[i][j]) : a[i][j] / a[j][j];
    }
    for (var j = 0; j < i; j++) b[i] -= a[i][j] * b[j];
    b[i] /= a[i][i];
  }
  for (var i = p - 1; i >= 0; i--) {
    for (var j = i + 1; j < p; j++) b[i] -= a[j][i] * b[j];
    b[i] /= a[i][i];
  }
  return (x) {
    final v = z(x);
    var value = center;
    for (var j = 0; j < p; j++) value += b[j] * v[j];
    if (!value.isFinite) throw StateError('Invalid prediction');
    return (model: value.clamp(1, 5).round(), median: median, mode: mode);
  };
}

// No score, residual or feedback is included in the prediction file.
class Forecast {
  Forecast._(this._rows, this._scores);
  final List<Json> _rows;
  final Map<String, int> _scores;

  factory Forecast.train(Design plan, Map<String, int> labels) {
    final ids = plan.fields.map((f) => f.id).toSet();
    if (plan.split != splitStamp ||
        plan.features != featureStamp ||
        stamp([
              for (final f in plan.fields) [f.id, f.fold],
            ]) !=
            splitStamp ||
        stamp([
              for (final f in plan.fields) [f.id, f.x],
            ]) !=
            featureStamp ||
        ids.length != 250 ||
        plan.fields.length != 250 ||
        !ids.containsAll(labels.keys) ||
        labels.values.any((v) => v < 1 || v > 5)) {
      throw ArgumentError('Invalid design or scores');
    }
    final scores = Map<String, int>.unmodifiable(labels);
    final rows = <Json>[];
    for (var k = 0; k < 5; k++) {
      final train = [
        for (final f in plan.fields)
          if (f.fold != k && scores.containsKey(f.id))
            (x: f.x, y: scores[f.id]!),
      ];
      final predict = _fit(train);
      final held = plan.fields.where((f) => f.fold == k);
      if (held.length != 50) throw StateError('Incomplete fold');
      for (final f in held) {
        final g = predict(f.x);
        rows.add({
          'id': f.id,
          'round': k + 1,
          'train': train.length,
          'model': g.model,
          'median': g.median,
          'mode': g.mode,
        });
      }
    }
    return Forecast._(rows, scores);
  }

  SavedForecast save(File destination) {
    final raw = jsonEncode({
      'method': method,
      'catalog': 'series-01',
      'split': splitStamp,
      'features': featureStamp,
      'predictions': _rows,
    });
    destination.createSync(exclusive: true);
    destination.writeAsStringSync(raw, flush: true);
    if (destination.readAsStringSync() != raw)
      throw StateError('Incomplete write');
    return SavedForecast._(destination, raw, _scores);
  }
}

// Only a complete, persisted run can be scored. Re-read before comparison.
class SavedForecast {
  SavedForecast._(this._file, this._raw, this._scores);
  final File _file;
  final String _raw;
  final Map<String, int> _scores;

  List<Json> evaluate() {
    final raw = _file.readAsStringSync();
    if (raw != _raw) throw StateError('Changed predictions');
    final rows = (jsonDecode(raw)['predictions'] as List).cast<Json>();
    return [
      for (var k = 1; k <= 6; k++)
        _report(k, rows.where((r) => k == 6 || r['round'] == k).toList()),
    ];
  }

  Json _report(int k, List<Json> rows) {
    final valid = rows.where((r) => _scores.containsKey(r['id'])).toList();
    Json? metrics(String key) {
      if (valid.isEmpty) return null;
      final errors = [
        for (final r in valid) ((r[key] as int) - _scores[r['id']]!).abs(),
      ];
      return {
        'mae': errors.reduce((a, b) => a + b) / valid.length,
        'exact': errors.where((d) => d == 0).length / valid.length,
        'large': errors.where((d) => d >= 2).length / valid.length,
      };
    }

    return {
      'round': k == 6 ? 'all' : k,
      'total': rows.length,
      'scored': valid.length,
      if (k != 6) 'train': rows.first['train'],
      for (final key in ['model', 'median', 'mode']) key: metrics(key),
    };
  }
}
